package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxColor;
import funkin.data.song.SongRegistry;
import funkin.util.FileUtil;
import golden.editor.EditorUI;

using StringTools;

/**
 * Golden Engine — Note Skin Editor. Creates FNF note styles (data/notestyles/<id>.json, the format
 * gameplay loads) from an existing one, with imported textures (a Sparrow PNG + XML per part: notes,
 * receptors, hold notes), editable animation prefixes and scales, per-direction colours (Golden:
 * data/golden/notecolors.json, applied in gameplay), a live preview of all four directions, and
 * "Use in song" (writes a copy of the song's metadata in the mod with this note style).
 */
class NoteSkinEditorState extends GoldenEditorState
{
  static var colorCache:Null<Dynamic> = null;

  /** Per-direction tints for a note style (or null). */
  public static function tintsFor(styleId:String):Null<Array<FlxColor>>
  {
    if (colorCache == null)
    {
      colorCache = {};
      var p = Paths.json('golden/notecolors');
      if (Assets.exists(p))
      {
        try
          colorCache = haxe.Json.parse(Assets.getText(p))
        catch (e:Dynamic)
          trace('[GOLDEN] Invalid $p: $e');
      }
    }
    var v:Array<Dynamic> = Reflect.field(colorCache, styleId);
    if (v == null || v.length < 4) return null;
    return [for (c in v) FlxColor.fromString(Std.string(c)) ?? FlxColor.WHITE];
  }

  public static function clearColors():Void
    colorCache = null;

  static final DIRS:Array<String> = ['left', 'down', 'up', 'right'];

  var styleId:String = 'golden-notes';
  var style:Dynamic;
  var tints:Array<String> = ['#FFFFFF', '#FFFFFF', '#FFFFFF', '#FFFFFF'];
  var browser:Browser;
  var inspector:Inspector;
  var inspectorDirty:Bool = true;
  var preview:FlxSpriteGroup;
  var songChoice:String = 'bopeebo';
  var pressed:Bool = false;

  // ---- one-note generator + drawing ----
  /** Generated, editable parts (null = the skin uses its own textures). */
  var parts:Null<Map<String, openfl.display.BitmapData>> = null;
  var genSource:Null<openfl.display.BitmapData> = null;
  var genPoints:String = 'up';
  var genColors:Array<String> = ['#C24B99', '#00FFFF', '#12FA05', '#F9393F'];
  var genKeep:Bool = false;
  var genGlow:Float = 1.0;
  /** Bumped on every generate / paint stroke so undo history and "unsaved" notice the change. */
  var genVersion:Int = 0;
  var tool:String = 'none';
  var brushColor:String = '#FFFFFF';
  var brushSize:Float = 6;
  var strokeUndo:Array<{key:String, bmp:openfl.display.BitmapData}> = [];
  var painting:Null<String> = null;
  var partSprites:Array<{key:String, s:FlxSprite}> = [];
  var previewMode:Int = 0; // 0 static, 1 press, 2 confirm

  public function new()
    super('Note Skin Editor');

  // Psych Engine layout: floating grey boxes over a full-window preview (user direction 2026-11-30)
  override function floatingUI():Bool
    return true;

  override function buildEditor():Void
  {
    preview = new FlxSpriteGroup();
    add(preview);
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    browser.onSelect = it -> loadStyle(it.data.id, it.data.copy == true);
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('Press / Confirm', () ->
    {
      pressed = !pressed;
      previewMode = (previewMode + 1) % 4;
      refreshPreview();
      trace('[GOLDEN EDITOR] Note Skin Editor: receptors shown ${["static", "pressed", "confirm (glow)", "with note splashes"][previewMode]}');
    }, 'Show the receptors static / pressed / confirm (glow)');
    camWorld.zoom = 0.8;
    centerWorkspaceOn(FlxG.width / 2, FlxG.height / 2);
    var items:Array<BrowserItem> = [];
    for (id in funkin.data.notestyle.NoteStyleRegistry.instance.listEntryIds())
    {
      items.push({folder: 'Edit', label: id, data: {id: id, copy: false}});
      items.push({folder: 'New skin based on', label: id, data: {id: id, copy: true}});
    }
    browser.setItems(items);
    loadStyle('funkin', true);
  }

