#!/usr/bin/env bash
# Golden Engine — Mods screen: Activate / Deactivate buttons, status badge, tools tucked under "More tools".
source "$(dirname "$0")/lib-editor.sh"
editor_setup modssimple
start_game; check "game boots" $?
to_main_menu; check "main menu" $?
key Down Down Return; wait_for "Mod Manager opened" 1 20; check "Mods screen opens" $?
sleep 1; m=$(shot 01-mods); not_black "$m"; check "renders (mean=$m)" $?
click "gbutton:Deactivate"; wait_for 'Mod Manager: disabled "edit-test"' 1 5; check "Deactivate turns the mod off" $?
python3 -c "import json; d=json.load(open('$BIN/golden-mods.json')); assert d['mods']['edit-test']['enabled'] is False, d"; check "...and it is saved in the mod list (golden-mods.json)" $?
click "gbutton:Activate"; wait_for 'Mod Manager: enabled "edit-test"' 1 5; check "Activate turns it back on" $?
python3 -c "import json; d=json.load(open('$BIN/golden-mods.json')); assert d['mods']['edit-test']['enabled'] is True, d"; check "...saved as enabled" $?
click "gbutton:More tools..."; sleep 0.5; m=$(shot 02-more-tools); not_black "$m"; check "More tools shows the other actions (mean=$m)" $?
click "gbutton:Apply & Reload (R)"; wait_for "Mod Manager: applying\|reload\|Reload" 1 15; check "Apply & Reload" $?
finish
