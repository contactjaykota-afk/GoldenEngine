#!/usr/bin/env bash
# Golden Engine — Script Editor additions: F1 help, Ctrl+Space completion, replace all, HScript error
# check with the error line, search across all scripts (F4 next result).
source "$(dirname "$0")/lib-editor.sh"
editor_setup scripteditor2
start_game; check "game boots" $?
to_hub; check "hub" $?
click "card:Script Editor" 15; wait_for 'Script editor opened for "edit-test"' 1 20; check "Script Editor opens on the target mod" $?
sleep 1; combo ctrl+n; sleep 1; typetext "scripts/lua/fx.lua"; key Return
wait_for "Script editor: created scripts/lua/fx.lua" 1 5; check "new Lua file from the template" $?
typetext "cameraFlash"; sleep 0.3; key F1; wait_for 'help for "cameraFlash"' 1 5; check "F1 explains the function under the cursor" $?
sleep 0.5; shot 01-help >/dev/null; key Escape; sleep 0.3; typetext '("#FFFFFF", 0.2)'
key Return; typetext "cameraS"; combo ctrl+space; wait_for 'completed "cameraShake"' 1 5; check "Ctrl+Space completes cameraS -> cameraShake" $?
typetext "(0.01, 0.2)"; combo ctrl+s; wait_for "saved scripts/lua/fx.lua (valid)" 1 5; check "saved (valid Lua)" $?
combo ctrl+f; sleep 0.3; typetext "cameraShake"; key Escape; sleep 0.3
combo ctrl+h; sleep 0.3; combo ctrl+a; typetext "cameraZoomX"; combo shift+Return; wait_for "replaced 1 occurrence" 1 5; check "replace all" $?
combo ctrl+s; sleep 0.5; grep -q "cameraZoomX" "$MOD/scripts/lua/fx.lua" && ! grep -q "cameraShake" "$MOD/scripts/lua/fx.lua"; check "replacement saved in the file" $?
combo ctrl+n; sleep 1; typetext "scripts/modules/Broken.hxc"; key Return
wait_for "Script editor: created scripts/modules/Broken.hxc" 1 5
typetext "function ( {"; combo ctrl+s; wait_for "saved scripts/modules/Broken.hxc with problem: line" 1 5; check "HScript syntax error found on save, with its line" $?
sleep 0.5; m=$(shot 02-error-line); not_black "$m"; check "error line marked (mean=$m)" $?
combo ctrl+f; sleep 0.3; combo ctrl+a; typetext "onCreate"; key Escape; sleep 0.3
combo ctrl+shift+f; wait_for 'search "onCreate" found' 1 5; check "Ctrl+Shift+F searches every script of the mod" $?
clean_log | grep 'search "onCreate" found' | tail -1 | grep -qE "found [1-9]"; check "...and finds the template's onCreate" $?
key F4; wait_for "Script editor: result 1 at" 1 5; check "F4 opens the first result" $?
finish
