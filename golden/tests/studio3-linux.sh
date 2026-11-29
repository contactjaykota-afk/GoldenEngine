#!/usr/bin/env bash
# Golden Engine — Animation Studio generators: exact atlas import check, automatic talk animation on
# import, generated open mouth (repaintable), generated animations, a generated character.
source "$(dirname "$0")/lib-editor.sh"
editor_setup studio3
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }
PARTS="$OUT/parts"; mkdir -p "$PARTS"
mk() { convert -size 200x300 xc:none -fill "$2" -stroke '#101010' -strokewidth 3 -draw "$3" "$PARTS/$1.png"; }
mk Body '#3060c0' 'roundrectangle 70,120 130,230 20,20'; mk Head '#f0c8a0' 'circle 100,80 100,40'
mk LeftArm '#3060c0' 'roundrectangle 48,125 68,200 8,8'; mk RightArm '#3060c0' 'roundrectangle 132,125 152,200 8,8'
start_game; check "game boots" $?
to_hub; check "hub" $?
open_editor "Animation Studio"; check "Studio opens" $?
wait_for 'Import check "shared:characters/bf": 223 frames, max error 0 px, wrong drawings 0' 1 30; check "Boyfriend imports exactly (every frame matches the original atlas)" $?
wait_for 'talk animation generated (part "Face"' 1 10; check "a talk animation is made automatically for Boyfriend (his singing face)" $?
sleep 0.5; shot 00-tools >/dev/null
pick "Presets/Generate animation" "Bounce" "Bounce"; wait_for 'generated animation "bounce"' 1 10; check "Bounce animation generated" $?
NE=$(count "Empty character. Import body-part PNGs")
pick_confirm "Projects" "New empty character" "empty"
wait_for "Empty character. Import body-part PNGs" $((NE+1)) 10; check "New empty character (after confirming the unsaved-changes dialog)" $?
pick "Import" "Import PNG folder..." "folder"; dialog_path "Folder with body-part PNGs" "$PARTS/"
wait_for "Animation Studio import:" 1 15; check "parts imported" $?
wait_for 'open mouth generated for "Head"' 1 10; check "an open mouth is drawn automatically on the head" $?
wait_for 'talk animation generated (part "Head"' 1 10; check "...and a talk animation is made on import" $?
for m in Nod Wave Jump Shake Breathe; do
  pick "Presets/Generate animation" "$m" "$m"; wait_for "generated animation \"$(echo $m | tr A-Z a-z)\"" 1 10; check "$m animation generated" $?
done
pick "Character/Animations" "talk (12f)" "talk"; sleep 1; key Return; sleep 1.5; key Return
m=$(shot 01-talk); not_black "$m"; check "talk animation plays (mean=$m)" $?
pick "Character" "Setup pose (4 parts)" "Setup"; sleep 0.5
itop; iclick "field:Clothes colour"; combo ctrl+a; typetext "#20A040"; key Return; sleep 0.3
iclick "button:Generate character"; sleep 0.8; key y 2>/dev/null
wait_for "generated a new character" 1 15; check "a new character is generated from body parts in the chosen colours" $?
sleep 1; m=$(shot 02-generated-char); not_black "$m"; check "generated character renders (mean=$m)" $?
pick "Character/Body Parts" "Mouth (+1)" "Mouth"; sleep 0.5
itop; iclick "button:Generate open mouth"; wait_for 'open mouth generated for "Mouth"' 1 10; check "Generate open mouth on a selected part" $?
combo ctrl+s; wait_for "saved\|Saved" 1 10; check "project saved" $?
PJ=$(ls "$MOD"/golden/animstudio/my-character/project.json 2>/dev/null)
[ -n "$PJ" ] && python3 -c "import json; d=json.load(open('$PJ')); n=[a['name'] for a in d['anims']]; m=[p for p in d['parts'] if p['role']=='mouth'][0]; assert 'talk' in n and len(m['variants'])>=2, (n, m)"
check "saved project has the talk animation and the generated mouths" $?
finish
