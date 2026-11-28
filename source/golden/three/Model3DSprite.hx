package golden.three;

import flixel.FlxSprite;

/**
 * Golden Engine — a 3D model as a normal Flixel sprite (CPU-rendered every frame): add it to a stage or
 * any state from an HScript, e.g.
 *
 *   var m = new golden.three.Model3DSprite('models/cube.obj', 256, 256);
 *   m.spinSpeed = 45; // degrees per second
 *   PlayState.instance.currentStage.add(m);
 *
 * `path` is read through the asset system (enabled mods, then the game). Keep models small (a few
 * thousand triangles): there is no GPU acceleration.
 */
@:keep
class Model3DSprite extends FlxSprite
{
  public var model(default, null):Null<ObjModel>;
  public var view(default, null):SoftRenderer;
  public var spinSpeed:Float = 0;

  public function new(path:String, w:Int = 256, h:Int = 256, ?x:Float = 0, ?y:Float = 0)
  {
    super(x, y);
    view = new SoftRenderer(w, h);
    makeGraphic(w, h, 0, true);
    try
    {
      var p = Paths.file(path);
      model = ObjModel.parse(Assets.getText(p));
      model.normalize(2);
      trace('[GOLDEN 3D] Model "$path": ${model.vertices.length} vertices, ${model.triangleCount()} triangles');
    }
    catch (e:Dynamic)
    {
      trace('[GOLDEN 3D] Could not load "$path": $e');
      model = ObjModel.cube();
    }
    redraw();
  }

  public function redraw():Void
  {
    if (model == null) return;
    view.render(model, pixels);
    dirty = true;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (spinSpeed != 0)
    {
      view.yaw += spinSpeed * elapsed;
      redraw();
    }
  }
}
