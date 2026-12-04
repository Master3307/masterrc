# Now-playing ticker (right side of the input line) + live clock (Tide's top line).
#
# Flicker-free: instead of asking fish to repaint the whole prompt on every
# frame (which makes the cursor jump around), each tick draws only the changed
# cells directly, wrapped in a synchronized update (DEC 2026) with the cursor
# saved/restored, so the terminal shows it as one atomic frame.
# fish's right prompt just *reserves* the space, so typing/autosuggestions
# never collide with the ticker.
#
# Tweaks:  set -U tide_music_animate false     (no bars)
#          set -U tide_music_max_length 32      (marquee width)
#          set -U tide_clock_format %T          (live clock, date(1) format)
#          set -U tide_prompt_bottom_padding 2  (empty lines kept below the input line)
status is-interactive; or return

# ── Live clock placeholder ──────────────────────────────────────────────
# Tide renders a fixed-width placeholder as its "time" item; we swap in the
# real time when the prompt is drawn and update it in place every second.
set -q tide_clock_format; or set -U tide_clock_format %T
set -g _clock_ph (string repeat -n (string length -- (date +$tide_clock_format)) ¤)
test "$tide_time_format" = "$_clock_ph"; or set -U tide_time_format $_clock_ph

# ── Wrap Tide's prompt functions ────────────────────────────────────────
functions -q _tide_right_prompt_orig; or begin
    source $__fish_config_dir/functions/fish_prompt.fish
    functions -c fish_right_prompt _tide_right_prompt_orig
    functions -e fish_right_prompt
    functions -c fish_prompt _tide_fish_prompt_orig
    functions -e fish_prompt
end

set -q XDG_RUNTIME_DIR; and set -g _music_file $XDG_RUNTIME_DIR/fish-music-$fish_pid
or set -g _music_file /tmp/fish-music-$fish_pid
set -g _music_track ''
set -g _music_frame 0
set -g _music_draw_ok 0
set -g _music_c_text (set_color E040FB)
set -g _music_c_bars (set_color FF4081) (set_color E040FB) (set_color 7C4DFF)
set -g _music_c_off (set_color normal)
set -g _clock_now (date +$tide_clock_format)
true >$_music_file 2>/dev/null

function _music_width # visible width of the ticker
    math $tide_music_max_length + 6
end

function fish_prompt
    set -l raw (_tide_fish_prompt_orig)
    if set -q _tide_transient
        set -g _music_draw_ok 0 # never draw over scrollback
    else
        set -g _music_draw_ok 1
        set -g _prompt_last_w (string length --visible -- (string replace -a -- $_clock_ph $_clock_now "$raw[-1]"))
        set -e _clock_col
        if test (count $raw) -ge 2
            set -l parts (string split -m1 -- $_clock_ph "$raw[-2]")
            test (count $parts) -eq 2
            and set -g _clock_col (math (string length --visible -- "$parts[1]") + 1)
        end
    end
    string replace -a -- $_clock_ph $_clock_now $raw
end

function fish_right_prompt
    if set -q _tide_transient # keep scrollback clean
        _tide_right_prompt_orig
        return
    end
    # reserve room for the ticker (drawn directly by _music_draw)
    test -n "$_music_track"; and string repeat -N -n (math (_music_width) + 1) ' '
    _tide_right_prompt_orig
end

function _music_segment # fixed-width ticker text, with colors
    set -l f $_music_frame

    # Equalizer: three bars on different-length loops, so it never looks repetitive
    set -l bars '    '
    if test "$tide_music_animate" != false
        set -l b ▁ ▂ ▃ ▄ ▅ ▆ ▇ █
        set -l s1 3 5 7 8 6 4 2 3 5 7 6 4
        set -l s2 6 4 3 5 7 8 6 3 2 4
        set -l s3 2 3 5 6 8 7 5 3 4 6 5
        set bars $_music_c_bars[1]$b[$s1[(math "$f % 12 + 1")]]$_music_c_bars[2]$b[$s2[(math "$f % 10 + 1")]]$_music_c_bars[3]$b[$s3[(math "$f % 11 + 1")]]' '
    end

    # Marquee: pause ~3 s at the start, then glide left, loop with a dot gap
    set -l t $_music_track
    set -l max $tide_music_max_length
    if test (string length -- $t) -gt $max
        set -l loop "$t   ·   "
        set -l len (string length -- $loop)
        set -l pause 24
        set -l pos (math "floor($f / 2) % ($len + $pause / 2)")
        set -l off (math "max(0, $pos - $pause / 2)")
        set t (string sub -s (math $off + 1) -l $max -- "$loop$loop")
    end
    set t (string pad -r -w $max -- $t)

    echo -n $bars$_music_c_text$tide_music_icon' '$t$_music_c_off
