#!/usr/bin/env bash
# Golden Engine — Note Skin Editor: a whole skin from ONE note image (directions, colours, receptors with
# glow, holds), painting on a part, saving FNF sheets, and the skin in real gameplay.
source "$(dirname "$0")/lib-editor.sh"
editor_setup noteskingen
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }
NOTE="$OUT/arrow.png"
convert -size 200x200 xc:none -fill '#f4f4f4' -stroke '#101010' -strokewidth 10 \
  -draw 'polygon 100,15 185,105 135,105 135,185 65,185 65,105 15,105' "$NOTE"
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Note Skin Editor"; check "Note Skin Editor opens" $?
wait_for 'Note Skin Editor: new skin from "funkin" as "golden-notes1"' 1 10
itop; iclick "button:Import note image..."; dialog_path "One note image" "$NOTE"
wait_for "Note Skin Editor: generated 68 parts" 1 20; check "one note image generates all 68 parts (incl. note splashes)" $?
sleep 0.8; m=$(shot 01-generated); not_black "$m"; check "generated receptors, notes and holds render (mean=$m)" $?
click "button:Press / Confirm"; click "button:Press / Confirm"; wait_for "receptors shown confirm (glow)" 1 5; check "confirm (glow) receptors preview" $?
sleep 0.5; shot 02-glow >/dev/null
itop; iclick "button:Tool >"; wait_for "Note Skin Editor: tool brush" 1 5; check "brush tool" $?
iclick "field:Brush colour"; combo ctrl+a; typetext "#FF00FF"; key Return; sleep 0.3
drag 330 360 360 380; wait_for "Note Skin Editor: painted on note-left" 1 5; check "painting on a generated note" $?
sleep 0.5; shot 03-painted >/dev/null
iclick "button:Undo stroke"; wait_for "stroke undone on note-left" 1 5; check "undo stroke" $?
drag 330 360 360 380; wait_for "Note Skin Editor: painted on note-left" 2 5
combo ctrl+s; wait_for "packed generated skin \"golden-notes1\"" 1 15; check "saving packs the parts into FNF sheets" $?
wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
D="$MOD/images/notestyles/golden-notes1"
[ -f "$D/notes.png" ] && [ -f "$D/notes.xml" ] && [ -f "$D/strumline.png" ] && [ -f "$D/strumline.xml" ] && [ -f "$D/hold.png" ]; check "notes, receptor and hold images written" $?
python3 - "$MOD/data/notestyles/golden-notes1.json" "$D/hold.png" <<'PY'; check "note style points at the new sheets (FNF format, 8-column hold strip)" $?
import json,sys,struct; d=json.load(open(sys.argv[1])); a=d['assets']
assert a['note']['assetPath']=='notestyles/golden-notes1/notes' and a['noteStrumline']['data']['leftConfirm']['prefix']=='confirmLeft0', a['note']
w,h=struct.unpack('>II', open(sys.argv[2],'rb').read()[16:24]); assert (w,h)==(416,87), (w,h)
PY
grep -c 'name="confirmLeft000' "$D/strumline.xml" | grep -q 4; check "4-frame confirm glow per direction" $?
[ $(ls "$MOD/golden/noteskins/golden-notes1/parts" | wc -l) -eq 68 ]; check "parts kept for later editing" $?
[ -f "$D/splashes.png" ] && grep -c "name=\"splash" "$D/splashes.xml" | grep -q 32; check "note splash sheet: 2 variants x 4 frames x 4 directions" $?
python3 -c "import json; d=json.load(open('$MOD/data/notestyles/golden-notes1.json')); s=d['assets']['noteSplash']; assert s['assetPath']=='notestyles/golden-notes1/splashes' and s['data']['leftSplashes'][1]['prefix']=='splash2 left0', s"; check "note style uses the splashes" $?
iclick "button:Use in song"; wait_for "Note Skin Editor: bopeebo uses golden-notes1" 1 15; check "Bopeebo uses the new skin" $?
click_at 640 712; click "button:Editors"; sleep 1; key y; wait_for "Editors hub ready for input" 2 20; sleep 1
open_editor "Event System"; wait_for 'Event System: loaded "bopeebo"' 1 20
click "button:Bot Preview"; wait_for "started song at" 1 60; check "the song starts with the generated skin" $?
clean_log | grep -q "Note splashes for \"golden-notes1\": notestyles/golden-notes1/splashes (32 frames)"; check "FNF loads the generated splash sheet (32 frames)" $?
clean_log | grep -q "FNF builds note splashes for \"golden-notes1\" with 8 animations"; check "...with 2 splash animations per direction" $?
sleep 1; m=$(shot 04-gameplay); not_black "$m"; check "gameplay renders (mean=$m)" $?
finish
