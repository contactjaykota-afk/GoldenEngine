#!/usr/bin/env bash
# Golden Engine — the Main Menu Editor edits the REAL Golden main menu (same builder and settings as the
# game): the preview shows the Golden scene and buttons, elements are selected and dragged with the mouse,
# rotated and re-layered with the keyboard, the intro plays, the change is saved, the real menu shows it,
# and it is still there after restarting the game.
source "$(dirname "$0")/lib-editor.sh"
editor_setup menueditorgolden
start_game; check "game boots" $?
to_hub; check "Editors hub" $?
open_editor "Main Menu Editor"; check "Main Menu Editor opens" $?
wait_for "Golden menu preview:" 1 10; check "the preview is the Golden menu (not the classic FNF layout)" $?
L=$(clean_log | grep "Golden menu preview:" | tail -1 | sed 's/.*preview: //'); echo "      $L"
echo "$L" | grep -q "background, bench, weather, panel, logoGear, logo, buttons storymode/freeplay/editors/mods"; check "same layers and buttons as the game (Story Mode, Freeplay, Editor, Mods + gear)" $?
echo "$L" | grep -q "pictures: background true, bench true, logo true, logo gear true, light layers 3"; check "every Golden menu picture loads in the editor" $?
sleep 1; m=$(shot 01-editor-golden); not_black "$m"; check "preview renders (mean=$m)" $?
# select BF & GF's bench by clicking it and drag it 60 px right / 20 px up
click "menuitem:bench"; wait_for "Main Menu Editor: selected bench" 1 5; check "clicking the bench selects it" $?
P=$(where "menuitem:bench"); read BX BY <<< "$P"; drag $BX $BY $((BX + 50)) $((BY - 16))
wait_for "Main Menu Editor: moved bench" 1 5; check "dragging moves the bench" $?
key r r; wait_for "rotated bench to 10" 1 5; check "R rotates it (10 degrees)" $?
key Prior; wait_for "layer order .*weather < bench\|layer order .* < weather < bench" 1 5; check "Page Up moves it one layer forward" $?
click "item:Menu elements (back to front)/Weather" 10; wait_for "selected weather" 1 5
iclick "toggle:Butterflies"; sleep 0.5
click "button:Play intro"; wait_for "Main Menu Editor: playing the menu intro" 1 5; check "Play intro runs the menu entrance" $?
sleep 0.4; shot 02-intro-mid >/dev/null; sleep 1.6; shot 03-after-intro >/dev/null
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
F="$MOD/data/golden/mainmenu.json"
python3 - "$F" <<'PY'; check "mainmenu.json has the moved, rotated, re-layered bench and the weather setting" $?
import json,sys; d=json.load(open(sys.argv[1])); g=d['golden']; b=g['elements']['bench']
assert b['angle']==10 and g['order'].index('bench') > g['order'].index('weather'), g
assert g['weather']['butterflies'] is False, g
print('      bench:', b, ' order:', g['order'])
PY
click "button:Open Main Menu"; wait_for "Golden main menu:" 2 30; check "the real main menu opens" $?
sleep 3; m=$(shot 04-real-menu); not_black "$m"; check "real menu renders (mean=$m)" $?
clean_log | grep -q "Main menu weather: [0-9]* rain drops, [0-9]* leaves, 0 butterflies"; check "the real menu uses the saved weather (no butterflies)" $?
# restart the game: the saved menu must come back
start_game; to_main_menu; check "main menu after a restart" $?
wait_for "Golden main menu:" 1 10; clean_log | grep -q "0 butterflies"; check "saved changes are still used after restarting" $?
sleep 2; shot 05-after-restart >/dev/null
finish
