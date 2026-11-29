#!/usr/bin/env bash
# Golden Engine — main menu audit (real X11 keyboard and mouse):
#  * every Golden menu picture loads (background, light layers, bench, logo, logo gear) and the intro plays
#  * weather stays out of the buttons: butterflies keep to the bench area, rain/leaves barely change the
#    button area between two screenshots
#  * frame rate on the menu with the weather running
#  * every entry (Story Mode, Freeplay, Editor, Mods, options gear) opens with the KEYBOARD and with the
#    MOUSE, and Esc brings you back to a working main menu (twice round, memory checked)
#  * no uncaught errors
source "$(dirname "$0")/lib-editor.sh"
editor_setup menuaudit
export GOLDEN_PERF_LOG=1
sed -i 's/"perfMonitor":false/"perfMonitor":true/' "$BIN/golden-settings.json"
rss() { local p; p=$(pgrep -x Funkin | head -1); awk '/VmRSS/{print int($2/1024)}' /proc/$p/status 2>/dev/null; }
# a perf line for the main menu itself (no sub-screen open) newer than $1 lines
menu_back() { local n0=$1; local end=$((SECONDS + 40)); while [ $SECONDS -lt $end ]; do
    [ "$(clean_log | grep -c 'GOLDEN PERF.*state=MainMenuState fps')" -gt "$n0" ] && return 0; sleep 0.5; done; return 1; }
menu_lines() { clean_log | grep -c 'GOLDEN PERF.*state=MainMenuState fps'; }
seen_state() { local n0=$1 want=$2; local end=$((SECONDS + 40)); while [ $SECONDS -lt $end ]; do
    [ "$(clean_log | grep 'GOLDEN PERF' | tail -n +$((n0 + 1)) | grep -c "state=[A-Za-z >]*$want")" -gt 0 ] && return 0; sleep 0.5; done; return 1; }
perf_lines() { clean_log | grep -c 'GOLDEN PERF'; }

start_game; check "game boots" $?
to_main_menu; check "main menu reached from the title screen" $?
wait_for "Golden main menu:" 1 10
L=$(clean_log | grep "Golden main menu:" | tail -1); echo "      $L"
echo "$L" | grep -q "4 buttons (storymode, freeplay, editors, mods), gear true"; check "4 buttons in design order + options gear" $?
echo "$L" | grep -q "background picture, bench true, logo picture, logo gear true, light layers 3"; check "all menu pictures load (background, 3 light layers, bench, logo, logo gear)" $?
wait_for "Main menu intro finished" 1 10; check "intro plays to the end" $?
clean_log | grep "Main menu intro" | tail -2 | sed 's/^/      /'

# ---- weather vs readability
wait_for "butterflies stayed within" 1 20
B=$(clean_log | grep "butterflies stayed within" | tail -1); echo "      $B"
MAXX=$(echo "$B" | sed -E 's/.*x -?[0-9]+\.\.(-?[0-9]+),.*/\1/')
[ -n "$MAXX" ] && [ "$MAXX" -lt 760 ]; check "butterflies never reach the buttons (right edge x=$MAXX < 760)" $?
shot 01-menu-a >/dev/null; sleep 0.4; shot 01-menu-b >/dev/null
# button area (game 790,380 - 1150,660); the window is at the top-left, title bar ~20 px
D=$(compare -metric MAE <(convert "$OUT/01-menu-a.png" -crop 360x280+790+400 +repage png:-) <(convert "$OUT/01-menu-b.png" -crop 360x280+790+400 +repage png:-) null: 2>&1 | sed -E 's/.*\(([0-9.e-]+)\).*/\1/')
python3 -c "import sys; sys.exit(0 if float('$D') < 0.03 else 1)"; check "weather barely changes the button area between frames (MAE $D < 0.03)" $?
L2=$(convert "$OUT/01-menu-a.png" -crop 300x40+840+420 +repage -colorspace gray -format '%[fx:mean]' info:)
L3=$(convert "$OUT/01-menu-a.png" -crop 300x40+860+485 +repage -colorspace gray -format '%[fx:mean]' info:)
echo "      selected button brightness $L2, unselected button brightness $L3"
python3 -c "import sys; sys.exit(0 if float('$L2') - float('$L3') > 0.3 else 1)"; check "selected button stands out clearly from the others" $?

