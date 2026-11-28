#!/usr/bin/env bash
# Golden Engine — performance profile: startup, editor opening and song loading times, FPS / frame time /
# memory per screen (from the in-game performance monitor). Writes golden/tests/results/profile/profile.md.
# Numbers depend on the machine: in the test container the GPU is software OpenGL (Mesa llvmpipe).
source "$(dirname "$0")/lib-editor.sh"
editor_setup profile
export GOLDEN_PERF_LOG=1
sed -i 's/"perfMonitor":false/"perfMonitor":true/' "$BIN/golden-settings.json"
REPORT="$OUT/profile.md"
now() { date +%s.%N; }
since() { python3 -c "print(round($(now) - $1, 2))"; }
perf() { # last perf line for a state name
  clean_log | grep "GOLDEN PERF" | grep "state=$1" | tail -3 | sed -E 's/.*fps=([0-9]+) frameMs=([0-9.]+) worstMs=([0-9.]+) ramMB=([0-9.]+) gcMB=([0-9.]+).*/\1 \2 \3 \4 \5/' | tail -1; }
t0=$(now)
pkill -9 -x Funkin 2>/dev/null; sleep 0.5
(cd "$BIN" && ./Funkin > "$LOG" 2>&1 &)
wait_for "TitleState" 1 60; T_TITLE=$(since $t0); check "game boots" $?
to_main_menu; check "main menu" $?
sleep 4; P_MENU=$(perf MainMenuState)
key Down Down Down Return; wait_for "Editors hub ready for input" 1 25; sleep 2; P_HUB=$(perf EditorHubState)
row() { echo "| $1 | $2 |" >> "$REPORT.tmp"; }
: > "$REPORT.tmp"
for ed in "Stage Editor" "Animation Studio" "Event System" "Character Editor"; do
  t=$(now); click "card:$ed" 15; wait_for "$ed ready for input" 1 60; T=$(since $t)
  sleep 5; cls=$(clean_log | grep "GOLDEN PERF" | tail -1 | sed -E 's/.*state=([A-Za-z]+).*/\1/')
  P=$(perf "$cls")
  row "$ed" "open ${T} s; $(echo $P | awk '{printf "%s FPS, %s ms/frame (worst %s), RAM %s MB, GC heap %s MB", $1, $2, $3, $4, $5}')"
  click "button:Editors"; sleep 1; key y; wait_for "Editors hub ready for input" $(( $(count "Editors hub ready for input") + 1 )) 30; sleep 1
done
check "editors opened" 0
click "card:Event System" 15; wait_for "Event System ready for input" 2 60; sleep 2
t=$(now); click "button:Bot Preview"; wait_for "started song at" 1 90; T_SONG=$(since $t); check "song starts" $?
sleep 12; P_PLAY=$(perf PlayState)
fmtp() { echo $1 | awk '{printf "%s FPS, %s ms/frame (worst %s), RAM %s MB, GC heap %s MB", $1, $2, $3, $4, $5}'; }
{
  echo "# Golden Engine performance profile"
  echo
  echo "Measured $(date -u +%Y-%m-%d) by golden/tests/profile-linux.sh on $(nproc) CPU threads, $(free -g | awk '/Mem:/{print $2}') GB RAM, software OpenGL ($(glxinfo -B 2>/dev/null | grep -m1 'renderer string' | sed 's/.*: //' || echo 'llvmpipe')). Window 1280x720."
  echo "A real GPU will draw faster; use these numbers to compare versions, not as PC performance."
  echo
  echo "| What | Result |"
  echo "|---|---|"
  echo "| Start to title screen | ${T_TITLE} s |"
  echo "| Main menu | $(fmtp "$P_MENU") |"
  echo "| Editors hub | $(fmtp "$P_HUB") |"
  cat "$REPORT.tmp"
  echo "| Bot Preview: click to song start (Bopeebo) | ${T_SONG} s |"
  echo "| Gameplay (Bopeebo, bot) | $(fmtp "$P_PLAY") |"
} > "$REPORT"
rm -f "$REPORT.tmp"
cat "$REPORT"
[ -n "$P_PLAY" ]; check "gameplay numbers recorded" $?
finish
