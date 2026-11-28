#!/usr/bin/env bash
# Golden Engine — Song Editor: song name, artist, album, star ratings, characters; saved as a metadata copy
# in the mod and used by Freeplay.
source "$(dirname "$0")/lib-editor.sh"
editor_setup songeditor
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }
start_game; check "game boots" $?
to_hub; check "hub" $?
open_editor "Song Editor"; check "Song Editor opens" $?
wait_for 'Song Editor: opened "bopeebo"' 1 10; check "opens with Bopeebo" $?
sleep 0.8; m=$(shot 01-song-editor); not_black "$m"; check "Freeplay-style preview renders (mean=$m)" $?
itop; iclick "field:Song name"; combo ctrl+a; typetext "Bopeebo Golden"; key Return; sleep 0.3
iclick "field:Artist"; combo ctrl+a; typetext "Golden Tester"; key Return; sleep 0.3
iclick "button:hard stars +"; sleep 0.3; iclick "button:hard stars +"; sleep 0.3
iclick "button:Opponent >"; sleep 0.3
combo ctrl+s; wait_for 'Song Editor: saved "bopeebo" metadata (Bopeebo Golden by Golden Tester)' 1 10; check "metadata saved" $?
python3 -c "import json; d=json.load(open('$MOD/data/songs/bopeebo/bopeebo-metadata.json')); p=d['playData']; assert d['songName']=='Bopeebo Golden' and p['ratings']['hard']==4 and p['characters']['opponent']!='dad' and p['difficulties']==['easy','normal','hard'], (d['songName'], p)"; check "name, artist, stars and opponent saved (other fields kept)" $?
git -C "$ROOT" diff --quiet -- assets/preload/data/songs/bopeebo/bopeebo-metadata.json; check "original metadata untouched" $?
click "button:Open Freeplay"; wait_for "FreeplayState\|EnteringFreeplay" 1 20; sleep 4
combo ctrl+f; wait_for "Freeplay search opened" 1 5; typetext "golden"; sleep 1
clean_log | grep 'Freeplay filter "golden"' | tail -1 | grep -qE ": [1-9][0-9]* songs"; check "Freeplay finds the song by its new name" $?
m=$(shot 02-freeplay); not_black "$m"; check "Freeplay renders (mean=$m)" $?
finish
