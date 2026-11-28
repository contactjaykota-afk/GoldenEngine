#!/usr/bin/env bash
# Golden Engine — Event System layout: category tabs, split, timeline transport, preview zoom/pan.
source "$(dirname "$0")/lib-editor.sh"
editor_setup eventsystemux
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Event System"; check "Event System opens" $?
wait_for 'Event System: loaded "bopeebo"' 1 20
click "button:Camera"; wait_for 'Event System: tab "Camera"' 1 5; check "Camera tab" $?
clean_log | awk '/tab "Camera"/{f=1} f' | grep -q "item:Effects/Camera movement/Camera Shake @"; check "Camera tab lists camera effects" $?
clean_log | awk '/tab "Camera"/{f=1} f' | grep -q "item:Effects/Screen effects/Screen Flash @"; [ $? != 0 ]; check "...and hides screen effects" $?
click "button:Text & Images"; wait_for 'Event System: tab "Text & Images"' 1 5
click "item:Effects/Images & text/Text"; wait_for "added text at 0" 1 5; check "click adds Text at the playhead" $?
for i in $(seq 1 12); do key Right; done; sleep 0.3
key s; wait_for "Event System: split text at" 1 5; check "S splits the selected clip at the playhead" $?
click "button:Characters"; wait_for 'Event System: tab "Characters"' 1 5
click "item:Characters & stage/Add extra character"; wait_for 'extra character "pico" added' 1 5; check "Characters tab adds an extra character" $?
click "button:PLAY"; wait_for 'Event System: playing "bopeebo"' 1 10; check "the big Play button plays the song" $?
sleep 2; click "button:PLAY"; wait_for "Paused at" 1 5; check "the same button pauses" $?
read px py <<<"$(where button:Game\ view)"
mouse_to 600 250; xdotool click 4; sleep 0.3; xdotool click 4; sleep 0.5
wait_for "Event System: view zoom" 1 5; check "mouse wheel zooms the stage preview" $?
sleep 0.5; m=$(shot 01-zoomed); not_black "$m"; check "zoomed preview renders (mean=$m)" $?
click "button:Game view"; wait_for "preview fit to the game view" 1 5; check "Game view resets the framing" $?
click "button:Fit"; sleep 0.5; m=$(shot 02-layout); not_black "$m"; check "layout renders (mean=$m)" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
python3 -c "import json; d=json.load(open('$MOD/data/golden/events/bopeebo.json')); t=[e for e in d['effects'] if e['type']=='text']; assert len(t)==2 and abs(t[0]['time']+t[0]['duration']-t[1]['time'])<1, t" ; check "split produced two touching text clips" $?
finish