# ---- frame rate with the weather running
sleep 2
P=$(clean_log | grep "GOLDEN PERF.*state=MainMenuState fps" | tail -8)
FPS=$(echo "$P" | sed -E 's/.*fps=([0-9]+).*/\1/' | sort -n | head -1); WORST=$(echo "$P" | sed -E 's/.*worstMs=([0-9.]+).*/\1/' | sort -n | tail -1)
echo "      menu: lowest FPS $FPS over the last 2 s, worst frame $WORST ms (software OpenGL)"
[ "${FPS:-0}" -ge 45 ]; check "menu runs at >= 45 FPS with rain, leaves and butterflies (lowest $FPS)" $?
RSS0=$(rss); echo "      memory on the menu: ${RSS0} MB"

# ---- every entry: keyboard, then mouse; Esc back each time
ENTRIES="storymode:StoryMenuState freeplay:FreeplayState editors:EditorHubState mods:ModManagerState options:OptionsState"
sel=0   # remembered selection (Story Mode)
for round in 1 2 3; do
  idx=0
  for e in $ENTRIES; do
    name=${e%%:*}; state=${e#*:}
    # keyboard: Down from the remembered entry to this one, Enter
    steps=$(( (idx - sel + 5) % 5 )); for i in $(seq 1 $steps); do key Down; done
    n=$(perf_lines); key Return
    seen_state $n "$state"; check "[$round] keyboard: $name opens $state" $?
    sleep 1.5; m=$(menu_lines); key Escape
    [ "$name" = "editors" ] && { sleep 1; key y 2>/dev/null; }
    menu_back $m; check "[$round] Esc from $state returns to the main menu" $?
    clean_log | grep "Main menu selection" | tail -1 | grep -q -- "-> $name "; check "[$round] the menu still has $name selected after coming back" $?
    sel=$idx; sleep 2.5
    # mouse: click the button by name
    n=$(perf_lines); click "menu:$name" 10
    seen_state $n "$state"; check "[$round] mouse: $name opens $state" $?
    sleep 1.5; m=$(menu_lines); key Escape
    [ "$name" = "editors" ] && { sleep 1; key y 2>/dev/null; }
    menu_back $m; check "[$round] back to the main menu again" $?
    sleep 2.5
    idx=$((idx + 1))
  done
  [ $round = 1 ] && shot 02-after-round1 >/dev/null
  eval "RSS_R$round=$(rss)"; echo "      memory after round $round: $(eval echo \$RSS_R$round) MB"
done
# Round 1 loads every screen's pictures and sounds for the first time (they stay cached), so it grows;
# a leak shows as growth between later rounds.
echo "      first visits of all screens (round 1, caches filling): +$((RSS_R1 - RSS0)) MB"
[ -n "$RSS_R3" ] && [ $((RSS_R3 - RSS_R2)) -lt 60 ]; check "no memory leak: round 3 adds less than 60 MB over round 2 (+$((RSS_R3 - RSS_R2)) MB; round 2 vs 1: +$((RSS_R2 - RSS_R1)) MB)" $?
m=$(shot 03-menu-end); not_black "$m"; check "main menu still renders at the end (mean=$m)" $?
NM=$(count "Golden main menu:"); echo "      the Golden menu was built $NM times; intros: $(count 'Main menu intro finished')"
# real errors only: the crash handler's start-up lines ("Enabling ... error handler", "ERROR HANDLER STATUS")
# mention "error" but are not errors
E=$(clean_log | grep -iE "error|exception" | grep -vE "PolymodErrorHandler.hx:[0-9]+: +(INFO|WARNING) " | grep -viE "CrashHandler.hx|errors in log|0 errors|errorBox|GOLDEN UI|Lua errors|Golden Engine 0" | head -5)
[ -z "$E" ]; check "no error lines in the console" $? "$E"
finish
