package golden.editor;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageRegistry;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import golden.GoldenLighting;
import golden.editor.EditorUI;
import golden.editor.PsychBox;

using StringTools;

/**
 * Golden Engine — Song Lighting editor (user request 2026-11-30; replaces the Song Editor card).
 * Lights a song's real stage and characters: darkness over the whole stage, dark areas (feathered
 * rectangles, behind or in front of the characters), soft lights (fixed, on a character, or hanging from
 * an animated sprite sheet such as a swinging light bulb, with flicker) and shadows under the characters.
 * Saved as data/golden/lighting/<song>.json; PlayState applies it (golden.GoldenLighting).
 */
class SongLightingState extends GoldenEditorState
{
  var songId:String = 'bopeebo';
  var cfg:Dynamic;
  var stage:Null<Stage> = null;
  var lit:Array<FlxSprite> = [];
  var inspector:Inspector;
  var inspectorDirty:Bool = true;
  /** Selected item: "light:<i>", "zone:<i>", "shadow:<bf|dad|gf>" or null. */
  var sel:Null<String> = null;
  var listBox:PsychBox;
  var songBox:PsychBox;
  var marks:Array<FlxSprite> = [];
  var drag:Null<{mode:String, mx:Float, my:Float, a:Float, b:Float}> = null;
  var existingKey:String = '';

  static final CHARS:Array<String> = ['bf', 'dad', 'gf'];
  static final CHAR_NAMES:Map<String, String> = ['bf' => 'Boyfriend', 'dad' => 'Opponent', 'gf' => 'Girlfriend'];

  public function new(?song:String)
  {
    super('Song Lighting');
    if (song != null) songId = song;
  }

  override function floatingUI():Bool
    return true;

  override function floatTools():Bool
    return false;

  override function showShortcutHelp():Bool
    return false;

  override function floatTitle(panel:flixel.group.FlxSpriteGroup):String
    return 'Properties';

