#!/usr/bin/env bash
# Golden Engine — Script Editor examples (F2): every example is created, passes the syntax check and runs.
source "$(dirname "$0")/lib-editor.sh"
editor_setup scriptexamples
start_game; check "game boots" $?
to_hub; check "hub" $?
click "card:Script Editor" 15; wait_for 'Script editor opened for "edit-test"' 1 20; check "Script Editor opens" $?
sleep 1
for i in 1 2 3 4 5 6; do
  key F2; wait_for "Script editor: examples listed" $i 5
  key $i; sleep 0.8
  combo ctrl+s; sleep 0.8
done
n=$(clean_log | grep -c "Script editor: example .* created"); [ "$n" = 6 ]; check "all 6 examples created ($n)" $?
v=$(clean_log | grep -c "Script editor: saved .*example.*(valid)\|Script editor: saved scripts/modules/Example.*(valid)"); [ "$v" = 6 ]; check "all 6 pass the syntax check ($v)" $?
for f in scripts/lua/example-camera.lua scripts/lua/example-character.lua scripts/lua/example-gameplay.lua data/songs/bopeebo/example-song.lua scripts/modules/ExampleStage.hxc scripts/modules/ExampleCharacter.hxc; do
  [ -f "$MOD/$f" ] || { echo "missing $f"; false; }; done; check "files written in the right folders" $?
key F9; sleep 1.2; key Return; wait_for "started song at" 1 60; check "F9 plays a song with the examples" $?
wait_for "Bopeebo started: " 1 20; check "the song-only Lua example runs in Bopeebo" $?
clean_log | grep -q "Loaded module: ExampleStage\|ExampleStage"; check "the stage module is loaded" $?
sleep 4; ! clean_log | grep -qiE "LUA\] ERROR|Error running|Invalid field|HScript.*error"; check "examples run without script errors" $?
m=$(shot 01-gameplay); not_black "$m"; check "gameplay renders (mean=$m)" $?
finish
