#!/usr/bin/env bash
# Golden Engine — real mouse clicks at several window sizes: every main menu button and the options gear,
# and one Editors hub card per column, are clicked where the game draws them (game coordinates turned into
# window pixels with the game area the game reports). Checks that each click opens exactly that screen /
# editor, and that Esc / the Editors button bring you back.
# Usage: resolution-clicks-linux.sh [sizes...]   (default: 960x560 1280x720 1366x768 1920x1080)
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SIZES="${*:-960x560 1280x720 1366x768 1920x1080}"
TOTAL_P=0; TOTAL_F=0
for RES in $SIZES; do
  (
    export GOLDEN_TEST_RES=$RES GOLDEN_PERF_LOG=1
    source "$ROOT/golden/tests/lib-editor.sh"
    editor_setup "resclicks/$RES"
    sed -i 's/"perfMonitor":false/"perfMonitor":true/' "$BIN/golden-settings.json"
    W=${RES%x*}; H=${RES#*x}
    # game coordinates -> window pixels, using the area the game reports ("game area @ x,y,w,h")
    to_win() { local a; a=$(clean_log | grep -F "GOLDEN UI" | grep -F " game area @ " | tail -1 | sed -E 's/.* @ ([-0-9.]+),([-0-9.]+),([0-9.]+),([0-9.]+).*/\1 \2 \3 \4/')
      python3 -c "ox,oy,gw,gh=map(float,'$a'.split()); print(int(ox+$1*gw/1280), int(oy+$2*gh/720))"; }
    state_seen() { local n0=$1 want=$2 end=$((SECONDS + 40)); while [ $SECONDS -lt $end ]; do
        [ "$(clean_log | grep 'GOLDEN PERF' | tail -n +$((n0 + 1)) | grep -c "state=[A-Za-z >]*$want")" -gt 0 ] && return 0; sleep 0.5; done; return 1; }
    menu_again() { local n0=$1 end=$((SECONDS + 40)); while [ $SECONDS -lt $end ]; do
        [ "$(clean_log | grep -c 'GOLDEN PERF.*state=MainMenuState fps')" -gt "$n0" ] && return 0; sleep 0.5; done; return 1; }
    start_game; check "[$RES] game boots" $?
    sleep 1; xdotool windowmove "$(win)" 0 0 2>/dev/null; xdotool windowsize "$(win)" "$W" "$H" 2>/dev/null; sleep 2
    eval "$(xdotool getwindowgeometry --shell "$(win)")"
    A=$(clean_log | grep -F " game area @ " | tail -1 | sed 's/.* @ //'); echo "      window ${WIDTH}x${HEIGHT}, game drawn at $A"
    to_main_menu; check "[$RES] main menu" $?
    sleep 1.5; shot 01-menu >/dev/null
    for e in storymode:StoryMenuState freeplay:FreeplayState editors:EditorHubState mods:ModManagerState options:OptionsState; do
      name=${e%%:*}; state=${e#*:}
      n=$(clean_log | grep -c 'GOLDEN PERF'); click "menu:$name" 10
      state_seen $n "$state"; check "[$RES] clicking $name opens $state" $?
      sleep 1.5; m=$(clean_log | grep -c 'GOLDEN PERF.*state=MainMenuState fps'); key Escape
      menu_again $m; check "[$RES] Esc returns to the main menu" $?
      sleep 2.5
    done
    menu_open editors; wait_for "Editors hub ready for input" $(( $(count "Editors hub ready for input") + 1 )) 30; check "[$RES] Editors hub opens by mouse" $?
    sleep 0.5; shot 02-hub >/dev/null
    for card in "Character Editor" "Stage Editor" "Song Lighting" "Script Editor"; do
      n=$(count "Opening $card (by mouse click"); click "card:$card" 10
      wait_for "Opening $card (by mouse click" $((n + 1)) 15; check "[$RES] clicking the \"$card\" card opens exactly that editor" $? "$(clean_log | grep 'Opening ' | tail -1)"
      if [ "$card" = "Script Editor" ]; then
        # the Script Editor is not a Golden-kit editor: own ready message, Esc goes to the Mods screen (last card)
        wait_for "Script editor opened for" 1 40; check "[$RES] Script Editor is ready" $?
        continue
      fi
      wait_for "$card ready for input" 1 40; check "[$RES] $card is ready" $?
      sleep 1; h=$(count "Editors hub ready for input"); click "button:Editors" 10; sleep 1; key y 2>/dev/null
      wait_for "Editors hub ready for input" $((h + 1)) 30; check "[$RES] back to the Editors hub" $?
      sleep 1
    done
    finish
  ) | tee /dev/stderr | grep -E "passed, .* failed" | sed -E 's/^([0-9]+) passed, ([0-9]+) failed.*/\1 \2/' > "$ROOT/golden/tests/results/.rc-$RES"
  read p f < "$ROOT/golden/tests/results/.rc-$RES"; rm -f "$ROOT/golden/tests/results/.rc-$RES"
  TOTAL_P=$((TOTAL_P + ${p:-0})); TOTAL_F=$((TOTAL_F + ${f:-1}))
done
echo; echo "$TOTAL_P passed, $TOTAL_F failed — screenshots in $ROOT/golden/tests/results/resclicks"
[ "$TOTAL_F" = 0 ]
