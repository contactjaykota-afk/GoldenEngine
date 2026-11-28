#!/usr/bin/env bash
# Golden Engine — editor kit usability: advanced sections start folded and open with a click, friendly
# labels with the technical name as a tooltip, long labels do not overlap.
source "$(dirname "$0")/lib-editor.sh"
editor_setup uikit
export GOLDEN_UI_FOLD=1
start_game; check "game boots" $?
to_hub; check "hub" $?
open_editor "Animation Studio"; check "Studio opens" $?
sleep 1
clean_log | grep -q "header:Onion skin @"; check "advanced section header shown" $?
! clean_log | grep -q "toggle:Onion skin @"; check "...its controls folded away at first" $?
click "header:Onion skin"; wait_for 'Section "Onion skin" shown' 1 5; check "clicking the header opens the section" $?
sleep 0.5; clean_log | grep -q "toggle:Onion skin @"; check "...and its controls appear" $?
sleep 0.5; m=$(shot 01-studio-sections); not_black "$m"; check "renders (mean=$m)" $?
click "header:Onion skin"; wait_for 'Section "Onion skin" folded' 1 5; check "clicking again folds it" $?
click "button:Editors"; sleep 1; key y; wait_for "Editors hub ready for input" 2 20; sleep 1
open_editor "Stage Editor"; wait_for 'Stage Editor: loaded "mainStage"' 1 10
click "item:Objects/stageBack" 10; sleep 0.8
sleep 0.5; shot 02a-object-panel >/dev/null; click "header:Advanced"; sleep 0.5; iclick "field:Scroll X"; check "Stage Editor: scroll factor is in the folded Advanced section (id unchanged)" $?
sleep 0.5; m=$(shot 02-friendly-labels); not_black "$m"; check "friendly labels render (mean=$m)" $?
finish
