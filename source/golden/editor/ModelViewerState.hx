package golden.editor;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import funkin.util.FileUtil;
import golden.editor.EditorUI;
import golden.three.ObjModel;
import golden.three.SoftRenderer;
import haxe.io.Path;
import openfl.display.BitmapData;

/**
 * Golden Engine — 3D Model Viewer: the first step of 3D support. Opens Wavefront OBJ models (built-in
 * examples, or files imported into the mod's `models/` folder), shows them with the CPU renderer
 * (drag = rotate, wheel = zoom), and gives the HScript line that puts the model in the game as a
 * golden.three.Model3DSprite. There is no 3D stage, lighting setup, texturing or animation yet.
 */
class ModelViewerState extends GoldenEditorState
{
  static inline var SIZE:Int = 480;

  var browser:Browser;
  var inspector:Inspector;
  var inspectorDirty:Bool = true;
  var model:ObjModel;
  var modelName:String = 'Cube';
  var modelPath:String = '';
  var view:SoftRenderer;
  var canvas:BitmapData;
  var sprite:FlxSprite;
  var colorText:String = '#FFC83D';
  var spin:Float = 0;
  var dragFrom:Null<{x:Float, y:Float, yaw:Float, pitch:Float}> = null;
  var needsRender:Bool = true;

  public function new()
    super('3D Model Viewer');

  override function buildEditor():Void
  {
    view = new SoftRenderer(SIZE, SIZE);
    canvas = new BitmapData(SIZE, SIZE, true, 0);
    sprite = new FlxSprite().loadGraphic(canvas);
    sprite.screenCenter();
    add(sprite);
    camWorld.zoom = 1;
    centerWorkspaceOn(FlxG.width / 2, FlxG.height / 2);
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    browser.onSelect = it ->
    {
      var d:Dynamic = it.data;
      if (d.kind == 'builtin') loadBuiltin(d.name) else if (d.kind == 'file') loadFile(d.path);
    };
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('Import OBJ...', importObj, 'Copy a .obj model into the mod (models/)');
    rebuildBrowser();
    loadBuiltin('Cube');
  }

  /** Built-in example models, generated in code. */
  static function builtin(name:String):ObjModel
  {
    return switch (name)
    {
      case 'Arrow (FNF note)':
        // an up arrow outline extruded to 3D
        var pts = [[0.0, 1.0], [0.9, 0.05], [0.4, 0.05], [0.4, -1.0], [-0.4, -1.0], [-0.4, 0.05], [-0.9, 0.05]];
        var s = new StringBuf();
        for (z in [-0.25, 0.25])
          for (p in pts)
            s.add('v ${p[0]} ${p[1]} $z\n');
        var n = pts.length;
        // front/back caps as fans from the tip (the outline is convex around the tip for these faces)
        s.add('f 1 3 2\nf 1 4 3\nf 1 5 4\nf 1 6 5\nf 1 7 6\n');
        s.add('f ${n + 1} ${n + 2} ${n + 3}\nf ${n + 1} ${n + 3} ${n + 4}\nf ${n + 1} ${n + 4} ${n + 5}\nf ${n + 1} ${n + 5} ${n + 6}\nf ${n + 1} ${n + 6} ${n + 7}\n');
        for (i in 0...n)
        {
          var j = (i + 1) % n;
          s.add('f ${i + 1} ${j + 1} ${j + n + 1} ${i + n + 1}\n');
        }
        ObjModel.parse(s.toString());
      case 'Pyramid':
        ObjModel.parse('v 0 1 0\nv -1 -1 -1\nv 1 -1 -1\nv 1 -1 1\nv -1 -1 1\nf 1 3 2\nf 1 4 3\nf 1 5 4\nf 1 2 5\nf 2 3 4 5\n');
      default:
        ObjModel.cube();
    }
  }

  function rebuildBrowser():Void
  {
    var items:Array<BrowserItem> = [];
    for (n in ['Cube', 'Pyramid', 'Arrow (FNF note)'])
      items.push({folder: 'Examples', label: n, data: {kind: 'builtin', name: n}});
    var dir = EditorFiles.modPath('models');
    if (dir != null) for (f in EditorFiles.listFiles(dir, ['obj']))
      items.push({folder: 'Mod models', label: f, data: {kind: 'file', path: 'models/$f'}});
    items.push({folder: 'Mod models', label: 'Import OBJ...', data: {kind: 'import'}});
    browser.setItems(items);
  }

