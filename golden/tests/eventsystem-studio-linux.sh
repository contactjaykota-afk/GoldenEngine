#!/usr/bin/env bash
# Golden Engine — Event System redesign (real X11 input): the preview runs the song's real gameplay (FNF
# strumlines, notes, bot, health bar, score); the Effects tab library previews an effect on hover and
# drops it onto the timeline as a real clip; copy / paste; tracks fold; the timeline can be resized; the
# saved effect runs in real gameplay (Bot Preview).
source "$(dirname "$0")/lib-editor.sh"
editor_setup eventsystemstudio
EV="$MOD/data/golden/events/bopeebo.json"
start_game; check "game boots" $?
to_hub; check "Editors hub" $?
open_editor "Event System"; check "Event System opens" $?
wait_for 'Event System: gameplay preview ready (102 notes' 1 20; check "gameplay preview built from the chart (102 notes, real note style)" $?
sleep 1; m=$(shot 01-studio); not_black "$m"; check "editor renders (mean=$m)" $?

# --- the gameplay preview plays the song with the bot
click "button:PLAY"; wait_for 'Event System: playing "bopeebo"' 1 10; check "Play starts the song in the preview" $?
sleep 5; shot 02-gameplay-playing >/dev/null
click "button:PLAY"; wait_for "Paused at" 1 5; check "...and pauses" $?

# --- Effects tab: library tiles, hover preview, drag onto the timeline
click "button:Effects"; wait_for 'Event System: tab "Effects"' 1 5; check "Effects tab" $?
clean_log | awk '/tab "Effects"/{f=1} f' | grep -q "item:Camera Effects/Camera Shake @"; check "the library lists camera effects first" $?
click "field:browser search"; typetext "Rain"; sleep 1
read ix iy <<<"$(where 'item:Visual Effects/Rain')"
mouse_to "$ix" "$iy"; wait_for "previewing Rain (not added)" 1 5; check "resting on a tile previews the effect live (not added)" $?
tl0=$(clean_log | grep -F "track:Overlays @" | tail -1 | sed -E 's/.* @ ([0-9]+),.*/\1/')
read ox oy <<<"$(where 'track:Overlays')"
drag "$ix" "$iy" $((tl0 + 160)) "$oy"; wait_for "added particles at 1800 ms" 1 5; check "dragging Rain onto the Overlays track adds a clip at the drop time (1.8 s)" $?
click_at 640 712
sleep 0.5; shot 03-rain-clip >/dev/null
combo ctrl+c; wait_for "Event System: copied particles" 1 4; check "Ctrl+C copies the selected clip" $?
key Home; sleep 0.3; combo ctrl+v; wait_for "pasted particles at 0 ms" 1 4; check "Ctrl+V pastes it at the playhead" $?

# --- timeline: fold a track, resize the timeline
read cx cy <<<"$(where 'collapse:Camera')"
click_at "$cx" "$cy"; wait_for 'track "Camera" collapsed' 1 4; check "clicking a track name folds the track" $?
click_at "$cx" "$cy"; wait_for 'track "Camera" expanded' 1 4; check "...and unfolds it" $?
read sx sy <<<"$(where 'timeline:splitter')"
drag 640 "$sy" 640 $((sy - 60)); wait_for "Event System: timeline height" 1 4; check "dragging the bar above the timeline resizes it" $?
sleep 0.5; m=$(shot 04-resized); not_black "$m"; check "resized layout renders (mean=$m)" $?

# --- saved as real event data, runs in game
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
python3 - "$EV" <<'PY'; check "the clips are saved as particles effects (rain), one at 1.8 s with the library name" $?
import json,sys; d=json.load(open(sys.argv[1])); p=[e for e in d['effects'] if e['type']=='particles']
assert len(p)==2 and any(abs(e['time']-1800)<1 and e['label']=='Rain' and e['params']['kind']=='rain' and e['track']=='Overlays' for e in p), p
PY
key Home; sleep 0.3
click "button:Bot Preview"; wait_for "started song at" 1 60; check "Bot Preview starts real gameplay" $?
wait_for "GOLDEN FX  particles at 1800" 1 30; check "the rain effect runs in real gameplay at 1.8 s" $?
sleep 1.5; m=$(shot 05-ingame-rain); not_black "$m"; check "gameplay renders with the rain (mean=$m)" $?
key F9; wait_for "Event System restored after the bot preview" 1 30; check "F9 returns to the Event System" $?
finish
