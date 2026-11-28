#!/usr/bin/env bash
# Golden Engine — Animation Studio symbols: make a symbol from a part (+children), place instances,
# apply edits to all instances, saved with the project.
source "$(dirname "$0")/lib-editor.sh"
editor_setup symbols
PARTS="$OUT/parts"; mkdir -p "$PARTS"
mk() { convert -size 200x300 xc:none -fill "$2" -stroke '#101010' -strokewidth 3 -draw "$3" "$PARTS/$1.png"; }
mk Body '#3060c0' 'roundrectangle 70,120 130,230 20,20'; mk Head '#f0c8a0' 'circle 100,80 100,40'
mk Mouth '#c03030' 'ellipse 100,95 12,5 0,360'; mk LeftArm '#3060c0' 'roundrectangle 48,125 68,200 8,8'
start_game; check "game boots" $?
to_hub; check "hub" $?
open_editor "Animation Studio"; check "Studio opens" $?
pick "Projects" "New empty character" "empty"; sleep 0.8; key y 2>/dev/null; sleep 0.5
pick "Import" "Import PNG folder..." "folder"; dialog_path "Folder with body-part PNGs" "$PARTS/"
wait_for "Animation Studio import:" 1 15; check "parts imported" $?
pick "Character" "Setup pose (4 parts)" "Setup"; sleep 0.6
pick "Character/Body Parts" "Head" "Head"; sleep 0.5
iclick "field:Symbol name"; combo ctrl+a; typetext "BigHead"; key Return; sleep 0.3
iclick "button:Make symbol"; wait_for 'symbol "BigHead" made (2 parts)' 1 5; check "symbol made from the head and its mouth" $?
pick "Character/Symbols" "BigHead (2 parts)" "BigHead"; wait_for 'placed symbol "BigHead" instance 2 (2 parts)' 1 5; check "a second instance is placed" $?
sleep 0.5; m=$(shot 01-symbol-instances); not_black "$m"; check "workspace renders (mean=$m)" $?
pick "Character/Body Parts" "Head" "Head"; sleep 0.5
iclick "button:Apply to all instances"; wait_for 'symbol "BigHead" applied to 1 other instances' 1 5; check "Apply to all instances updates the other instance" $?
combo ctrl+s; wait_for "saved\|Saved" 1 10; check "project saved" $?
PJ=$(ls "$MOD"/golden/animstudio/*/project.json 2>/dev/null | head -1)
[ -n "$PJ" ] && python3 -c "import json,sys; d=json.load(open('$PJ')); s=d['symbols']; assert s[0]['name']=='BigHead' and len(s[0]['parts'])==2; assert len([p for p in d['parts'] if p.get('sym')=='BigHead'])==4"
check "symbol and both instances saved in project.json" $?
finish