  override function buildEditor():Void
  {
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    if (!SongRegistry.instance.hasEntry(songId))
    {
      var ids = SongRegistry.instance.listEntryIds();
      if (ids.length > 0) songId = ids[0];
    }
    loadSong(songId);

    // list of lights / dark areas / shadows (top-left, Psych Sprite List style)
    listBox = box(new PsychBox('lighting', 10, 40, 250, 236, ['Lighting']));
    listBox.radioList('Lighting', 8, 8, 234, 9, () -> items(), k -> k == sel, (k, shift) -> select(k));
    var btns = box(new PsychBox('lightbuttons', 272, 60, 120, 150, ['Buttons'], true));
    btns.dropButton('Buttons', 0, 0, 120, 'Add Light', () -> ['Glow', 'Light bulb (sprite sheet)...', 'Existing sprite sheet...', 'Glow on Boyfriend', 'Glow on Opponent'],
      v -> addLight(v), 0xFF1E8C1E, 'A soft light (optionally hanging from an animated sprite sheet)');
    btns.button('Buttons', 0, 30, 120, 'Add Dark Area', addZone, 'A dark rectangle with soft edges', 0xFF5A3C8C);
    btns.button('Buttons', 0, 60, 120, 'Duplicate', duplicateSel, 'Duplicate the selected light / dark area', 0xFF2442D6);
    btns.button('Buttons', 0, 90, 120, 'Delete', deleteSel, 'Delete the selected light / dark area (Delete)', 0xFFD62424);

    // song settings (bottom-left)
    songBox = box(new PsychBox('songlight', 10, FlxG.height - 196, 330, 166, ['Song', 'File']));
    var b = songBox;
    b.onTab = v -> trace('[GOLDEN EDITOR] Song Lighting: tab "$v"');
    b.label('Song', 10, 6, 'Song:');
    b.dropdown('Song', 10, 22, 180, () ->
    {
      var ids = SongRegistry.instance.listEntryIds();
      ids.sort((x, y) -> x < y ? -1 : (x > y ? 1 : 0));
      return ids;
    }, () -> songId, v -> confirmDiscard(() -> loadSong(v)), 'Song');
    b.button('Song', 200, 20, 120, 'Test Song', testSong, 'Save, then play the song with this lighting (F9 returns here)');
    b.label('Song', 10, 50, 'Darkness (whole stage):');
    b.stepper('Song', 10, 66, 70, () -> cfg.darkness ?? 0.0, v -> edit(() -> cfg.darkness = clamp01(v)), 0.05, 0, 1, 'Darkness');
    b.label('Song', 170, 50, 'Dark colour:');
    b.field('Song', 170, 66, 100, () -> cfg.darkColor ?? '#05050F', v -> edit(() -> cfg.darkColor = v.trim()), 'Dark colour');
    b.button('Song', 10, 100, 150, 'Save', doSave, 'Save into the target mod (Ctrl+S)');
    b.button('Song', 170, 100, 150, 'Clear Lighting', () -> edit(() ->
    {
      cfg = emptyCfg();
      sel = null;
    }), 'Remove all lights, dark areas and shadows of this song', 0xFFD62424);
    b.liveLabel('Song', 10, 132, 310, () -> 'Saving into: ' + (EditorFiles.target() ?? '(no mod)'), 0xFFCFCFCF);
    b.button('File', 10, 8, 150, 'Undo', undo, 'Undo (Ctrl+Z)');
    b.button('File', 170, 8, 150, 'Redo', redo, 'Redo (Ctrl+Y)');
    b.button('File', 10, 40, 150, 'Change Mod', cycleTarget, 'Mod the editor saves into (click to cycle)');
    b.button('File', 10, 72, 150, 'Editors', () ->
    {
      exitTarget = 'hub';
      leave();
    }, 'Back to the Editors list');
    b.button('File', 170, 72, 150, 'Main Menu', () ->
    {
      exitTarget = 'menu';
      leave();
    }, 'Back to the main menu (Esc)');
    resetHistory();
    trace('[GOLDEN EDITOR] Song Lighting: ready ("$songId")');
  }

  // ---- song + stage preview

  static function emptyCfg():Dynamic
    return {
      version: 1,
      darkness: 0.0,
      darkColor: '#05050F',
      zones: [],
      lights: [],
      shadows: {}
    };

  static inline function clamp01(v:Float):Float
    return Math.round(Math.max(0, Math.min(1, v)) * 100) / 100;

  function loadSong(id:String):Void
  {
    releaseStage();
    songId = id;
    sel = null;
    cfg = GoldenLighting.load(id) ?? emptyCfg();
    if (cfg.zones == null) cfg.zones = [];
    if (cfg.lights == null) cfg.lights = [];
    if (cfg.shadows == null) cfg.shadows = {};
    var song = SongRegistry.instance.fetchEntry(id);
    var diffs = song?.listDifficulties() ?? [];
    var chart = song?.getDifficulty(diffs.length > 0 ? diffs[0] : null);
    var stageId:String = chart?.stage ?? 'mainStage';
    if (stageId == '') stageId = 'mainStage';
    try
    {
      stage = StageRegistry.instance.fetchEntry(stageId);
      if (stage != null)
      {
        Paths.setCurrentLevel(@:privateAccess stage._data?.directory ?? 'shared');
        stage.revive();
        ScriptEventDispatcher.callEvent(stage, new ScriptEvent(CREATE, false));
        insert(0, stage);
        var cd = chart?.characters;
        if (cd != null)
        {
          for (p in [{id: cd.girlfriend, t: GF}, {id: cd.player, t: BF}, {id: cd.opponent, t: DAD}])
          {
            if (p.id == null || p.id == '') continue;
            var c:Null<BaseCharacter> = CharacterDataParser.fetchCharacter(p.id);
            if (c != null) stage.addCharacter(c, p.t);
          }
        }
        stage.refresh();
        camWorld.zoom = stage.camZoom;
        var bf = stage.getBoyfriend(), dad = stage.getDad();
        if (bf != null && dad != null) centerWorkspaceOn((bf.cameraFocusPoint.x + dad.cameraFocusPoint.x) / 2, (bf.cameraFocusPoint.y + dad.cameraFocusPoint.y) / 2);
      }
    }
    catch (e:Dynamic)
    {
      trace('[GOLDEN EDITOR] Song Lighting stage "$stageId": $e');
      stage = null;
    }
    resetHistory();
    inspectorDirty = true;
    listBox?.refresh();
    songBox?.refresh();
    refreshPreview();
    trace('[GOLDEN EDITOR] Song Lighting: opened "$id" (stage $stageId, ${(cfg.lights : Array<Dynamic>).length} lights, ${(cfg.zones : Array<Dynamic>).length} dark areas)');
  }

