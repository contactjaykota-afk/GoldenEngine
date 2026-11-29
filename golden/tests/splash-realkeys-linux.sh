#!/usr/bin/env bash
# Golden Engine — notes and note splashes with REAL keyboard input (X11 key presses via xdotool), at
# several window sizes. The game only reports (GOLDEN_TEST_AUTOHIT=watch: song clock, player notes,
# judgements, splashes on screen); golden/tests/realkeys.py presses the arrow keys at the notes' times.
# Usage: splash-realkeys-linux.sh [sizes...]   (default: 960x560 1280x720 1366x768 1920x1080)
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SIZES="${*:-960x560 1280x720 1366x768 1920x1080}"
TOTAL_P=0; TOTAL_F=0
for RES in $SIZES; do
  (
    export GOLDEN_TEST_RES=$RES
    source "$ROOT/golden/tests/lib-editor.sh"
    editor_setup "splashreal/$RES"
    W=${RES%x*}; H=${RES#*x}
    export GOLDEN_AUTOTEST=hit GOLDEN_TEST_AUTOHIT=watch
    start_game; check "[$RES] game boots" $?
    unset GOLDEN_AUTOTEST GOLDEN_TEST_AUTOHIT
    sleep 2; xdotool windowmove "$(win)" 0 0 2>/dev/null; xdotool windowsize "$(win)" "$W" "$H" 2>/dev/null; sleep 1
    wait_for "AUTOHIT.*watch mode" 1 5; check "[$RES] watch mode on (the game presses nothing itself)" $?
    wait_for "GOLDEN AUTOTEST.*gameplay reached" 1 120; check "[$RES] Bopeebo starts (not bot play)" $?
    # a 30 fps recording of the hits, so splash frames can be looked at (screenshots are too slow for a 0.17 s splash)
    (ffmpeg -loglevel error -y -f x11grab -framerate 30 -video_size "$RES" -i "$DISPLAY" -t 25 -pix_fmt yuv420p "$OUT/hits.mp4" &)
    python3 "$ROOT/golden/tests/realkeys.py" "$LOG" 40 "$(win)" > "$OUT/realkeys.txt" 2>&1 &
    RK=$!
    wait_for "AUTOHIT.*note splash on screen" 1 90; s=$?
    for i in 1 2 3 4 5 6 7 8; do import -window root "$OUT/splash-$i.png" 2>/dev/null; sleep 0.12; done
    check "[$RES] a note splash shows after a real key press" $s
    wait $RK; tail -1 "$OUT/realkeys.txt" | sed 's/^/      /'
    P=$(grep -c "REALKEYS press" "$OUT/realkeys.txt"); [ "${P:-0}" -ge 30 ]; check "[$RES] at least 30 notes pressed with real X11 keys ($P)" $?
    LATE=$(grep "REALKEYS press" "$OUT/realkeys.txt" | sed -E 's/.*late by (-?[0-9.]+) ms.*/\1/' | sort -n | tail -1); echo "      worst press lateness: ${LATE} ms"
    sleep 2
    last=$(clean_log | grep "AUTOHIT.* key presses" | tail -1); echo "      $last" | sed 's/^.*AUTOHIT  /      /'
    sick=$(echo "$last" | sed -E 's/.*sick ([0-9]+),.*/\1/'); good=$(echo "$last" | sed -E 's/.*good ([0-9]+),.*/\1/')
    bad=$(echo "$last" | sed -E 's/.*bad ([0-9]+),.*/\1/'); missed=$(echo "$last" | sed -E 's/.*missed ([0-9]+).*/\1/')
    splashes=$(echo "$last" | sed -E 's/.*presses, ([0-9]+) note splashes.*/\1/')
    hits=$(( ${sick:-0} + ${good:-0} + ${bad:-0} ))
    [ "$hits" -ge $(( P * 8 / 10 )) ]; check "[$RES] at least 80% of the real presses hit their note ($hits of $P; sick $sick, good $good, bad $bad, missed $missed)" $?
    [ "${splashes:-0}" -ge 10 ]; check "[$RES] at least 10 note splashes seen on screen ($splashes)" $?
    clean_log | grep "note splash on screen" | sed 's/^.*AUTOHIT  note splash on screen: /      /' | head -12
    DIRS=$(clean_log | grep "note splash on screen" | sed -E 's/.*animation splash([A-Z]+)[0-9].*/\1/' | sort -u | tr '\n' ' ')
    [ $(echo $DIRS | wc -w) -ge 3 ]; check "[$RES] splashes for at least 3 different directions ($DIRS)" $?
    ! clean_log | grep "note splash on screen" | grep -q "visible on camera: false"; check "[$RES] every reported splash is inside the HUD camera's view" $?
    # each direction's splash appears at one fixed spot over its receptor (no drifting / misplaced splashes)
    clean_log | grep "note splash on screen" | sed -E 's/.*splash([A-Z]+)[0-9], frame.* at ([-0-9]+),([-0-9]+) .*/\1 \2 \3/' | sort -u > "$OUT/splash-positions.txt"
    [ "$(cut -d' ' -f1 "$OUT/splash-positions.txt" | sort | uniq -d | wc -l)" = 0 ]; check "[$RES] each direction's splash always appears at the same spot ($(tr '\n' ';' < "$OUT/splash-positions.txt"))" $?
    m=$(convert "$OUT/splash-3.png" -format '%[fx:mean]' info:); not_black "$m"; check "[$RES] gameplay renders (mean=$m)" $?
    finish
  ) | tee /dev/stderr | grep -E "passed, .* failed" | sed -E 's/^([0-9]+) passed, ([0-9]+) failed.*/\1 \2/' > "$ROOT/golden/tests/results/.sr-$RES"
  read p f < "$ROOT/golden/tests/results/.sr-$RES"; rm -f "$ROOT/golden/tests/results/.sr-$RES"
  TOTAL_P=$((TOTAL_P + ${p:-0})); TOTAL_F=$((TOTAL_F + ${f:-1}))
done
echo; echo "$TOTAL_P passed, $TOTAL_F failed — screenshots in $ROOT/golden/tests/results/splashreal"
[ "$TOTAL_F" = 0 ]
