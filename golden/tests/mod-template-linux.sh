#!/usr/bin/env bash
# Golden Engine — making a mod from the starter template by hand: copy/rename mods/_ModTemplate to
# "Evil BF", add your own content, activate it, apply, and the game loads it. Also an "Old Copy" made from
# a template of an older build (no _polymod_meta.json at all), and Create New Mod still works.
source "$(dirname "$0")/lib-editor.sh"
editor_setup modtemplate
TPL="$BACKUP/mods/_ModTemplate"
[ -f "$TPL/_polymod_meta.json" ]; check "the starter template ships a _polymod_meta.json" $?
python3 -c "import json; d=json.load(open('$TPL/_polymod_meta.json')); assert d.get('golden_template') is True and d['title']=='__MODNAME__', d"; check "...marked as the template" $?
cp -r "$TPL" "$BIN/mods/_ModTemplate"
cp -r "$TPL" "$BIN/mods/Evil BF"
# the creator's own content: a main-menu setting (no butterflies) shows that the mod really loads
mkdir -p "$BIN/mods/Evil BF/data/golden"
echo '{"golden": {"weather": {"butterflies": false}}}' > "$BIN/mods/Evil BF/data/golden/mainmenu.json"
# a copy of an OLDER template (shipped without any manifest)
cp -r "$TPL" "$BIN/mods/Old Copy"; rm "$BIN/mods/Old Copy/_polymod_meta.json"
start_game; check "game boots" $?
wait_for 'finished the starter template copy "Evil BF"' 1 30; check "Evil BF (renamed template) is finished automatically" $?
wait_for 'finished the starter template copy "Old Copy"' 1 30; check "Old Copy (older template without a manifest) is finished too" $?
M="$BIN/mods/Evil BF"
python3 - "$M" <<'PY'; check "Evil BF: valid manifest (title = folder name, no template flag, api version), scripts switched on, placeholders filled" $?
import json,sys,os,glob; m=sys.argv[1]; d=json.load(open(m+'/_polymod_meta.json'))
assert d['title']=='Evil BF' and 'golden_template' not in d and d['api_version'], d
ev=glob.glob(m+'/scripts/events/*')
names=[os.path.basename(e) for e in ev]; print('      scripts:', names)
assert 'EvilBFScreenFlashEvent.hxc' in names and 'evil-bf-flash.lua' in names, names
assert not glob.glob(m+'/**/*__MOD*', recursive=True) and not glob.glob(m+'/**/*.tmpl', recursive=True)
t=open(m+'/scripts/events/EvilBFScreenFlashEvent.hxc').read(); assert 'class EvilBFScreenFlashEvent' in t and 'evil-bf-screen-flash' in t and '__MOD' not in t
assert open(m+'/README.md').read().startswith('# Evil BF')
assert json.load(open(m+'/data/golden/mainmenu.json'))['golden']['weather']['butterflies'] is False  # own content untouched
PY
[ -d "$BIN/mods/_ModTemplate" ] && grep -q '"golden_template": true' "$BIN/mods/_ModTemplate/_polymod_meta.json"; check "the original _ModTemplate is left untouched" $?
wait_for 'Loaded mod - Done loading mod mods/Evil BF\|Done loading mod mods/Evil BF' 1 30; check "Polymod loads Evil BF" $?
! clean_log | grep -F "Evil BF" | grep -qE " (ERROR|WARNING) |Missing _polymod_meta|not valid JSON"; check "no metadata errors or warnings for Evil BF" $?
to_main_menu; check "main menu" $?
wait_for "Golden main menu:" 1 10; clean_log | grep -q "Main menu weather: [0-9]* rain drops, [0-9]* leaves, 0 butterflies"; check "Evil BF's own content is used in-game (its menu setting: no butterflies)" $?
menu_open mods; wait_for "Mod Manager opened" 1 20; check "Mods screen opens" $?
clean_log | grep "Mod Manager opened" | tail -1 | sed 's/^.*GOLDEN  /      /'
sleep 1; shot 01-mods >/dev/null
# select Evil BF (list is alphabetical: edit-test, Evil BF, Old Copy) and switch it off / on
key Down; sleep 0.4
click "gbutton:Deactivate"; wait_for 'Mod Manager: disabled "Evil BF"' 1 5; check "Evil BF can be deactivated" $?
click "gbutton:Activate"; wait_for 'Mod Manager: enabled "Evil BF"' 1 5; check "...and activated" $?
python3 -c "import json; d=json.load(open('$BIN/golden-mods.json')); assert d['mods']['Evil BF']['enabled'] is True, d"; check "saved as active in the mod list" $?
n=$(count 'Done loading mod mods/Evil BF'); click "gbutton:Apply & Reload (R)"
wait_for 'Done loading mod mods/Evil BF' $((n + 1)) 30; check "Apply & Reload loads Evil BF again" $?
shot 02-after-apply >/dev/null
finish
