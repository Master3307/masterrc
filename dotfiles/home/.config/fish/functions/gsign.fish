# gsign: (re-)sign git commits with your SSH signing key.
#
#   gsign            sign the latest commit (HEAD) in the current repo
#   gsign <commit>   sign that commit (hash, HEAD~2, branch name, ...)
#   gsign -p         pick the commit from a list (needs fzf)
#   gsign -h         help
#
# Your passphrase is asked once, then the key stays unlocked in ssh-agent
# for $gsign_key_timeout (default 8h, "0" = until logout).
#
# Install: save as ~/.config/fish/functions/gsign.fish

function gsign --description 'Sign a git commit (default: HEAD) with your SSH signing key'
    argparse h/help p/pick -- $argv
    or return 1

    if set -q _flag_help
        echo "Usage:"
        echo "  gsign            sign the latest commit (HEAD)"
        echo "  gsign <commit>   sign that commit (hash, HEAD~2, ...)"
        echo "  gsign -p         pick a commit from a list (needs fzf)"
        echo
        echo "Signing an older commit rewrites (and re-signs) every commit after it."
        echo "Key stays unlocked for \$gsign_key_timeout (now: "(__gsign_timeout)", 0 = until logout)."
        return 0
    end

    if not git rev-parse --git-dir >/dev/null 2>&1
        echo "gsign: not inside a git repository" >&2
        return 1
    end

    set -l gitdir (git rev-parse --git-dir)
    if test -d "$gitdir/rebase-merge"; or test -d "$gitdir/rebase-apply"
        echo "gsign: a rebase is already in progress, finish or abort it first" >&2
        return 1
    end

    # --- which commit -------------------------------------------------------
    set -l target HEAD
    if set -q _flag_pick
        if not command -q fzf
            echo "gsign: -p needs fzf (e.g. 'sudo pacman -S fzf' / 'sudo apt install fzf')" >&2
            return 1
        end
        set -l line (git log --oneline --decorate --color=always -n 300 \
            | fzf --ansi --no-sort --prompt='sign> ' \
                  --header='Pick the commit to sign (Esc to cancel)' \
                  --preview='git show --stat --color=always {1}')
        test -n "$line"; or return 1
        set target (string split -f1 ' ' -- (string replace -ra '\e\[[0-9;]*m' '' -- $line))
    else if test (count $argv) -ge 1
        set target $argv[1]
    end

    set -l sha (git rev-parse --verify --quiet "$target^{commit}")
    if test -z "$sha"
        echo "gsign: '$target' is not a commit" >&2
        return 1
    end
    set -l head (git rev-parse HEAD)
    if not git merge-base --is-ancestor $sha $head
        echo "gsign: $target is not part of the current branch" >&2
        return 1
    end

    # Amending would pull staged changes into the commit; refuse instead.
    if not git diff --cached --quiet
        echo "gsign: you have staged changes, commit or unstage them first" >&2
        return 1
    end

    # --- key + agent --------------------------------------------------------
    set -l fmt (git config gpg.format)
    if test "$fmt" != ssh
        echo "gsign: git isn't set up for SSH signing, run:" >&2
        echo "  git config --global gpg.format ssh" >&2
        return 1
    end
    set -l pub (git config user.signingkey)
    set pub (string replace -r '^~' $HOME -- $pub)
    if test -z "$pub"; or not test -f "$pub"
        echo "gsign: user.signingkey must point to your .pub file, e.g.:" >&2
        echo "  git config --global user.signingkey ~/.ssh/id_ed25519_signing.pub" >&2
        return 1
    end
    set -l priv (string replace -r '\.pub$' '' -- $pub)

    __gsign_agent; or return 1

    set -l fp (ssh-keygen -lf $pub | string split -f2 ' ')
    if not ssh-add -l 2>/dev/null | string match -q -- "* $fp *"
        set -l t (__gsign_timeout)
        if test "$t" = 0
            ssh-add $priv
        else
            ssh-add -t $t $priv
        end
        or begin
            echo "gsign: couldn't unlock the key" >&2
            return 1
        end
    end

    # --- sign ---------------------------------------------------------------
    set -l short (git rev-parse --short $sha)
    set -l amend 'git commit --amend --no-edit --no-verify --allow-empty -S --quiet'

    if test $sha = $head
        eval $amend
        or return 1
    else
        set -l n (git rev-list --count $sha^..HEAD 2>/dev/null; or git rev-list --count HEAD)
        echo "gsign: re-signing $short and the "(math $n - 1)" commit(s) after it"
        set -l base $sha^
        git rev-parse --verify --quiet $sha^ >/dev/null; or set base --root
        GIT_SEQUENCE_EDITOR=: git rebase --quiet --autostash --rebase-merges \
            --exec "$amend" $base
        or begin
            echo "gsign: rebase stopped, fix it and run 'git rebase --continue' or 'git rebase --abort'" >&2
            return 1
        end
    end

    echo
    git log -1 --format='%C(yellow)%h%C(reset) %s' HEAD
    if set -l up (git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)
        if git merge-base --is-ancestor $sha $up 2>/dev/null
            echo "Already pushed before: update GitHub with  git push --force-with-lease"
        else
            echo "Push with  git push"
        end
    end
end

function __gsign_timeout
    if set -q gsign_key_timeout
        echo $gsign_key_timeout
    else
        echo 8h
    end
end

# Make sure an ssh-agent is reachable; start one and remember it for all
# fish sessions if not.
function __gsign_agent
    ssh-add -l >/dev/null 2>&1
    test $status -ne 2; and return 0

    set -l out (ssh-agent -c)
    set -l sock (string match -rg 'setenv SSH_AUTH_SOCK ([^;]+);' -- $out)
    set -l pid (string match -rg 'setenv SSH_AGENT_PID ([^;]+);' -- $out)
    if test -z "$sock"
        echo "gsign: couldn't start ssh-agent" >&2
        return 1
    end
    set -Ux SSH_AUTH_SOCK $sock
    set -Ux SSH_AGENT_PID $pid
    set -gx SSH_AUTH_SOCK $sock
    set -gx SSH_AGENT_PID $pid
end