  function loadStyle(id:String, copy:Bool):Void
  {
    try
    {
      style = haxe.Json.parse(Assets.getText(Paths.json('notestyles/$id')));
    }
    catch (e:Dynamic)
    {
      notify('Could not read note style "$id": $e', 0xFFFF5C5C);
      return;
    }
    if (copy)
    {
      var n = 1;
      while (funkin.data.notestyle.NoteStyleRegistry.instance.hasEntry('golden-notes$n'))
        n++;
      styleId = 'golden-notes$n';
      style.name = 'Golden Notes $n';
      if (id != 'funkin') style.fallback = style.fallback ?? 'funkin';
    }
    else
      styleId = id;
    parts = null;
    strokeUndo = [];
    if (!copy) loadSavedParts();
    clearColors();
    var t = tintsFor(styleId);
    tints = t != null ? [for (c in t) '#' + c.toHexString(false, false)] : ['#FFFFFF', '#FFFFFF', '#FFFFFF', '#FFFFFF'];
    resetHistory();
    inspectorDirty = true;
    refreshPreview();
    trace('[GOLDEN EDITOR] Note Skin Editor: ${copy ? "new skin from" : "editing"} "$id" as "$styleId"');
  }

  function part(name:String):Dynamic
    return Reflect.field(style.assets, name);

  override function serialize():String
    return haxe.Json.stringify({id: styleId, s: style, t: tints, g: genVersion});

