#!/usr/bin/env bash
# Golden Engine — cutscenes are made in the Event System (there is no separate Cutscene Editor any more):
# the hub has no Cutscene Editor card; Event System -> Cutscene switches the timeline to the song's cutscene;
# build it, save it, and check that it plays before the song's countdown in real gameplay (then the song
# starts); Song Events switches back.
source "$(dirname "$0")/lib-editor.sh"
editor_setup cutscene
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
[ -z "$(where "card:Cutscene Editor")" ]; check "the Editors hub has no Cutscene Editor card" $?
open_editor "Event System"; check "Event System opens" $?
click "button:Cutscene"; wait_for "Event System: timeline -> cutscene (bopeebo)" 1 5 && wait_for "Event System (cutscene) ready for input" 1 30; check "Cutscene switches the Event System to the song's cutscene" $?
wait_for 'Event System: loaded "bopeebo"' 2 20; check "the song's stage and characters load" $?
sleep 1.5  # (like open_editor: let the first, slow frames of the new screen pass)
pick "Text styles" "Cinematic Title" "Cinematic Title"; wait_for "added text at" 1 5; check "a title text is added" $?
iclick "field:text"; combo ctrl+a; typetext "PROLOGUE"; key Return; sleep 0.3
pick "Effects/Camera movement" "Camera Focus" "Focus"; sleep 0.3
iclick "field:Start (ms)"; combo ctrl+a; typetext "1000"; key Return; sleep 0.3
pick "Effects/Screen effects" "Screen Fade" "Screen Fade"; sleep 0.3
iclick "field:Start (ms)"; combo ctrl+a; typetext "3500"; key Return; sleep 0.3
click_at 640 712
key space; wait_for "Event System (cutscene): playing" 1 5; check "the cutscene plays in the editor preview" $?
sleep 2; shot 01-cutscene-preview >/dev/null; key space
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "cutscene saved" $?
python3 - "$MOD/data/golden/cutscenes/bopeebo.json" <<'PY'; check "cutscene file has the steps, a length and plays before the song" $?
import json,sys; d=json.load(open(sys.argv[1])); t=[e['type'] for e in d['effects']]
assert 'text' in t and 'focus' in t and 'fade' in t and d['beforeSong'] and d['length']>=500, d
PY
key Home; sleep 0.3
click "button:Bot Preview"; wait_for 'Cutscene for "bopeebo" started' 1 60; check "the cutscene plays before the countdown in real gameplay" $?
sleep 2; m=$(shot 02-cutscene-ingame); not_black "$m"; check "in-game cutscene renders (mean=$m)" $?
wait_for "Cutscene finished" 1 20; check "the cutscene ends after its length" $?
wait_for "started song at" 1 30; check "then the song starts" $?
# back to the editor (F9 returns from the bot preview), then to the song's events
key F9; wait_for "Event System (cutscene) ready for input" 2 40; check "F9 returns to the Event System's cutscene timeline" $?
click "button:Song Events"; wait_for "Event System: timeline -> song events (bopeebo)" 1 5 && wait_for "Event System ready for input" 2 30; check "Song Events switches back to the song's events" $?
finish
