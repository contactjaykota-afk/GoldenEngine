#!/usr/bin/env bash
# Golden Engine — Chart Editor Esc (real X11 input): Editors hub -> Chart Editor -> Esc goes back to the
# Editors hub with the Chart Editor card selected (also from the start-up welcome dialog). With unsaved
# changes Esc asks first: Cancel stays in the editor, No leaves without saving, Yes saves (file dialog)
# and then leaves. Without changes Esc leaves at once.
source "$(dirname "$0")/lib-editor.sh"
editor_setup chartesc
selected_back() { clean_log | grep -c '"Chart Editor" selected (coming back from it)'; }
to_chart_from_gameplay() { export GOLDEN_AUTOTEST=play; start_game; wait_for "gameplay reached" 1 200 || return 1; unset GOLDEN_AUTOTEST
  sleep 3; key 7; wait_for "ChartEditorState" 1 30 || return 1; sleep 5; }

# 1. Editors hub -> Chart Editor -> Esc
start_game; check "game boots" $?
to_hub; check "Editors hub" $?
click "card:Chart Editor"; wait_for "ChartEditorState" 1 30; check "the Chart Editor opens from the hub" $?
sleep 5; m=$(shot 01-chart-welcome); not_black "$m"; check "Chart Editor renders (welcome dialog, mean=$m)" $?
key Escape; wait_for "Editors hub ready for input" 2 30; check "Esc (on the start-up welcome dialog) goes back to the Editors hub" $?
clean_log | grep -q "Esc on the welcome dialog"; check "...it was the welcome dialog's Esc" $?
[ "$(selected_back)" -ge 1 ]; check "the Chart Editor card is selected in the hub" $?
! clean_log | sed -n '/Chart Editor: Esc/,$p' | grep -q "EnteringMainMenu\|FreeplayState\|Mod Manager opened"; check "no other menu was opened on the way (main menu / Freeplay / Mods)" $?
sleep 1; shot 02-back-in-hub >/dev/null

# 2. a chart with no changes: Esc leaves straight away
to_chart_from_gameplay; check "Chart Editor with Bopeebo (7 in gameplay)" $?
key Escape; wait_for "Editors hub ready for input" 1 30; check "no changes: Esc goes to the Editors hub at once" $?
! clean_log | grep -q "leave dialog shown"; check "...without asking" $?

# 3. after editing: Esc asks; Cancel stays, No leaves without saving
to_chart_from_gameplay; check "Chart Editor again" $?
combo ctrl+a; sleep 0.5; key e; wait_for "sustain +[0-9]* ms on [0-9]* note" 1 5; check "edit the chart (extend sustains)" $?
key Escape; wait_for "leave dialog shown (unsaved changes)" 1 5; check "with unsaved changes Esc asks first" $?
sleep 1; shot 03-leave-dialog >/dev/null
click "chartdialog:Cancel" 5; wait_for "leave cancelled, staying" 1 5; check "Cancel keeps you in the Chart Editor" $?
sleep 1.5; [ "$(count "Editors hub opened")" = 0 ]; check "...still in the Chart Editor" $?
key Escape; wait_for "leave dialog shown (unsaved changes)" 2 5; check "Esc asks again" $?
click "chartdialog:No" 5; wait_for "leave without saving" 1 5 && wait_for "Editors hub ready for input" 1 30; check "No leaves to the Editors hub without saving" $?

# 4. after editing: Yes saves (asks where, as the chart was never saved) and then leaves
to_chart_from_gameplay; check "Chart Editor once more" $?
combo ctrl+a; sleep 0.5; key e; wait_for "sustain +[0-9]* ms on [0-9]* note" 1 5
key Escape; wait_for "leave dialog shown (unsaved changes)" 1 5; check "Esc asks" $?
SAVED="$OUT/bopeebo-saved.fnfc"; rm -f "$SAVED"
click "chartdialog:Yes" 5; wait_for "save and leave" 1 5; check "Yes = save and leave" $?
dialog_path "Save|save|Export|\.fnfc" "$SAVED" save; check "the save dialog opens (the chart was never saved)" $?
wait_for "Editors hub ready for input" 1 30; check "...after saving, the Editors hub opens" $?
[ -s "$SAVED" ] && unzip -l "$SAVED" | grep -q "bopeebo-chart.json"; check "the chart was saved ($(stat -c %s "$SAVED" 2>/dev/null) bytes, a .fnfc with the chart)" $?
finish
