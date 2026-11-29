#!/usr/bin/env bash
# Golden Engine — Main Menu Editor: import background, rename a built-in entry (shown in the real menu);
# Game Over Editor: import your own picture.
source "$(dirname "$0")/lib-editor.sh"
editor_setup menugoimport
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }
convert -size 640x360 gradient:'#203060'-'#601040' "$OUT/mybg.png"
convert -size 300x90 xc:none -fill '#40e080' -draw 'roundrectangle 0,0 299,89 30,30' "$OUT/myretry.png"
start_game; check "game boots" $?
to_hub; check "hub" $?
open_editor "Main Menu Editor"; check "Main Menu Editor opens" $?
# this test covers the CLASSIC menu layout's features (logo slot, tints, background image): switch the
# editor to the classic look (the Golden look is covered by menu-editor-golden-linux.sh)
iclick "button:Look >"; wait_for "Main Menu Editor: menu style classic" 1 5; check "editor switched to the classic menu look" $?
itop; iclick "button:Import background..."; dialog_path "Main menu background" "$OUT/mybg.png"
wait_for "Main Menu Editor: imported background images/mainmenu/golden/mybg.png" 1 20; check "background imported into the mod" $?
sleep 0.8; read x y <<<"$(where menuitem:freeplay)"; click_at "$x" "$y"; wait_for "selected freeplay" 1 5
itop; iclick "field:Rename (empty = FNF art)"; combo ctrl+a; typetext "PLAY SONGS"; key Return; sleep 0.5
sleep 0.5; m=$(shot 01-editor); not_black "$m"; check "preview (mean=$m)" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 1 10; check "saved" $?
python3 -c "import json; d=json.load(open('$MOD/data/golden/mainmenu.json')); assert d['background']=='mainmenu/golden/mybg' and d['styles']['freeplay']['label']=='PLAY SONGS', d"; check "background + new name saved" $?
click "button:Open Main Menu"; wait_for 'Menu entry freeplay renamed to "PLAY SONGS"' 1 20; check "the real main menu shows the renamed entry" $?
sleep 2; m=$(shot 02-real-menu); not_black "$m"; check "real menu renders (mean=$m)" $?
menu_open editors; wait_for "Editors hub ready for input" 2 25; sleep 1
open_editor "Game Over Editor"; check "Game Over Editor opens" $?
itop; iclick "button:Import retry..."; dialog_path "Game Over picture" "$OUT/myretry.png"
wait_for "Game Over Editor: imported retryImage images/gameover/custom/myretry.png" 1 20; check "own retry picture imported and used" $?
combo ctrl+s; wait_for 'Saved to mod "edit-test"' 2 10
python3 -c "import json; d=json.load(open('$MOD/data/golden/gameover.json'))['default']; assert d['retryImage']=='gameover/custom/myretry', d"; check "saved in the setup" $?
finish