end

function _music_draw # paint clock + ticker in place, atomically
    test "$_music_draw_ok" = 1; or return
    commandline --paging-mode; and return
    set -l cmd (commandline)
    test (count $cmd) -le 1; or return
    set -l used (math $_prompt_last_w + (string length --visible -- "$cmd"))
    test $used -lt $COLUMNS; or return # wrapped line: skip

    set -l out \e'[?2026h'\e'7'
    if set -q _clock_col
        set -a out \e'[1A'\e"[$_clock_col"G(set_color $tide_time_color)$_clock_now$_music_c_off\e'8'\e'7'
    end
    if test -n "$_music_track"
        set -l w (_music_width)
        if test $used -lt (math $COLUMNS - $w - 2)
            set -a out \e'['(math $COLUMNS - $w)G(_music_segment)\e'8'
        end
    end
    set -a out \e'8'\e'[?2026l'
    printf '%s' $out
end

function _music_tick --on-signal SIGUSR1
    set -q _tide_music_busy; and return
    set -l t ''
    test -f $_music_file; and read t <$_music_file
    set -l now (date +$tide_clock_format)
    set -l was (test -n "$_music_track"; and echo 1; or echo 0)
    set -l is (test -n "$t"; and echo 1; or echo 0)
    # nothing playing and the second hasn't changed -> nothing to do
    test $is = 0 -a $was = 0 -a "$now" = "$_clock_now"; and return

    set -g _music_track $t
    set -g _clock_now $now
    set -g _music_frame (math $_music_frame + 1)
    if test $is != $was
        # music started/stopped: let fish redraw once to add/remove the reserved space
        set -g _tide_repaint # just redraw, don't make Tide re-render
        commandline -f repaint
    else
        _music_draw
    end
end

function _tide_music_busy --on-event fish_preexec
    set -g _tide_music_busy 1
    set -g _music_draw_ok 0
    set -e _tide_repaint
end
function _tide_music_idle --on-event fish_postexec
    set -e _tide_music_busy
end

# ── Spacing: one blank line before the very first prompt, and empty lines
#    kept below the input line (ESC D scrolls only when at the bottom) ──────
function _prompt_bottom_padding --on-event fish_prompt
    if not set -q _first_prompt_done
        set -g _first_prompt_done
        echo
    end
    set -l pad 2
    set -q tide_prompt_bottom_padding; and set pad $tide_prompt_bottom_padding
    test "$pad" -gt 0 2>/dev/null; or return
    set -l n (math $pad + 1)
    test "$tide_prompt_add_newline_before" = true; and set n (math $n + 1)
    printf '%s\e[%dA' (string repeat -n $n \eD) $n
end

function _music_cleanup --on-event fish_exit
    command rm -f $_music_file
end

# ── Watcher: polls playerctl ~1x/s, ticks this shell (8/s playing, 4/s idle)
sh -c '
pid=$1; f=$2; n=0; last=
: > "$f"
while kill -0 "$pid" 2>/dev/null; do
    if [ $((n % 8)) -eq 0 ]; then
        out=$(command -v playerctl >/dev/null && playerctl metadata --format "{{status}}|{{artist}} – {{title}}" 2>/dev/null)
        case $out in Playing\|*) cur=${out#Playing|} ;; *) cur= ;; esac
        if [ "$cur" != "$last" ]; then
            printf "%s\n" "$cur" > "$f"; last=$cur
        fi
    fi
    kill -USR1 "$pid" 2>/dev/null; n=$((n + 1))
    if [ -n "$last" ]; then sleep 0.12; else sleep 0.25; fi
done' _ $fish_pid $_music_file >/dev/null 2>&1 &
disown
