#!/usr/bin/env bash
# Golden Engine — window sizes: for each size the game window is resized to fill the virtual display, the
# in-game test driver (GOLDEN_AUTOTEST=editors) opens the main menu, the Editors hub and every Golden
# editor, and a screenshot is taken of each one (results/resolutions/<size>/*.png). Checks: each screen is
# reached, renders (not black), the window really has that size, and nothing crashes.
# Usage: resolutions-linux.sh [960x560 1280x720 1366x768 1920x1080]
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SIZES="${*:-960x560 1280x720 1366x768 1920x1080}"
TOTAL_P=0; TOTAL_F=0
for RES in $SIZES; do
  (
    export GOLDEN_TEST_RES=$RES
    source "$ROOT/golden/tests/lib-editor.sh"
    editor_setup "resolutions/$RES"
    W=${RES%x*}; H=${RES#*x}
    export GOLDEN_AUTOTEST=editors
    start_game; check "[$RES] game boots" $?
    unset GOLDEN_AUTOTEST
    sleep 2; xdotool windowmove "$(win)" 0 0 2>/dev/null; xdotool windowsize "$(win)" "$W" "$H" 2>/dev/null; sleep 2
    # record the title -> main menu intro at this size (the test driver presses Enter on the title)
    (ffmpeg -loglevel error -y -f x11grab -framerate 20 -video_size "$RES" -i "$DISPLAY" -t 40 -pix_fmt yuv420p "$OUT/intro.mp4" &)
    eval "$(xdotool getwindowgeometry --shell "$(win)")"
    echo "      window is ${WIDTH}x${HEIGHT}"
    [ "$WIDTH" -ge $((W - 20)) ] && [ "$HEIGHT" -ge $((H - 60)) ]; check "[$RES] the game window fills the display (${WIDTH}x${HEIGHT})" $?
    shot_after() { # $1 = log text to wait for, $2 = name
      wait_for "$1" 1 120; local r=$?; check "[$RES] $2 reached" $r
      [ $r = 0 ] || return; sleep 1.5; local m; m=$(shot "$2"); not_black "$m"; check "[$RES] $2 renders (mean=$m)" $?; }
    wait_for "Main menu intro finished" 1 120; check "[$RES] main menu intro plays to the end" $?
    shot_after "GOLDEN AUTOTEST.*main menu reached" main-menu
    pkill -INT -f "x11grab.*$OUT/intro.mp4" 2>/dev/null
    shot_after "Editors hub ready for input" editors-hub
    for E in "Animation Studio" "Event System" "Week Editor" "Game Over Editor" "Stage Editor" "Character Editor" \
      "Note Skin Editor" "Main Menu Editor" "Song Lighting" "3D Model Viewer"; do
      shot_after "$E ready for input" "$(echo "$E" | tr 'A-Z ' 'a-z-')"
    done
    wait_for "GOLDEN AUTOTEST.*done" 1 60; check "[$RES] route finished" $?
    finish
  ) | tee /dev/stderr | grep -E "passed, .* failed" | sed -E 's/^([0-9]+) passed, ([0-9]+) failed.*/\1 \2/' > "$ROOT/golden/tests/results/.res-$RES"
  read p f < "$ROOT/golden/tests/results/.res-$RES"; rm -f "$ROOT/golden/tests/results/.res-$RES"
  TOTAL_P=$((TOTAL_P + ${p:-0})); TOTAL_F=$((TOTAL_F + ${f:-1}))
done
echo; echo "$TOTAL_P passed, $TOTAL_F failed — screenshots in $ROOT/golden/tests/results/resolutions"
[ "$TOTAL_F" = 0 ]
