#!/usr/bin/env bash
# Golden Engine — 3D foundation: OBJ models in the 3D Model Viewer (examples, import, rotate, wireframe)
# and a model put in a real song by an HScript module (golden.three.Model3DSprite).
source "$(dirname "$0")/lib-editor.sh"
editor_setup model3d
OBJ="$OUT/oct.obj"
printf 'v 0 1 0\nv 1 0 0\nv 0 0 1\nv -1 0 0\nv 0 0 -1\nv 0 -1 0\nusemtl gold\nf 1 3 2\nf 1 4 3\nf 1 5 4\nf 1 2 5\nf 6 2 3\nf 6 3 4\nf 6 4 5\nf 6 5 2\n' > "$OBJ"
mkdir -p "$MOD/models" "$MOD/scripts/modules"; cp "$OBJ" "$MOD/models/oct.obj"
cat > "$MOD/scripts/modules/Show3D.hxc" <<'H'
import funkin.modding.module.Module;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import golden.three.Model3DSprite;

class Show3D extends Module
{
  public function new()
  {
    super("Show3D");
  }

  override function onSongStart(event:ScriptEvent):Void
  {
    var m = new Model3DSprite("models/oct.obj", 220, 220, 560, 120);
    m.spinSpeed = 90;
    PlayState.instance.currentStage.add(m);
    trace("SHOW3D added");
  }
}
H
start_game; check "game boots" $?
to_hub; check "hub" $?
open_editor "3D Model Viewer"; check "3D Model Viewer opens" $?
wait_for '3D Model Viewer: "Cube" 8 vertices, 12 triangles' 1 10; check "opens with a cube" $?
pick "Examples" "Arrow (FNF note)" "Arrow"; wait_for '3D Model Viewer: "Arrow (FNF note)"' 1 10; check "the FNF arrow example (extruded) loads" $?
drag 600 360 700 330; wait_for "3D Model Viewer: view turned to" 1 5; check "dragging turns the model" $?
sleep 0.5; m=$(shot 01-arrow); not_black "$m"; check "model renders (mean=$m)" $?
pick "Mod models" "oct.obj" "oct"; wait_for '3D Model Viewer: "oct.obj" 6 vertices, 8 triangles' 1 10; check "a model from the mod's models/ folder loads" $?
iclick "toggle:Wireframe"; sleep 0.5; m=$(shot 02-oct-wire); not_black "$m"; check "wireframe view (mean=$m)" $?
click "button:Editors"; sleep 1; wait_for "Editors hub ready for input" 2 20
open_editor "Event System"; wait_for 'Event System: loaded "bopeebo"' 1 20
click "button:Bot Preview"; wait_for "started song at" 1 60; check "song starts" $?
wait_for '\[GOLDEN 3D\] Model "models/oct.obj": 6 vertices, 8 triangles\|GOLDEN 3D  Model "models/oct.obj": 6 vertices, 8 triangles' 1 20; check "an HScript module puts the 3D model in the song" $?
wait_for "SHOW3D added" 1 10; check "...added to the stage" $?
sleep 2; m=$(shot 03-gameplay-3d); not_black "$m"; check "gameplay with the spinning model renders (mean=$m)" $?
finish
