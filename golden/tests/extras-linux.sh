#!/usr/bin/env bash
# Golden Engine — Event System: extra characters and stage props for a song (editor preview + real gameplay).
source "$(dirname "$0")/lib-editor.sh"
editor_setup extras
mkdir -p "$MOD/images"; convert -size 200x120 xc:'#ff00ff' "$MOD/images/testprop.png"
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Event System"; check "Event System opens" $?
iclick "button:Add character"; wait_for 'extra character "pico" added' 1 5; check "an extra character is added" $?
wait_for 'Extra character "pico" at' 1 5; check "the extra character appears in the editor preview" $?
iclick "button:#1 Sings with >"; wait_for "#1 Sings with = player" 1 5; check "it is set to sing with the player" $?
iclick "button:#1 Layer >"; wait_for "#1 Layer = front" 1 5; check "layer set to front" $?
iclick "field:New prop image"; combo ctrl+a; typetext "testprop"; key Return; sleep 0.3
iclick "button:Add prop"; wait_for 'prop "testprop" added' 1 5; check "a stage prop is added" $?
wait_for 'Prop "testprop" at' 1 5; check "the prop appears in the editor preview" $?
sleep 1; m=$(shot 01-editor-extras); not_black "$m"; check "preview renders (mean=$m)" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
F="$MOD/data/golden/events/bopeebo.json"
[ "$(jsonget "$F" "['characters'][0]['id']")" = "pico" ]; check "character saved in the song's events file" $?
[ "$(jsonget "$F" "['characters'][0]['sings']")" = "player" ]; check "sing setting saved" $?
[ "$(jsonget "$F" "['props'][0]['image']")" = "testprop" ]; check "prop saved" $?
NC=$(count 'Extra character "pico" at'); NP=$(count 'Prop "testprop" at')
key Home; click "button:Bot Preview"; wait_for "started song at" 1 60; check "song plays" $?
wait_for 'Extra character "pico" at' $((NC+1)) 20; check "the game spawns the extra character" $?
wait_for 'Prop "testprop" at' $((NP+1)) 20; check "the game spawns the prop" $?
wait_for 'Extra character "pico" sings with the player' 1 40; check "the extra character sings with the player in gameplay" $?
sleep 1; m=$(shot 02-gameplay-extras); not_black "$m"; check "gameplay renders (mean=$m)" $?
finish