  function releaseStage():Void
  {
    if (stage == null) return;
    GoldenLighting.detach(stage, lit);
    remove(stage, true);
    try
      ScriptEventDispatcher.callEvent(stage, new ScriptEvent(DESTROY, false))
    catch (e:Dynamic) {}
    stage = null;
  }

  override function rebuildPreview():Void
  {
    if (stage == null) return;
    GoldenLighting.detach(stage, lit);
    lit = GoldenLighting.attach(stage, cfg);
  }

  // ---- items

  function lights():Array<Dynamic>
    return cfg.lights;

  function zones():Array<Dynamic>
    return cfg.zones;

  function shadow(id:String, create:Bool = false):Null<Dynamic>
  {
    var s:Dynamic = Reflect.field(cfg.shadows, id);
    if (s == null && create)
    {
      s = {on: false, alpha: 0.5, width: 1.0, height: 0.2, offsetX: 0.0, offsetY: 0.0};
      Reflect.setField(cfg.shadows, id, s);
    }
    return s;
  }

  function items():Array<{key:String, label:String}>
  {
    var out:Array<{key:String, label:String}> = [];
    for (c in CHARS)
    {
      var s = shadow(c);
      out.push({key: 'shadow:$c', label: '- Shadow: ${CHAR_NAMES.get(c)}' + (s != null && s.on != false ? ' (on)' : '') + ' -'});
    }
    var ls = lights();
    for (i in 0...ls.length)
    {
      var l = ls[i];
      var what = l.bulb != null && (l.bulb.image ?? '') != '' ? 'bulb ${haxe.io.Path.withoutDirectory(l.bulb.image)}' : ((l.follow ?? '') != '' ? 'on ${CHAR_NAMES.get(l.follow) ?? l.follow}' : 'glow');
      out.push({key: 'light:$i', label: 'Light ${i + 1} ($what)'});
    }
    var zs = zones();
    for (i in 0...zs.length)
      out.push({key: 'zone:$i', label: 'Dark area ${i + 1}' + (zs[i].front == true ? ' (front)' : '')});
    return out;
  }

  function selIndex():Int
    return sel == null ? -1 : (Std.parseInt(sel.substr(sel.indexOf(':') + 1)) ?? -1);

  function selKind():String
    return sel == null ? '' : sel.substr(0, sel.indexOf(':'));

