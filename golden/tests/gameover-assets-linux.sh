#!/usr/bin/env bash
# Golden Engine — Game Over Editor asset library: ready-made retry buttons, titles, backgrounds and
# overlays, one click to use; shown by the real Game Over screen.
source "$(dirname "$0")/lib-editor.sh"
editor_setup gameoverassets
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Game Over Editor"; check "Game Over Editor opens" $?
wait_for "Game Over Editor: asset library ready" 1 15; check "asset library generated" $?
clean_log | grep "asset library ready" | grep -q "(70 assets"; check "70 ready-made assets" $?
pick "Library: retry buttons" "RETRY (fnf)" "RETRY (fnf)"; wait_for 'library retry "retry-retry-fnf" used' 1 10; check "a retry button is used with one click" $?
pick "Library: titles" "GAME OVER (red)" "GAME OVER (red)"; wait_for 'library title "title-game-over-red" used' 1 10; check "a title" $?
pick "Library: backgrounds" "blood" "blood"; wait_for 'library background "bg-blood" used' 1 10; check "a background" $?
pick "Library: overlays" "vignette" "vignette"; wait_for 'library overlay "overlay-vignette" used' 1 10; check "an overlay" $?
itop; iclick "field:Retry Y"; combo ctrl+a; typetext "560"; key Return; sleep 0.4
iclick "field:Image opacity"; combo ctrl+a; typetext "0.5"; key Return; sleep 0.4
sleep 0.8; m=$(shot 01-preview); not_black "$m"; check "preview shows them (mean=$m)" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
[ -f "$MOD/images/gameover/library/retry-retry-fnf.png" ] && [ -f "$MOD/images/gameover/library/overlay-vignette.png" ]; check "chosen assets written into the mod" $?
python3 -c "
import json; d=json.load(open('$MOD/data/golden/gameover.json'))['default']
assert d['retryImage']=='gameover/library/retry-retry-fnf' and d['titleImage']=='gameover/library/title-game-over-red' and d['retryY']==560 and d['backgroundAlpha']==0.5, d"
check "setup saved (retry, title, position, opacity)" $?
export GOLDEN_AUTOTEST=gameover
start_game; check "game restarts into a song and dies" $?
wait_for 'Game Over retry button "gameover/library/retry-retry-fnf"' 1 40; check "the real Game Over screen shows the retry button" $?
sleep 3; m=$(shot 02-real-gameover); not_black "$m"; check "real Game Over screen renders (mean=$m)" $?
unset GOLDEN_AUTOTEST
finish