  override function deserialize(s:String):Void
  {
    var o:Dynamic = haxe.Json.parse(s);
    styleId = o.id;
    style = o.s;
    tints = o.t;
    inspectorDirty = true;
    refreshPreview();
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  override function save():Null<String>
  {
    var mod = EditorFiles.target();
    if (parts != null)
    {
      var dir = 'notestyles/$styleId';
      var pk = NoteSkinGenerator.pack(parts);
      var png = golden.editor.anim.RigExport.png;
      var e1 = EditorFiles.saveBytes(EditorFiles.modPath('images/$dir/notes.png', mod), png(pk.notes));
      if (e1 == null) e1 = EditorFiles.saveText(EditorFiles.modPath('images/$dir/notes.xml', mod), pk.notesXml);
      if (e1 == null) e1 = EditorFiles.saveBytes(EditorFiles.modPath('images/$dir/strumline.png', mod), png(pk.strum));
      if (e1 == null) e1 = EditorFiles.saveText(EditorFiles.modPath('images/$dir/strumline.xml', mod), pk.strumXml);
      if (e1 == null) e1 = EditorFiles.saveBytes(EditorFiles.modPath('images/$dir/hold.png', mod), png(pk.hold));
      if (e1 == null) e1 = EditorFiles.saveBytes(EditorFiles.modPath('images/$dir/splashes.png', mod), png(pk.splash));
      if (e1 == null) e1 = EditorFiles.saveText(EditorFiles.modPath('images/$dir/splashes.xml', mod), pk.splashXml);
      // the parts stay editable: keep them next to the skin
      if (e1 == null) for (k => b in parts)
      {
        e1 = EditorFiles.saveBytes(EditorFiles.modPath('golden/noteskins/$styleId/parts/$k.png', mod), png(b));
        if (e1 != null) break;
      }
      if (e1 != null) return e1;
      NoteSkinGenerator.applyToStyle(style, dir);
      trace('[GOLDEN EDITOR] Note Skin Editor: packed generated skin "$styleId" (notes, receptors with glow, holds)');
    }
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/notestyles/$styleId.json', mod), style);
    if (err != null) return err;
    var cp = EditorFiles.modPath('data/golden/notecolors.json', mod);
    var colors:Dynamic = EditorFiles.exists(cp) ? (EditorFiles.loadJson(cp) ?? {}) : {};
    if (tints.foreach(t -> t.toUpperCase() == '#FFFFFF')) Reflect.deleteField(colors, styleId) else Reflect.setField(colors, styleId, tints);
    err = EditorFiles.saveJson(cp, colors);
    if (err != null) return err;
    clearColors();
    EditorFiles.reloadGameContent();
    if (parts != null) checkSplashesInGame();
    return null;
  }

  /** Ask FNF to build a note splash from the saved style: proves the game reads the generated sheet. */
  function checkSplashesInGame():Void
  {
    try
    {
      var ns = funkin.data.notestyle.NoteStyleRegistry.instance.fetchEntry(styleId);
      if (ns == null) return;
      var sp = new funkin.play.notes.NoteSplash(ns);
      var anims = sp.animation.getAnimationList().length;
      trace('[GOLDEN EDITOR] Note Skin Editor: FNF builds note splashes for "$styleId" with $anims animations');
      sp.destroy();
    }
    catch (e:Dynamic)
      trace('[GOLDEN EDITOR] Note Skin Editor: note splash check failed: $e');
  }

  /** Write a copy of the song's metadata into the mod with this note style. */
  function useInSong():Void
  {
    if (dirty) doSave();
    var path = Paths.json('songs/$songChoice/$songChoice-metadata');
    var meta:Dynamic = null;
    try
      meta = haxe.Json.parse(Assets.getText(path))
    catch (e:Dynamic)
    {
      notify('Could not read $path: $e', 0xFFFF5C5C);
      return;
    }
    meta.playData.noteStyle = styleId;
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/songs/$songChoice/$songChoice-metadata.json'), meta);
    if (err != null)
    {
      notify(err, 0xFFFF5C5C);
      return;
    }
    EditorFiles.reloadGameContent();
    notify('"$songChoice" now uses "$styleId" (copy of its metadata in the mod).', 0xFF6BE36B);
    trace('[GOLDEN EDITOR] Note Skin Editor: $songChoice uses $styleId');
  }

  function importPart(partName:String):Void
  {
    #if sys
    FileUtil.browseForFile('Import $partName texture (PNG with a matching XML next to it)', [FileUtil.FILE_FILTER_PNG], file ->
    {
      var png = file.fullPath;
      var xml = haxe.io.Path.withoutExtension(png) + '.xml';
      if (!sys.FileSystem.exists(xml))
      {
        notify('No XML next to the PNG (${haxe.io.Path.withoutDirectory(xml)}): note textures must be Sparrow sheets.', 0xFFFF5C5C);
        return;
      }
      var key = 'notestyles/$styleId/$partName';
      EditorFiles.saveBytes(EditorFiles.modPath('images/$key.png'), sys.io.File.getBytes(png));
      EditorFiles.saveText(EditorFiles.modPath('images/$key.xml'), sys.io.File.getContent(xml));
      part(partName).assetPath = key;
      changed();
      notify('Imported $partName texture as images/$key.png (save to reload it in the preview).');
    }, () -> {});
    #end
  }

  static function atlasOf(path:String):Null<flixel.graphics.frames.FlxAtlasFrames>
  {
    var lib:Null<String> = null;
    var key = path;
    if (path.indexOf(':') >= 0)
    {
      lib = path.split(':')[0];
      key = path.split(':')[1];
    }
    if (!Assets.exists(Paths.image(key, lib))) return null;
    return Paths.getSparrowAtlas(key, lib);
  }

  function loadSavedParts():Void
  {
    var dir = EditorFiles.modPath('golden/noteskins/$styleId/parts');
    if (dir == null || !EditorFiles.exists(dir)) return;
    var m:Map<String, openfl.display.BitmapData> = [];
    for (k in NoteSkinGenerator.partKeys())
    {
      var b = golden.editor.anim.RigExport.loadImage(haxe.io.Path.join([dir, '$k.png']));
      if (b == null && k.startsWith('splash')) continue; // skins saved before splashes existed
      if (b == null) return;
      m.set(k, b);
    }
    parts = m;
    trace('[GOLDEN EDITOR] Note Skin Editor: editable parts of "$styleId" loaded');
  }

  function importNote():Void
  {
    #if sys
    FileUtil.browseForFile('One note image (PNG): the skin is generated from it', [FileUtil.FILE_FILTER_PNG], file ->
    {
      var b = golden.editor.anim.RigExport.loadImage(file.fullPath);
      if (b == null)
      {
        notify('Could not read ${file.fullPath}.', 0xFFFF5C5C);
        return;
      }
      genSource = b;
      trace('[GOLDEN EDITOR] Note Skin Editor: note image ${haxe.io.Path.withoutDirectory(file.fullPath)} (${b.width}x${b.height})');
      generate();
    }, () -> {});
    #end
  }

  function generate():Void
  {
    if (genSource == null)
    {
      notify('Import a note image first.', 0xFFFFB347);
      return;
    }
    var cols = [for (c in genColors) (FlxColor.fromString(c) ?? FlxColor.WHITE) & 0xFFFFFF];
    parts = NoteSkinGenerator.generate(genSource, genPoints, cols, genKeep, genGlow);
    // colours are baked into the images: no extra tint in gameplay
    tints = ['#FFFFFF', '#FFFFFF', '#FFFFFF', '#FFFFFF'];
    strokeUndo = [];
    genVersion++;
    changed();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Note Skin Editor: generated ${Lambda.count(parts)} parts (arrow points $genPoints${genKeep ? ", own colours" : ""})');
    notify('Skin generated: notes, receptors (static / press / glow) and holds. Paint on any part, then save.');
  }

  function rebuildGenerated():Void
  {
    partSprites = [];
    for (i in 0...4)
    {
      var d = DIRS[i];
      var x = 280 + i * 180.0;
      var rkey = previewMode == 0 ? 'static-$d' : (previewMode == 1 ? 'press-$d' : (previewMode == 2 ? 'confirm-$d-0' : 'splash-$d-0-1'));
      var rows:Array<{key:String, y:Float, sc:Float}> = [{key: rkey, y: 90, sc: 0.7}, {key: 'note-$d', y: 300, sc: 0.7}];
      for (r in rows)
      {
        var sp = new FlxSprite(x, r.y);
        // a copy: Flixel disposes a sprite's image when the sprite is destroyed
        sp.loadGraphic(parts.get(r.key).clone());
        sp.scale.set(r.sc, r.sc);
        sp.updateHitbox();
        sp.antialiasing = true;
        preview.add(sp);
        partSprites.push({key: r.key, s: sp});
      }
      // hold under the note: 3 pieces + the end, centred
      var hx = x + NoteSkinGenerator.CELL * 0.7 / 2 - NoteSkinGenerator.HOLD_W * 0.7 / 2;
      for (j in 0...4)
      {
        var key = j < 3 ? 'hold-$d' : 'end-$d';
        var sp = new FlxSprite(hx, 420 + j * NoteSkinGenerator.HOLD_H * 0.7);
        sp.loadGraphic(parts.get(key).clone());
        sp.scale.set(0.7, 0.7);
        sp.updateHitbox();
        preview.insert(0, sp);
        partSprites.push({key: key, s: sp});
      }
    }
  }

  /** Paint / erase on the generated part under the mouse. */
  function paint():Void
  {
    if (parts == null || tool == 'none' || subState != null) return;
    var m = worldMouse();
    if (FlxG.mouse.justPressed && mouseInWorkspace())
    {
      painting = null;
      var i = partSprites.length - 1;
      while (i >= 0)
      {
        var ps = partSprites[i--];
        if (ps.s.overlapsPoint(m))
        {
          painting = ps.key;
          strokeUndo.push({key: ps.key, bmp: parts.get(ps.key).clone()});
          if (strokeUndo.length > 30) strokeUndo.shift();
          break;
        }
      }
    }
    if (painting != null && FlxG.mouse.pressed)
    {
      var b = parts.get(painting);
      for (ps in partSprites)
      {
        if (ps.key != painting) continue;
        var lx = (m.x - ps.s.x) / ps.s.scale.x, ly = (m.y - ps.s.y) / ps.s.scale.y;
        var r = brushSize;
        var col = tool == 'erase' ? 0 : (0xFF000000 | ((FlxColor.fromString(brushColor) ?? FlxColor.WHITE) & 0xFFFFFF));
        var y0 = Std.int(Math.max(0, ly - r)), y1 = Std.int(Math.min(b.height - 1, ly + r));
        var x0 = Std.int(Math.max(0, lx - r)), x1 = Std.int(Math.min(b.width - 1, lx + r));
        for (yy in y0...y1 + 1)
          for (xx in x0...x1 + 1)
            if ((xx - lx) * (xx - lx) + (yy - ly) * (yy - ly) <= r * r) b.setPixel32(xx, yy, col);
        break;
      }
      // show the stroke on every preview copy of this part
      for (ps in partSprites)
        if (ps.key == painting)
        {
          ps.s.pixels.copyPixels(b, b.rect, new openfl.geom.Point());
          ps.s.dirty = true;
        }
    }
    if (painting != null && !FlxG.mouse.pressed)
    {
      trace('[GOLDEN EDITOR] Note Skin Editor: ${tool == "erase" ? "erased" : "painted"} on $painting');
      painting = null;
      genVersion++;
      changed();
      refreshPreview();
    }
    m.put();
  }

  function undoStroke():Void
  {
    var u = strokeUndo.pop();
    if (u == null || parts == null) return;
    parts.set(u.key, u.bmp);
    genVersion++;
    changed();
    refreshPreview();
    trace('[GOLDEN EDITOR] Note Skin Editor: stroke undone on ${u.key}');
  }

  override function rebuildPreview():Void
  {
    if (preview == null || style == null) return;
    preview.forEach(s -> s.destroy());
    preview.clear();
    if (parts != null)
    {
      rebuildGenerated();
      return;
    }
    var strum:Dynamic = part("noteStrumline");
    var note:Dynamic = part("note");
    var sf = strum != null ? atlasOf(strum.assetPath) : null;
    var nf = note != null ? atlasOf(note.assetPath) : null;
    for (i in 0...4)
    {
      var d = DIRS[i];
      var col = FlxColor.fromString(tints[i]) ?? FlxColor.WHITE;
      var x = 280 + i * 180;
      if (sf != null)
      {
        var s = new FlxSprite(x, 120);
        s.frames = sf;
        var key = d + (pressed ? 'Confirm' : 'Static');
        var pf:Dynamic = Reflect.field(strum.data, key);
        if (pf != null) s.animation.addByPrefix('a', pf.prefix, 24, true);
        s.animation.play('a');
        s.scale.set(strum.scale ?? 0.7, strum.scale ?? 0.7);
        s.updateHitbox();
        s.color = col;
        preview.add(s);
      }
      if (nf != null)
      {
        var n = new FlxSprite(x, 420);
        n.frames = nf;
        var pf:Dynamic = Reflect.field(note.data, d);
        if (pf != null) n.animation.addByPrefix('a', pf.prefix, 24, true);
        n.animation.play('a');
        n.scale.set(note.scale ?? 0.7, note.scale ?? 0.7);
        n.updateHitbox();
        n.color = col;
        preview.add(n);
      }
    }
    if (sf == null || nf == null) notify('Some textures could not be loaded (check the asset paths).', 0xFFFFB347);
  }

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    inspector.addHeader('Make from one note');
    inspector.addNote('Import ONE note image: the four directions, coloured notes, receptors (with a glow when hit) and hold notes are made from it. You can repaint any part afterwards.');
    inspector.addButtons([{caption: 'Import note image...', fn: importNote, tooltip: 'A PNG of one arrow (any colour; white/grey works best for colouring)'}]);
    inspector.addChoice('The arrow points', () -> ['up', 'left', 'down', 'right'], () -> genPoints, v -> genPoints = v);
    for (i in 0...4)
    {
      var idx = i;
      inspector.addText('${DIRS[idx]} note colour', () -> genColors[idx], v -> genColors[idx] = v.trim());
    }
    inspector.addToggle('Keep the image\'s colours', () -> genKeep, v -> genKeep = v);
    inspector.addNumber('Glow strength', () -> genGlow, v -> genGlow = Math.max(0, Math.min(2, v)), 0.1, 0, 2);
    inspector.addButtons([{caption: 'Generate skin', fn: generate, tooltip: 'Make (or remake) all parts from the imported note'}]);
    if (parts != null)
    {
      inspector.addHeader('Draw on the skin');
      inspector.addChoice('Tool', () -> ['none', 'brush', 'erase'], () -> tool, v ->
      {
        tool = v;
        trace('[GOLDEN EDITOR] Note Skin Editor: tool $v');
      });
      inspector.addText('Brush colour', () -> brushColor, v -> brushColor = v.trim());
      inspector.addNumber('Brush size', () -> brushSize, v -> brushSize = Math.max(1, Math.min(40, v)), 1, 1, 40);
      inspector.addButtons([{caption: 'Undo stroke', fn: undoStroke}, {caption: 'Use the original textures', fn: () ->
        {
          parts = null;
          genVersion++;
          changed();
          refreshPreview();
          inspectorDirty = true;
        }, tooltip: 'Forget the generated parts (the style keeps its texture paths)'}]);
      inspector.addNote('Pick a tool and paint on any receptor, note or hold in the preview. "Press / Confirm" shows the pressed and glowing receptors.');
    }
    inspector.addHeader('Note skin');
    inspector.addText('Skin ID', () -> styleId, v ->
    {
      styleId = EditorFiles.safeId(v);
      changed();
    });
    inspector.addText('Name', () -> style.name ?? '', v -> edit(() -> style.name = v));
    inspector.addText('Author', () -> style.author ?? '', v -> edit(() -> style.author = v));
    inspector.addText('Fallback', () -> style.fallback ?? '', v -> edit(() -> style.fallback = v.trim() == '' ? null : v.trim()));
    inspector.addHeader('Colours');
    for (i in 0...4)
    {
      var idx = i;
      inspector.addText('${DIRS[idx]} colour', () -> tints[idx], v -> edit(() -> tints[idx] = v.trim()));
    }
    for (pn in ['note', 'noteStrumline', 'holdNote'])
    {
      var p:Dynamic = part(pn);
      if (p == null) continue;
      inspector.addHeader(pn == 'note' ? 'Notes (textures)' : (pn == 'noteStrumline' ? 'Receptors (textures)' : 'Hold notes / ends (textures)'), true);
      inspector.addText('$pn asset', () -> p.assetPath, v -> edit(() -> p.assetPath = v.trim()));
      inspector.addNumber('$pn scale', () -> p.scale ?? 1.0, v -> edit(() -> p.scale = v), 0.05, 0.05, 5);
      inspector.addButtons([{caption: 'Import $pn texture...', fn: () -> importPart(pn)}]);
      if (pn == 'note') for (d in DIRS)
      {
        var dd:Dynamic = Reflect.field(p.data, d);
        if (dd != null) inspector.addText('$d prefix', () -> dd.prefix, v -> edit(() -> dd.prefix = v));
      }
    }
    inspector.addHeader('Use in a song');
    inspector.addChoice('Song', () -> SongRegistry.instance.listEntryIds(), () -> songChoice, v -> songChoice = v);
    inspector.addButtons([{caption: 'Use in song', fn: useInSong, tooltip: 'Copy the song metadata into the mod with this note style'}]);
  }

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
  }

  override public function changed(?what:String):Void
  {
    super.changed(what);
    inspector.refresh();
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;
    if (armed) paint();
    if (inspectorDirty) rebuildInspector();
  }
}
