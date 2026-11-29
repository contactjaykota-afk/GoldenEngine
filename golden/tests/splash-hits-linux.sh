#!/usr/bin/env bash
# Golden Engine — note splashes during REAL note hits (FNF's bot play never shows splashes, so this test
# hits the notes through the game's own input signals with the test-only AutoHit player):
#   1. Bopeebo with FNF's own note skin: notes are hit, splashes appear on screen.
#   2. A skin generated from one note image in the Note Skin Editor: its splashes appear on real hits.
# Screenshots are taken while splashes are on screen (results/splashhits/*-splash-*.png).
source "$(dirname "$0")/lib-editor.sh"
editor_setup splashhits
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }

# Take a burst of screenshots once the first splash is reported, so at least one shows a splash.
burst() { # $1 = prefix
  wait_for "AUTOHIT\] note splash on screen" 1 90 || return 1
  local i; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do import -window root "$OUT/$1-splash-$i.png" 2>/dev/null; sleep 0.15; done; return 0; }
hit_run() { # $1 = prefix, $2 = expected note style
  export GOLDEN_AUTOTEST=hit GOLDEN_TEST_AUTOHIT=1
  start_game; check "[$1] game boots" $?
  unset GOLDEN_AUTOTEST GOLDEN_TEST_AUTOHIT
  wait_for "AUTOHIT\] enabled" 1 5; check "[$1] test player enabled" $?
  wait_for "AUTOTEST\] gameplay reached" 1 120; check "[$1] Bopeebo starts (not bot play)" $?
  clean_log | grep -q "Note splashes for \"$2\""; check "[$1] note style \"$2\" is used" $?
  burst "$1"; check "[$1] a note splash shows during a real hit" $?
  wait_for "AUTOTEST\] done" 1 70; check "[$1] song played for 40 s" $?
  local last; last=$(clean_log | grep "AUTOHIT\] .* key presses" | tail -1)
  echo "      $last"
  local presses splashes; presses=$(echo "$last" | sed -E 's/.*\] ([0-9]+) key presses.*/\1/'); splashes=$(echo "$last" | sed -E 's/.*presses, ([0-9]+) note splashes.*/\1/')
  [ "${presses:-0}" -ge 20 ]; check "[$1] at least 20 notes hit through the input path ($presses)" $?
  [ "${splashes:-0}" -ge 5 ]; check "[$1] at least 5 note splashes seen on screen ($splashes)" $?
  clean_log | grep "note splash on screen" | head -4 | sed 's/^/      /'
  clean_log | grep "note splash on screen" | head -4 | grep -q "visible on camera: true"; check "[$1] splashes are inside the HUD camera's view" $?
  clean_log | grep "note splash on screen" | head -4 | grep -qv "transparency 0[^.]"; check "[$1] splashes are not fully transparent" $?
  local sick; sick=$(echo "$last" | sed -E 's/.*sick ([0-9]+),.*/\1/')
  [ "${sick:-0}" -ge 10 ]; check "[$1] real judgements: at least 10 'sick' hits ($sick)" $?
  local m; m=$(convert "$OUT/$1-splash-3.png" -format '%[fx:mean]' info: 2>/dev/null); not_black "$m"; check "[$1] gameplay renders (mean=$m)" $?
  pkill -9 -x Funkin 2>/dev/null; sleep 1
}

# 1. FNF's own skin
hit_run 01-funkin funkin

# 2. generate a skin from one note image and use it in Bopeebo (same steps as noteskin-gen-linux.sh)
NOTE="$OUT/arrow.png"
convert -size 200x200 xc:none -fill '#f4f4f4' -stroke '#101010' -strokewidth 10 \
  -draw 'polygon 100,15 185,105 135,105 135,185 65,185 65,105 15,105' "$NOTE"
start_game; check "game boots (editor)" $?
to_hub; check "Editors hub opens" $?
open_editor "Note Skin Editor"; check "Note Skin Editor opens" $?
wait_for 'Note Skin Editor: new skin from "funkin" as "golden-notes1"' 1 10
itop; iclick "button:Import note image..."; dialog_path "One note image" "$NOTE"
wait_for "Note Skin Editor: generated 68 parts" 1 20; check "one note image generates all parts" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 15; check "skin saved" $?
iclick "button:Use in song"; wait_for "Note Skin Editor: bopeebo uses golden-notes1" 1 15; check "Bopeebo uses the new skin" $?
pkill -9 -x Funkin 2>/dev/null; sleep 1
hit_run 02-generated golden-notes1
finish
