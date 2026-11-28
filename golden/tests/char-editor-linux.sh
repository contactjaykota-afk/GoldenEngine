#!/usr/bin/env bash
# Golden Engine — Character Editor additions: animation switching (W/S), tabs, health colour from the
# icon, dragging the character, adding an animation from the sheet's prefixes, new character from a
# Sparrow sheet (copied into the mod, animations named from prefixes), playable in a song.
source "$(dirname "$0")/lib-editor.sh"
editor_setup chareditor
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }
SHEET="$OUT/sheet"; mkdir -p "$SHEET"
cp "$ROOT/assets/shared/images/characters/BOYFRIEND.png" "$SHEET/mybf.png"; cp "$ROOT/assets/shared/images/characters/BOYFRIEND.xml" "$SHEET/mybf.xml"
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Character Editor"; check "Character Editor opens" $?
wait_for 'Character Editor: health icon "bf"' 1 10; check "health bar preview with the character's icon" $?
click_at 640 712; key s; wait_for 'Character Editor: animation "singLEFT"' 1 5; check "S goes to the next animation" $?
key w; wait_for 'Character Editor: animation "idle"' 1 5; check "W goes back" $?
itop; iclick "button:Colour from icon"; wait_for "health colour from icon #" 1 5; check "health colour taken from the icon" $?
read cx cy <<<"640 420"; drag 640 420 670 430; wait_for "Character Editor: moved to offset" 1 5; check "dragging the character changes its offset" $?
click "button:New"; wait_for 'Character Editor: tab "New"' 1 5; check "New tab" $?
iclick "field:New character id"; combo ctrl+a; typetext "mybf"; key Return; sleep 0.3
iclick "button:Choose sprite sheet..."; sleep 0.8; key y; dialog_path "Character sprite sheet" "$SHEET/mybf.png"
wait_for 'Character Editor: new character "mybf"' 1 30; check "a new character is made from a Sparrow sheet" $?
clean_log | grep 'new character "mybf"' | grep -q "idle" && clean_log | grep 'new character "mybf"' | grep -q "singLEFT"; check "animations are named from the prefixes (idle, singLEFT...)" $?
wait_for 'Character Editor: opened "mybf"' 1 15; check "the new character opens in the editor" $?
[ -f "$MOD/images/characters/mybf.png" ] && [ -f "$MOD/images/characters/mybf.xml" ] && [ -f "$MOD/data/characters/mybf.json" ]; check "sheet and character JSON written into the mod" $?
click "button:Animations"; wait_for 'Character Editor: tab "Animations"' 1 5; check "Animations tab" $?
itop; iclick "field:Name"; combo ctrl+a; typetext "special"; key Return; sleep 0.3
iclick "button:Add animation"; wait_for 'Character Editor: animation "special" added' 1 5; check "an animation is added from a sheet prefix" $?
sleep 1; m=$(shot 01-new-char); not_black "$m"; check "new character renders (mean=$m)" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
python3 -c "import json; d=json.load(open('$MOD/data/characters/mybf.json')); n=[a['name'] for a in d['animations']]; assert 'idle' in n and 'singLEFT' in n and 'special' in n, n"; check "character JSON has the guessed and the added animations" $?
click "button:Test Play"; wait_for 'Test override: player character "mybf"' 1 40; check "the new character plays a song" $?
wait_for "started song at" 1 60; sleep 3; m=$(shot 02-gameplay); not_black "$m"; check "gameplay renders (mean=$m)" $?
finish