  function select(k:Null<String>):Void
  {
    sel = k;
    inspectorDirty = true;
    listBox?.refresh();
    if (k != null) trace('[GOLDEN EDITOR] Song Lighting: selected $k');
  }

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
    inspectorDirty = true;
    listBox?.refresh();
    songBox?.refresh();
  }

  function addLight(how:String):Void
  {
    var c = worldAt(FlxG.width / 2, FlxG.height / 2);
    var l:Dynamic = {
      x: Math.round(c.x),
      y: Math.round(c.y),
      radius: 300.0,
      color: '#FFE9A8',
      intensity: 0.7,
      flicker: 0.0,
      follow: '',
      offsetX: 0.0,
      offsetY: 0.0
    };
    switch (how)
    {
      case 'Glow on Boyfriend':
        l.follow = 'bf';
      case 'Glow on Opponent':
        l.follow = 'dad';
      case 'Light bulb (sprite sheet)...':
        importSheet(k -> pushLight(l, k));
        return;
      case 'Existing sprite sheet...':
        openSubState(new golden.ui.GoldenDialogs.GoldenPromptSubState('Image key of the sprite sheet (images/<key>.png, + .xml if animated):', existingKey, v ->
        {
          existingKey = v.trim();
          if (existingKey == '') return;
          if (!Assets.exists(Paths.image(existingKey)))
          {
            notify('images/$existingKey.png not found.', 0xFFFF5C5C);
            return;
          }
          edit(() -> pushLight(l, existingKey));
        }));
        return;
      default:
    }
    edit(() -> pushLight(l, null));
  }

  function pushLight(l:Dynamic, bulbKey:Null<String>):Void
  {
    if (bulbKey != null)
    {
      l.bulb = {image: bulbKey, anim: '', fps: 24.0, scale: 1.0, sway: 10.0, swaySpeed: 0.4};
      l.y = l.y - 200;
    }
    lights().push(l);
    sel = 'light:${lights().length - 1}';
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Song Lighting: light added' + (bulbKey != null ? ' (sprite sheet $bulbKey)' : ((l.follow ?? '') != '' ? ' (on ${l.follow})' : '')));
  }

  function addZone():Void
  {
    var c = worldAt(FlxG.width / 2, FlxG.height / 2);
    edit(() ->
    {
      zones().push({x: Math.round(c.x - 300), y: Math.round(c.y - 200), w: 600.0, h: 400.0, alpha: 0.7, color: '#000000', feather: 0.3, front: false});
      sel = 'zone:${zones().length - 1}';
    });
    trace('[GOLDEN EDITOR] Song Lighting: dark area added');
  }

  function duplicateSel():Void
  {
    var i = selIndex();
    var list:Null<Array<Dynamic>> = selKind() == 'light' ? lights() : (selKind() == 'zone' ? zones() : null);
    if (list == null || i < 0 || i >= list.length) return;
    edit(() ->
    {
      var c:Dynamic = haxe.Json.parse(haxe.Json.stringify(list[i]));
      c.x = (c.x ?? 0.0) + 40;
      c.y = (c.y ?? 0.0) + 40;
      list.push(c);
      sel = '${selKind()}:${list.length - 1}';
    });
    trace('[GOLDEN EDITOR] Song Lighting: duplicated $sel');
  }

  function deleteSel():Void
  {
    var i = selIndex();
    var list:Null<Array<Dynamic>> = selKind() == 'light' ? lights() : (selKind() == 'zone' ? zones() : null);
    if (list == null || i < 0 || i >= list.length) return;
    var was = sel;
    edit(() ->
    {
      list.splice(i, 1);
      sel = null;
    });
    trace('[GOLDEN EDITOR] Song Lighting: deleted $was');
  }

  /** Copy a sprite sheet PNG (+ its XML when there is one) into images/lighting/ of the mod. */
  function importSheet(use:String->Void):Void
  {
    #if sys
    funkin.util.FileUtil.browseForFile('Light sprite sheet (PNG, + XML next to it if animated)', [funkin.util.FileUtil.FILE_FILTER_PNG], file ->
    {
      var src = file.fullPath;
      var name = EditorFiles.safeId(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(src)));
      var key = 'lighting/$name';
      var err = EditorFiles.saveBytes(EditorFiles.modPath('images/$key.png'), sys.io.File.getBytes(src));
      var xml = haxe.io.Path.withoutExtension(src) + '.xml';
      if (err == null && sys.FileSystem.exists(xml)) err = EditorFiles.saveText(EditorFiles.modPath('images/$key.xml'), sys.io.File.getContent(xml));
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      EditorFiles.reloadGameContent();
      edit(() -> use(key));
      trace('[GOLDEN EDITOR] Song Lighting: imported images/$key.png');
    }, () -> {});
    #end
  }

  // ---- properties

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    var i = selIndex();
    switch (selKind())
    {
      case 'light' if (i >= 0 && i < lights().length):
        inspectLight(lights()[i], i);
      case 'zone' if (i >= 0 && i < zones().length):
        inspectZone(zones()[i], i);
      case 'shadow':
        inspectShadow(sel.substr(7));
      default:
        inspector.addHeader('Song Lighting');
        inspector.addNote('Pick a light, dark area or shadow in the list (or click a light / area on the stage).');
        inspector.addNote('Drag a light or a dark area to move it; drag a dark area\'s yellow corner to resize it.');
        inspector.addNote('Darkness dims the whole stage; lights glow over it. Lights can hang from an animated sprite sheet (a light bulb that swings) or follow a character.');
    }
  }

  function inspectLight(l:Dynamic, i:Int):Void
  {
    inspector.addHeader('Light ${i + 1}');
    inspector.addChoice('Follow', () -> ['(none)', 'bf', 'dad', 'gf'], () -> (l.follow ?? '') == '' ? '(none)' : l.follow, v -> edit(() -> l.follow = v == '(none)' ? '' : v));
    if ((l.follow ?? '') == '')
    {
      inspector.addNumber('X', () -> l.x ?? 0.0, v -> edit(() -> l.x = Math.round(v)), 10);
      inspector.addNumber('Y', () -> l.y ?? 0.0, v -> edit(() -> l.y = Math.round(v)), 10);
    }
    inspector.addNumber('Offset X', () -> l.offsetX ?? 0.0, v -> edit(() -> l.offsetX = Math.round(v)), 5);
    inspector.addNumber('Offset Y', () -> l.offsetY ?? 0.0, v -> edit(() -> l.offsetY = Math.round(v)), 5);
    inspector.addNumber('Size (radius)', () -> l.radius ?? 300.0, v -> edit(() -> l.radius = Math.max(8, Math.round(v))), 20, 8, 4000);
    inspector.addColor('Colour', () -> l.color ?? '#FFE9A8', v -> edit(() -> l.color = v.trim()));
    inspector.addSlider('Brightness', () -> l.intensity ?? 0.7, v -> edit(() -> l.intensity = clamp01(v)), 0, 1, 0.05);
    inspector.addSlider('Flicker', () -> l.flicker ?? 0.0, v -> edit(() -> l.flicker = clamp01(v)), 0, 1, 0.05);
    inspector.addHeader('Sprite sheet (light bulb)');
    var b:Dynamic = l.bulb;
    if (b == null || (b.image ?? '') == '')
    {
      inspector.addNote('A light can hang from a picture or an animated Sparrow sheet; the glow sits at its lower end and follows its swing.');
      inspector.addButtons([
        {caption: 'Import sheet...', fn: () -> importSheet(k -> setBulb(l, k)), tooltip: 'PNG (+ XML next to it if animated)'},
        {caption: 'Existing...', fn: () -> openSubState(new golden.ui.GoldenDialogs.GoldenPromptSubState('Image key (images/<key>.png):', existingKey, v ->
          {
            existingKey = v.trim();
            if (existingKey != '' && Assets.exists(Paths.image(existingKey))) edit(() -> setBulb(l, existingKey));
            else if (existingKey != '') notify('images/$existingKey.png not found.', 0xFFFF5C5C);
          }))}
      ]);
    }
    else
    {
      inspector.addText('Picture (images/<key>)', () -> b.image ?? '', v -> edit(() -> b.image = v.trim()));
      inspector.addText('Animation prefix', () -> b.anim ?? '', v -> edit(() -> b.anim = v.trim()));
      inspector.addNumber('Frame rate', () -> b.fps ?? 24.0, v -> edit(() -> b.fps = Math.max(1, v)), 1, 1, 120);
      inspector.addNumber('Sheet size', () -> b.scale ?? 1.0, v -> edit(() -> b.scale = Math.max(0.05, Math.round(v * 100) / 100)), 0.1, 0.05, 20);
      inspector.addNumber('Swing (degrees)', () -> b.sway ?? 0.0, v -> edit(() -> b.sway = v), 2, 0, 90);
      inspector.addNumber('Swing speed', () -> b.swaySpeed ?? 0.4, v -> edit(() -> b.swaySpeed = Math.max(0, Math.round(v * 100) / 100)), 0.1, 0, 5);
      inspector.addButtons([{caption: 'Remove sheet', fn: () -> edit(() -> Reflect.deleteField(l, 'bulb'))}]);
    }
    inspector.addButtons([{caption: 'Duplicate', fn: duplicateSel}, {caption: 'Delete', fn: deleteSel}, {caption: 'Deselect', fn: () -> select(null)}]);
  }

  function setBulb(l:Dynamic, key:String):Void
    l.bulb = {image: key, anim: '', fps: 24.0, scale: 1.0, sway: 10.0, swaySpeed: 0.4};

  function inspectZone(z:Dynamic, i:Int):Void
  {
    inspector.addHeader('Dark area ${i + 1}');
    inspector.addNumber('X', () -> z.x ?? 0.0, v -> edit(() -> z.x = Math.round(v)), 10);
    inspector.addNumber('Y', () -> z.y ?? 0.0, v -> edit(() -> z.y = Math.round(v)), 10);
    inspector.addNumber('Width', () -> z.w ?? 600.0, v -> edit(() -> z.w = Math.max(4, Math.round(v))), 20, 4, 20000);
    inspector.addNumber('Height', () -> z.h ?? 400.0, v -> edit(() -> z.h = Math.max(4, Math.round(v))), 20, 4, 20000);
    inspector.addSlider('Darkness', () -> z.alpha ?? 0.7, v -> edit(() -> z.alpha = clamp01(v)), 0, 1, 0.05);
    inspector.addColor('Colour', () -> z.color ?? '#000000', v -> edit(() -> z.color = v.trim()));
    inspector.addSlider('Soft edges', () -> z.feather ?? 0.3, v -> edit(() -> z.feather = Math.max(0, Math.min(0.5, Math.round(v * 100) / 100))), 0, 0.5, 0.05);
    inspector.addToggle('In front of the characters', () -> z.front == true, v -> edit(() -> z.front = v));
    inspector.addNote('Off: only the background goes dark. On: the characters too.');
    inspector.addButtons([{caption: 'Duplicate', fn: duplicateSel}, {caption: 'Delete', fn: deleteSel}, {caption: 'Deselect', fn: () -> select(null)}]);
  }

  function inspectShadow(id:String):Void
  {
    inspector.addHeader('Shadow under ${CHAR_NAMES.get(id) ?? id}');
    var s = shadow(id, true);
    inspector.addToggle('Show shadow', () -> s.on == true, v -> edit(() -> s.on = v));
    inspector.addSlider('Darkness', () -> s.alpha ?? 0.5, v -> edit(() -> s.alpha = clamp01(v)), 0, 1, 0.05);
    inspector.addNumber('Width (x character)', () -> s.width ?? 1.0, v -> edit(() -> s.width = Math.max(0.05, Math.round(v * 100) / 100)), 0.05, 0.05, 5);
    inspector.addNumber('Flatness (height)', () -> s.height ?? 0.2, v -> edit(() -> s.height = Math.max(0.02, Math.round(v * 100) / 100)), 0.02, 0.02, 2);
    inspector.addNumber('Offset X', () -> s.offsetX ?? 0.0, v -> edit(() -> s.offsetX = Math.round(v)), 5);
    inspector.addNumber('Offset Y', () -> s.offsetY ?? 0.0, v -> edit(() -> s.offsetY = Math.round(v)), 5);
    inspector.addNote('The shadow sits under the character\'s feet and follows them.');
  }

  // ---- mouse: select, move, resize

  function worldAt(sx:Float, sy:Float):{x:Float, y:Float}
  {
    // screen point → world: invert the world camera (scroll + zoom around the view centre)
    return {
      x: camWorld.scroll.x + FlxG.width / 2 + (sx - FlxG.width / 2) / camWorld.zoom,
      y: camWorld.scroll.y + FlxG.height / 2 + (sy - FlxG.height / 2) / camWorld.zoom
    };
  }

  /** World centre of a light (where its glow is drawn). */
  function lightCentre(i:Int):Null<{x:Float, y:Float}>
  {
    var n = 0;
    for (s in lit)
      if (Std.isOfType(s, LightGlow))
      {
        if (n == i) return {x: s.x + s.width / 2, y: s.y + s.height / 2};
        n++;
      }
    return null;
  }

  function mouseEditing():Void
  {
    if (stage == null || subState != null) return;
    var m = worldMouse();
    var mx = m.x, my = m.y;
    m.put();
    var hs = 14 / camWorld.zoom;
    if (FlxG.mouse.justPressed && mouseInWorkspace() && !FlxG.keys.pressed.SPACE)
    {
      // resize handle of the selected dark area
      if (selKind() == 'zone')
      {
        var z = zones()[selIndex()];
        if (z != null && Math.abs(mx - (z.x + z.w)) <= hs && Math.abs(my - (z.y + z.h)) <= hs)
        {
          drag = {mode: 'size', mx: mx, my: my, a: z.w, b: z.h};
          return;
        }
      }
      var hit:Null<String> = null;
      // lights first (on top), nearest centre
      var best = 1e9;
      for (i in 0...lights().length)
      {
        var c = lightCentre(i);
        if (c == null) continue;
        var r = Math.max(40 / camWorld.zoom, (lights()[i].radius ?? 300.0) * 0.35);
        var d = Math.sqrt((mx - c.x) * (mx - c.x) + (my - c.y) * (my - c.y));
        if (d <= r && d < best)
        {
          best = d;
          hit = 'light:$i';
        }
      }
      if (hit == null)
      {
        var i = zones().length - 1;
        while (i >= 0)
        {
          var z = zones()[i];
          if (mx >= z.x && mx <= z.x + z.w && my >= z.y && my <= z.y + z.h)
          {
            hit = 'zone:$i';
            break;
          }
          i--;
        }
      }
      if (hit != sel) select(hit);
      if (hit != null)
      {
        var k = selKind(), i = selIndex();
        if (k == 'light')
        {
          var l = lights()[i];
          var follows = (l.follow ?? '') != '';
          drag = {mode: follows ? 'offset' : 'move', mx: mx, my: my, a: follows ? (l.offsetX ?? 0.0) : (l.x ?? 0.0), b: follows ? (l.offsetY ?? 0.0) : (l.y ?? 0.0)};
        }
        else
        {
          var z = zones()[i];
          drag = {mode: 'move', mx: mx, my: my, a: z.x ?? 0.0, b: z.y ?? 0.0};
        }
      }
    }
    if (drag != null && FlxG.mouse.pressed)
    {
      var dx = Math.round(mx - drag.mx), dy = Math.round(my - drag.my);
      var rec:Dynamic = selKind() == 'light' ? lights()[selIndex()] : zones()[selIndex()];
      if (rec != null)
      {
        switch (drag.mode)
        {
          case 'size':
            rec.w = Math.max(4, drag.a + dx);
            rec.h = Math.max(4, drag.b + dy);
          case 'offset':
            rec.offsetX = drag.a + dx;
            rec.offsetY = drag.b + dy;
          default:
            rec.x = drag.a + dx;
            rec.y = drag.b + dy;
        }
        rebuildPreview(); // live (recorded for undo on release)
      }
    }
    if (drag != null && !FlxG.mouse.pressed)
    {
      var d = drag;
      drag = null;
      if (Math.round(mx - d.mx) != 0 || Math.round(my - d.my) != 0)
      {
        changed();
        inspectorDirty = true;
        trace('[GOLDEN EDITOR] Song Lighting: ${d.mode == "size" ? "resized" : "moved"} $sel');
      }
    }
  }

  /** Yellow outline of the selected dark area (with its resize corner) or a cross on the selected light. */
  function drawMarks():Void
  {
    if (marks.length == 0)
      for (i in 0...6)
      {
        var b = new FlxSprite().makeGraphic(1, 1, 0xFFFFFFFF);
        b.color = 0xFFFFC83D;
        b.origin.set(0, 0);
        marks.push(b);
        add(b);
      }
    for (b in marks)
      b.visible = false;
    var t = 2 / camWorld.zoom;
    inline function rect(b:FlxSprite, x:Float, y:Float, w:Float, h:Float)
    {
      b.visible = true;
      b.setPosition(x, y);
      b.scale.set(Math.max(w, 1), Math.max(h, 1));
    }
    if (selKind() == 'zone')
    {
      var z = zones()[selIndex()];
      if (z == null) return;
      rect(marks[0], z.x, z.y, z.w, t);
      rect(marks[1], z.x, z.y + z.h - t, z.w, t);
      rect(marks[2], z.x, z.y, t, z.h);
      rect(marks[3], z.x + z.w - t, z.y, t, z.h);
      var hs = 9 / camWorld.zoom;
      rect(marks[4], z.x + z.w - hs, z.y + z.h - hs, hs * 2, hs * 2);
    }
    else if (selKind() == 'light')
    {
      var c = lightCentre(selIndex());
      if (c == null) return;
      var l = 24 / camWorld.zoom;
      rect(marks[0], c.x - l, c.y - t / 2, l * 2, t);
      rect(marks[1], c.x - t / 2, c.y - l, t, l * 2);
    }
  }

  // ---- save / test

  function confirmDiscard(fn:Void->Void):Void
  {
    if (!dirty) fn();
    else
      openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved lighting of "$songId"?', fn));
  }

  override function serialize():String
    return haxe.Json.stringify({song: songId, cfg: cfg});

  override function deserialize(s:String):Void
  {
    var d:Dynamic = haxe.Json.parse(s);
    cfg = d.cfg;
    var i = selIndex();
    if ((selKind() == 'light' && i >= lights().length) || (selKind() == 'zone' && i >= zones().length)) sel = null;
    inspectorDirty = true;
    listBox?.refresh();
    songBox?.refresh();
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  override function save():Null<String>
  {
    var mod = EditorFiles.target();
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/golden/lighting/$songId.json', mod), cfg);
    if (err != null) return err;
    EditorFiles.reloadGameContent();
    trace('[GOLDEN EDITOR] Song Lighting: saved "$songId" (${lights().length} lights, ${zones().length} dark areas, darkness ${cfg.darkness ?? 0})');
    return null;
  }

  function testSong():Void
  {
    doSave();
    if (dirty) return; // the save failed (message shown)
    var s = SongRegistry.instance.fetchEntry(songId);
    if (s == null) return;
    var diffs = s.listDifficulties();
    var diff = diffs.length > 0 ? diffs[0] : 'normal';
    var song = songId;
    golden.studio.GoldenStudio.editorReturn = () -> FlxG.switchState(() -> new SongLightingState(song));
    leaving = true;
    trace('[GOLDEN EDITOR] Song Lighting: testing "$songId" ($diff)');
    funkin.ui.transition.LoadingState.loadPlayState({targetSong: s, targetDifficulty: diff, practiceMode: true}, true);
  }

  override function editorKeys():Void
  {
    if (FlxG.keys.justPressed.DELETE) deleteSel();
    else if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.D) duplicateSel();
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (armed && !leaving) mouseEditing();
    if (inspectorDirty) rebuildInspector();
    drawMarks();
  }

  override function destroy():Void
  {
    releaseStage();
    super.destroy();
  }
}