  function setModel(m:ObjModel, name:String, path:String):Void
  {
    model = m;
    model.normalize(2);
    modelName = name;
    modelPath = path;
    needsRender = inspectorDirty = true;
    trace('[GOLDEN EDITOR] 3D Model Viewer: "$name" ${model.vertices.length} vertices, ${model.triangleCount()} triangles'
      + (model.warnings.length > 0 ? ' (${model.warnings.length} warnings)' : ''));
  }

  function loadBuiltin(name:String):Void
    setModel(builtin(name), name, '');

  function loadFile(rel:String):Void
  {
    var full = EditorFiles.modPath(rel);
    var text = full != null ? EditorFiles.loadText(full) : null;
    if (text == null)
    {
      notify('Could not read $rel', 0xFFFF5C5C);
      return;
    }
    try
      setModel(ObjModel.parse(text), Path.withoutDirectory(rel), rel)
    catch (e:Dynamic)
    {
      notify('Not a usable OBJ model: $e', 0xFFFF5C5C);
      trace('[GOLDEN EDITOR] 3D Model Viewer: $rel: $e');
    }
  }

  function importObj():Void
  {
    #if sys
    FileUtil.browseForFile('3D model (.obj)', [new openfl.net.FileFilter('OBJ 3D model', '*.obj')], file ->
    {
      var name = EditorFiles.safeId(Path.withoutExtension(Path.withoutDirectory(file.fullPath))) + '.obj';
      var err = EditorFiles.saveText(EditorFiles.modPath('models/$name'), sys.io.File.getContent(file.fullPath));
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      rebuildBrowser();
      loadFile('models/$name');
    }, () -> {});
    #end
  }

  override function serialize():String
    return '';

  override function deserialize(s:String):Void {}

  override function save():Null<String>
    return null;

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    inspector.addHeader('Model: $modelName');
    inspector.addNote('${model.vertices.length} vertices, ${model.triangleCount()} triangles' + (model.warnings.length > 0 ? '\n${model.warnings.length} lines skipped: ${model.warnings[0]}' : ''));
    inspector.addNumber('Turn (yaw)', () -> view.yaw, v -> setView(() -> view.yaw = v), 5);
    inspector.addNumber('Tilt (pitch)', () -> view.pitch, v -> setView(() -> view.pitch = Math.max(-89, Math.min(89, v))), 5);
    inspector.addNumber('Distance', () -> view.distance, v -> setView(() -> view.distance = Math.max(2.2, v)), 0.25, 2.2, 30);
    inspector.addText('Colour', () -> colorText, v ->
    {
      colorText = v.trim();
      setView(() -> view.color = (FlxColor.fromString(colorText) ?? FlxColor.WHITE) & 0xFFFFFF);
    });
    inspector.addToggle('Wireframe', () -> view.wireframe, v -> setView(() -> view.wireframe = v));
    inspector.addNumber('Spin (deg/s)', () -> spin, v -> spin = v, 15, -360, 360);
    inspector.addHeader('Use it in the game');
    var p = modelPath == '' ? 'models/your-model.obj' : modelPath;
    inspector.addNote('In an HScript (.hxc) module or stage script:\n\nvar m = new golden.three.Model3DSprite("$p", 256, 256);\nm.spinSpeed = 45;\nPlayState.instance.currentStage.add(m);');
    inspector.addNote('Limits: CPU drawing (keep models to a few thousand triangles), one colour per material, no textures or animation yet.', 0xFFFFB347);
  }

  function setView(fn:Void->Void):Void
  {
    fn();
    needsRender = true;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;
    if (armed && subState == null)
    {
      var p = FlxG.mouse.getViewPosition(camUI);
      if (FlxG.mouse.justPressed && mouseInWorkspace()) dragFrom = {x: p.x, y: p.y, yaw: view.yaw, pitch: view.pitch};
      if (dragFrom != null && FlxG.mouse.pressed)
      {
        view.yaw = dragFrom.yaw + (p.x - dragFrom.x) * 0.5;
        view.pitch = Math.max(-89, Math.min(89, dragFrom.pitch + (p.y - dragFrom.y) * 0.5));
        needsRender = true;
      }
      if (dragFrom != null && !FlxG.mouse.pressed)
      {
        dragFrom = null;
        trace('[GOLDEN EDITOR] 3D Model Viewer: view turned to ${Math.round(view.yaw)}, ${Math.round(view.pitch)}');
        inspectorDirty = true;
      }
      p.put();
    }
    if (spin != 0)
    {
      view.yaw += spin * elapsed;
      needsRender = true;
    }
    if (needsRender && model != null)
    {
      needsRender = false;
      view.render(model, canvas);
      sprite.dirty = true;
    }
    if (inspectorDirty) rebuildInspector();
  }
}
