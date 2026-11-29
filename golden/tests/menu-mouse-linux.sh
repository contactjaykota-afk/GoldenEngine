#!/usr/bin/env bash
# Golden Engine — Main Menu Editor mouse editing: select, drag to move, corner handle to resize, colours;
# the real main menu uses them.
source "$(dirname "$0")/lib-editor.sh"
editor_setup menumouse
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Main Menu Editor"; check "Main Menu Editor opens" $?
# this test covers the CLASSIC menu layout's features (logo slot, tints, background image): switch the
# editor to the classic look (the Golden look is covered by menu-editor-golden-linux.sh)
iclick "button:Look >"; wait_for "Main Menu Editor: menu style classic" 1 5; check "editor switched to the classic menu look" $?
click "button:Add Entry"; wait_for "Main Menu Editor: custom entry added" 1 5; check "a custom entry is added" $?
sleep 0.8
read x y <<<"$(where menuitem:freeplay)"; click_at "$x" "$y"; wait_for "Main Menu Editor: selected freeplay" 1 5; check "clicking an entry in the preview selects it" $?
drag "$x" "$y" $((x - 80)) $((y + 30)); wait_for "Main Menu Editor: moved freeplay to" 1 5; check "dragging moves it" $?
sleep 0.5; shot 00-before-handle >/dev/null; read hx hy <<<"$(where menu:handle)"; echo "HANDLE $hx $hy"; drag "$hx" "$hy" $((hx + 60)) $((hy + 30)); wait_for "Main Menu Editor: resized freeplay" 1 5; check "dragging the corner handle resizes it" $?
iclick "button:Blue"; sleep 0.4
read x y <<<"$(where menuitem:golden-custom0)"; click_at "$x" "$y"; wait_for "Main Menu Editor: selected golden-custom0" 1 5; check "the custom entry can be selected" $?
iclick "field:Text colour"; combo ctrl+a; typetext "#FF5C5C"; key Return; sleep 0.4
! clean_log | sed -n '/menu style classic/,$p' | grep -qF " menuitem:logo @ "; check "(no logo set in the classic layout, so none to select)" $?
sleep 0.5; m=$(shot 01-menu-mouse); not_black "$m"; check "preview renders (mean=$m)" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
python3 - "$MOD/data/golden/mainmenu.json" <<'PY'; check "mainmenu.json has position, size, tint and letter colours" $?
import json,sys; d=json.load(open(sys.argv[1])); f=d['styles']['freeplay']
assert abs(f["dx"])>20 and f['dy']>5 and f['scale']>1.05 and f['color']=='#5CC8FF', f
c=d['custom'][0]; assert c['textColor']=='#FF5C5C', c
PY
click "button:Open Main Menu"; wait_for "Menu entry freeplay: moved" 1 20; check "the real main menu moves/resizes/tints the entry" $?
clean_log | grep "Menu entry freeplay: moved" | tail -1 | grep -q "colour #5CC8FF"; check "...with the chosen colour" $?
sleep 2; m=$(shot 02-real-menu); not_black "$m"; check "real menu renders (mean=$m)" $?
finish
