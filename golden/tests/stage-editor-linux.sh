#!/usr/bin/env bash
# Golden Engine — Stage Editor end-to-end test: new stage, add/move/scale/rotate objects, opacity,
# parallax, layer order, hide/show, animated object, characters, camera, save/load, gameplay.
source "$(dirname "$0")/lib-editor.sh"
itop() { mouse_to 1100 400; xdotool click --repeat 40 --delay 20 4; sleep 0.5; }  # scroll the properties to the top
editor_setup stageeditor
mkdir -p "$MOD/images"
convert -size 240x120 xc:none -fill '#e04040' -draw 'rectangle 0,0 119,119' -fill '#40a0e0' -draw 'rectangle 120,0 239,119' "$MOD/images/testanim.png"
cat > "$MOD/images/testanim.xml" <<'X'
<?xml version="1.0" encoding="utf-8"?>
<TextureAtlas imagePath="testanim.png">
  <SubTexture name="spin0000" x="0" y="0" width="120" height="120"/>
  <SubTexture name="spin0001" x="120" y="0" width="120" height="120"/>
</TextureAtlas>
X
convert -size 300x200 xc:'#c0a060' -fill '#604020' -draw 'rectangle 20,20 280,180' "$MOD/images/testprop.png"
F="$MOD/data/stages/test-stage.json"; M="$MOD/golden/stageeditor/test-stage.json"
start_game; check "game boots" $?
to_hub; check "Editors hub opens" $?
open_editor "Stage Editor"; check "Stage Editor opens" $?
wait_for 'Stage Editor: loaded "mainStage"' 1 10; check "opens with FNF's main stage" $?
sleep 1; m=$(shot 01-main-stage); not_black "$m"; check "stage preview renders with real characters (mean=$m)" $?
click "button:New"; wait_for 'Stage Editor: new stage' 1 5; check "New creates an empty stage" $?
iclick "field:Save as (stage id)"; combo ctrl+a; typetext "test-stage"; key Return; sleep 0.3
iclick "button:Save As"; wait_for 'Stage Editor: saved "test-stage"' 1 10; check "Save As writes the new stage" $?
iclick "field:Existing image key"; combo ctrl+a; typetext "testprop"; key Return; sleep 0.3
iclick "button:Add existing image"; wait_for 'Stage Editor: added "testprop"' 1 5; check "an image is added from its key" $?
sleep 0.6; read cx cy <<<"$(where stage:center)"; drag "$cx" "$cy" $((cx - 60)) $((cy - 20))
wait_for "Stage Editor: moved 1 object" 1 5; check "dragging moves the object" $?
sleep 0.6; read sx sy <<<"$(where stage:scale)"; drag "$sx" "$sy" $((sx + 40)) $((sy + 25))
wait_for "Stage Editor: scaled 1 object" 1 5; check "the corner handle scales it" $?
sleep 0.6; read rx ry <<<"$(where stage:rotate)"; drag "$rx" "$ry" $((rx + 60)) $((ry + 10))
wait_for "Stage Editor: rotated 1 object" 1 5; check "the top handle rotates it" $?
itop; iclick "field:Opacity"; combo ctrl+a; typetext "0.5"; key Return; sleep 0.4
itop; iclick "button:Far"; sleep 0.4
itop; iclick "field:Existing image key"; combo ctrl+a; typetext "testanim"; key Return; sleep 0.3
iclick "button:Add existing image"; wait_for 'Stage Editor: added "testanim"' 1 5; check "a Sparrow sheet is added as an animated object" $?
itop; iclick "button:Play #1"; wait_for 'playing animation "spin"' 1 5; check "its animation plays in the preview" $?
itop; iclick "button:Add colour box"; wait_for 'Stage Editor: added "box"' 1 5; check "a colour box is added" $?
itop; iclick "button:Bring forward"; wait_for "Stage Editor: box moved forward" 1 5; check "layer order changes (bring forward)" $?
itop; iclick "toggle:Visible"; sleep 0.4; clean_log | grep -q "item:Objects/box (hidden)"; check "hiding marks it hidden in the hierarchy" $?
click "button:Boyfriend"; wait_for "Stage Editor: selected Boyfriend" 1 5; check "Boyfriend selected from the character bar" $?
itop; iclick "field:X (feet)"; combo ctrl+a; typetext "1100"; key Return; sleep 0.4
iclick "field:Camera X offset"; combo ctrl+a; typetext "-150"; key Return; sleep 0.4
itop; iclick "field:Default camera zoom"; combo ctrl+a; typetext "0.9"; key Return; sleep 0.4
click "button:Focus BF"; wait_for "Stage Editor: camera view on (bf)" 1 5; check "camera preview on Boyfriend" $?
sleep 0.5; m=$(shot 02-camera-view); not_black "$m"; check "camera view renders (mean=$m)" $?
click "button:Grid"; wait_for "Stage Editor: grid on" 1 5; check "grid toggles" $?
mouse_to 600 300; xdotool click 5; sleep 0.4; wait_for "Stage Editor: view zoom\|Stage Editor: view zoom" 1 5; check "mouse wheel zooms" $?
combo ctrl+s; wait_for 'Stage Editor: saved "test-stage"' 2 10; check "saved" $?
python3 - "$F" "$M" <<'PY'; check "stage file: transforms, opacity, parallax, animation, hidden box left out, character + camera" $?
import json,sys; d=json.load(open(sys.argv[1])); m=json.load(open(sys.argv[2]))
p={x['name']:x for x in d['props']}
b=p['testprop']; assert b['scale'][0]>1.05 and abs(b['angle'])>1 and b['alpha']==0.5 and b['scroll']==[0.3,0.3], b
a=p['testanim']; assert a['animations'][0]['prefix']=='spin' and a.get('startingAnimation')=='spin', a
assert 'box' not in p and m['hiddenProps'][0]['name']=='box', (list(p), m['hiddenProps'])
assert d['characters']['bf']['position'][0]==1100 and d['characters']['bf']['cameraOffsets'][0]==-150 and abs(d['cameraZoom']-0.9)<1e-6, d['characters']['bf']
z=[x['zIndex'] for x in d['props']]; assert len(set(z))==len(z), z
PY
read zx zy <<<"$(where button:Test\ Stage)"
click "button:Test Stage"; wait_for 'Test override: stage "test-stage"' 1 30; check "Test Stage plays a song on the new stage" $?
wait_for "started song at" 1 60; check "...and gameplay starts" $?
sleep 3; m=$(shot 03-gameplay); not_black "$m"; check "the stage renders in gameplay (mean=$m)" $?
key F9; wait_for 'Stage Editor: loaded "test-stage"' 1 30; check "F9 returns to the editor with the saved stage reloaded" $?
clean_log | grep 'Stage Editor: loaded "test-stage"' | tail -1 | grep -q "(3 objects)"; check "the hidden object is restored in the editor" $?
finish
