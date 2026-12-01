package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxColor;
import funkin.data.song.SongRegistry;
import golden.editor.EditorUI;
import golden.editor.PsychBox;

using StringTools;

/**
 * Golden Engine — Main Menu Editor: background (image + tint), logo, entry order and visibility,
 * custom entries (open a screen, play a song, open a web page), spacing/offset and menu music, with a
 * live preview using the real menu art. Saved as data/golden/mainmenu.json (see golden.GoldenMainMenu)
 * and applied by FNF's main menu.
 */
class MainMenuEditorState extends GoldenEditorState
{
  static final BUILTIN:Array<String> = ['storymode', 'freeplay', 'mods', 'editors', 'options', 'credits'];
  static final ACTIONS:Array<String> = ['song:bopeebo', 'state:freeplay', 'state:story', 'state:options', 'state:credits', 'state:mods', 'state:editors', 'url:https://'];

  var cfg:Dynamic;
  /** Golden look: the real menu's layers (built by golden.ui.GoldenMenuScene, like the game does). */
  var scene:flixel.group.FlxGroup;
  var preview:FlxSpriteGroup;
  var built:Null<golden.ui.GoldenMenuScene.GoldenMenuParts> = null;
  var previewButtons:Array<FlxSprite> = [];
  var previewGear:Null<FlxSprite> = null;

  /** The editor shows and edits the Golden menu unless the menu is set to FNF's classic layout. */
  function isGolden():Bool
    return (cfg?.theme ?? 'golden') != 'classic';
  var inspector:Inspector;
  var browser:Browser;
  var inspectorDirty:Bool = true;
  var selItem:Int = -1;
  var selCustom:Int = -1;

  public function new()
    super('Main Menu Editor');

  override function shortcutHelp():Array<String>
    return [
      'Click / drag an element   Arrows move (Shift x10)   + / - size',
      'R / E rotate (Shift 15 deg)   Page Up / Down layer'
    ];

  // Psych Engine layout: floating grey boxes over a full-window preview (user direction 2026-11-30)
  override function floatingUI():Bool
    return true;

  // the Iris-style "Menu" box replaces the tool box
  override function floatTools():Bool
    return false;

  override function floatTitle(panel:FlxSpriteGroup):String
    return Std.isOfType(panel, Inspector) ? 'Properties' : 'Menu Items';

  /** Mouse mode: '' = click to select, 'bg' = BG Move (drag moves the background), 'items' = Item Move. */
  var moveMode:String = '';
  var menuBox:Null<PsychBox> = null;
  var bgMoveBtn:Null<EButton> = null;
  var itemMoveBtn:Null<EButton> = null;
  /** Text typed in the "Background image file name" / "Background Flash image file name" fields. */
  var bgName:String = '';
  var flashName:String = '';
  var existingKey:String = '';
  /** Entry sprites of the classic preview (moved together by Item Move). */
  var entrySprites:Array<FlxSprite> = [];
  /** Start positions of the sprites a group drag moves live. */
  var groupStarts:Array<{s:FlxSprite, x:Float, y:Float}> = [];
  var flashSprite:Null<FlxSprite> = null;

  /** Psych / Iris Legacy main menu editor boxes (user reference, 2026-11-30). */
  function buildIrisBoxes():Void
  {
    bgName = currentBgKey();
    flashName = cfg.flash ?? '';
    var b = menuBox = box(new PsychBox('menu', 10, 10, 300, 204, ['Menu', 'Add', 'File']));
    b.onTab = v -> trace('[GOLDEN EDITOR] Main Menu Editor: tab "$v"');
    // Menu
    b.label('Menu', 10, 6, 'Background image file name:');
    b.field('Menu', 10, 22, 186, () -> bgName, v -> bgName = v.trim(), 'Background image');
    b.button('Menu', 204, 20, 86, 'Change BG', () -> changeBg(bgName), 'Use this picture (images/<name>.png) as the menu background');
    b.label('Menu', 10, 48, 'Background Flash image file name:');
    b.field('Menu', 10, 64, 186, () -> flashName, v -> flashName = v.trim(), 'Flash image');
    b.button('Menu', 204, 62, 86, 'Change Flash', () -> changeFlash(flashName), 'Picture that flashes when an entry is picked (empty = FNF magenta)');
    bgMoveBtn = b.button('Menu', 10, 96, 136, 'BG Move', () -> setMoveMode(moveMode == 'bg' ? '' : 'bg'), 'Drag anywhere to move the background');
    itemMoveBtn = b.button('Menu', 154, 96, 136, 'Item Move', () -> setMoveMode(moveMode == 'items' ? '' : 'items'), 'Drag anywhere to move all menu entries');
    b.label('Menu', 10, 128, 'Menu look:');
    b.dropdown('Menu', 10, 144, 280, () -> ['Golden (Golden Engine menu)', 'Classic (FNF menu)'], () -> isGolden() ? 'Golden (Golden Engine menu)' : 'Classic (FNF menu)',
      v -> setLook(v), 'Look');
    b.button('Menu', 10, 174, 136, 'Import BG...', () -> importImage('background', k ->
    {
      setBgKey(k);
      bgName = k;
    }), 'Copy a PNG into the mod and use it as the background');
    b.button('Menu', 154, 174, 136, 'Test Flash', testFlash, 'Play the flash on the preview');
    // Add
    b.label('Add', 10, 6, 'Add to the menu:');
    b.dropButton('Add', 10, 22, 136, 'Add Image', () -> ['Import PNG...', 'Existing image...'], v -> addLayerFrom('image', v), 0xFF1E8C1E,
      'A picture (behind the entries; "In front" in Properties)');
    b.dropButton('Add', 154, 22, 136, 'Add Sprite', () -> ['Import Sparrow PNG + XML...', 'Existing sheet...'], v -> addLayerFrom('sprite', v), 0xFF1E8C1E,
      'An animated Sparrow sprite');
    b.dropButton('Add', 10, 54, 136, 'Add Overlay', () -> ['Import PNG...', 'Existing image...'], v -> addLayerFrom('overlay', v), 0xFF2442D6,
      'A full-screen picture over the menu');
    b.button('Add', 154, 54, 136, 'Add Entry', addCustom, 'Add a custom menu entry (button)');
    b.label('Add', 10, 90, 'Images and sprites go behind the entries,\noverlays cover the menu. Select one in\nMenu Items (or click it) to edit it in\nProperties: picture, place, size, blend,\nin front / behind, animation.', 0xFFCFCFCF);
    // File
    b.button('File', 10, 8, 136, 'Save', doSave, 'Save (Ctrl+S) into data/golden/mainmenu.json');
    b.button('File', 154, 8, 136, 'Play Intro', playIntroPreview, 'Play the menu entrance (Golden look)');
    b.button('File', 10, 40, 136, 'Undo', undo, 'Undo (Ctrl+Z)');
    b.button('File', 154, 40, 136, 'Redo', redo, 'Redo (Ctrl+Y)');
    b.liveLabel('File', 10, 74, 280, () -> 'Saving into: ' + (EditorFiles.target() ?? '(no mod)'));
    b.button('File', 10, 92, 136, 'Change Mod', cycleTarget, 'Mod the editor saves into (click to cycle)');
    b.button('File', 154, 92, 136, 'Open Main Menu', () ->
    {
      if (dirty) doSave();
      leaving = true;
      FlxG.switchState(() -> new funkin.ui.mainmenu.MainMenuState());
    }, 'Save and open the real main menu');
    b.button('File', 10, 124, 136, 'Editors', () ->
    {
      exitTarget = 'hub';
      leave();
    }, 'Back to the Editors list');
    b.button('File', 154, 124, 136, 'Main Menu', () ->
    {
      exitTarget = 'menu';
      leave();
    }, 'Back to the main menu (Esc)');
    // the Menu Items list under the box
    noAutoFrame.push(browser);
    var by = 10 + PsychBox.TAB_H + 204 + 12 + PsychBox.TAB_H;
    browser.fitMax = Std.int(Math.min(browser.ph, FlxG.height - by - 12));
    browser.setHeight(browser.fitMax);
    browser.x = 10;
    browser.y = by;
    frames.push(ui(new FloatFrame(browser, 'Menu Items', () -> {w: browser.pw, h: browser.ph})));
  }

  function setMoveMode(m:String):Void
  {
    moveMode = m;
    if (bgMoveBtn != null) bgMoveBtn.toggled = m == 'bg';
    if (itemMoveBtn != null) itemMoveBtn.toggled = m == 'items';
    trace('[GOLDEN EDITOR] Main Menu Editor: mode ' + (m == '' ? 'select' : (m == 'bg' ? 'BG Move' : 'Item Move')));
  }

  function setLook(v:String):Void
  {
    edit(() ->
    {
      cfg.theme = v.indexOf('Classic') == 0 ? 'classic' : 'golden';
      selTarget = null; // the two looks have different elements
      inspectorDirty = true;
      trace('[GOLDEN EDITOR] Main Menu Editor: menu style ${cfg.theme}');
    });
    bgName = currentBgKey();
    menuBox?.refresh();
  }

  /** The background picture key of the current look ('' = the look's own picture). */
  function currentBgKey():String
  {
    if (isGolden()) return golden.ui.GoldenMenuScene.el(cfg, 'background')?.image ?? '';
    var k:String = cfg.background ?? 'menuBG';
    return k;
  }

  function setBgKey(k:String):Void
  {
    if (isGolden())
    {
      if (k == '') Reflect.deleteField(elRec('background'), 'image');
      else elRec('background').image = k;
    }
    else
      cfg.background = k == '' ? 'menuBG' : k;
  }

  function changeBg(name:String):Void
  {
    if (name != '' && !Assets.exists(Paths.image(name)))
    {
      notify('images/$name.png not found (in the game or the enabled mods).', 0xFFFF5C5C);
      return;
    }
    edit(() -> setBgKey(name));
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Main Menu Editor: background "${name == '' ? '(default)' : name}"');
  }

  function changeFlash(name:String):Void
  {
    if (name != '' && !Assets.exists(Paths.image(name)))
    {
      notify('images/$name.png not found (in the game or the enabled mods).', 0xFFFF5C5C);
      return;
    }
    edit(() ->
    {
      if (name == '') Reflect.deleteField(cfg, 'flash');
      else cfg.flash = name;
    });
    trace('[GOLDEN EDITOR] Main Menu Editor: flash "${name == '' ? 'menuBGMagenta' : name}"');
    testFlash();
  }

  /** The pick flash, as the menu plays it (FNF flicker: 1.1 s, every 0.15 s). */
  function testFlash():Void
  {
    if (flashSprite != null)
    {
      flixel.effects.FlxFlicker.stopFlickering(flashSprite);
      remove(flashSprite, true);
      flashSprite.destroy();
    }
    var key:String = cfg.flash ?? '';
    if (key == '' || !Assets.exists(Paths.image(key))) key = 'menuBGMagenta';
    flashSprite = new FlxSprite().loadGraphic(Paths.image(key));
    var bg = targetSprite('background');
    if (bg != null && !isGolden())
    {
      flashSprite.setGraphicSize(Std.int(bg.width), Std.int(bg.height));
      flashSprite.updateHitbox();
      flashSprite.setPosition(bg.x, bg.y);
    }
    else
    {
      flashSprite.setGraphicSize(FlxG.width, FlxG.height);
      flashSprite.updateHitbox();
      flashSprite.setPosition(0, 0);
    }
    flashSprite.cameras = [camWorld];
    // over the background and layers behind the entries, under the entries
    var at = members.indexOf(preview);
    insert(at < 0 ? members.length : at + 1, flashSprite);
    flixel.effects.FlxFlicker.flicker(flashSprite, 1.1, 0.15, false, true);
    trace('[GOLDEN EDITOR] Main Menu Editor: flash test ($key)');
  }

  // ---- images, sprites and overlays (cfg.layers, built by golden.GoldenMainMenu.makeLayer)

  function layerList():Array<Dynamic>
  {
    if (cfg.layers == null) cfg.layers = [];
    return cfg.layers;
  }

  inline function isExtra(id:Null<String>):Bool
    return id != null && id.startsWith('layer:');

  function layerIndex(id:String):Int
    return Std.parseInt(id.substr(6)) ?? -1;

  function layerRec(id:String):Null<Dynamic>
    return layerList()[layerIndex(id)];

  function layerLabel(l:Dynamic):String
  {
    var kind:String = l.kind ?? 'image';
    var name:String = l.image ?? '';
    return kind.charAt(0).toUpperCase() + kind.substr(1) + ': ' + (name == '' ? '(no picture)' : haxe.io.Path.withoutDirectory(name)) + (l.front == true ? ' (front)' : '');
  }

  function addLayerFrom(kind:String, how:String):Void
  {
    if (how.startsWith('Import'))
      importImage(kind, k -> pushLayer(kind, k), kind == 'sprite');
    else
      openSubState(new golden.ui.GoldenDialogs.GoldenPromptSubState('Image key in the game or a mod (e.g. menuDesat, mainmenu/golden/stars):', existingKey, v ->
      {
        existingKey = v.trim();
        if (existingKey == '') return;
        if (!Assets.exists(Paths.image(existingKey)))
        {
          notify('images/$existingKey.png not found.', 0xFFFF5C5C);
          return;
        }
        if (kind == 'sprite' && !Assets.exists(Paths.file('images/$existingKey.xml')))
        {
          notify('A sprite needs a Sparrow XML next to images/$existingKey.png.', 0xFFFF5C5C);
          return;
        }
        edit(() -> pushLayer(kind, existingKey));
        inspectorDirty = true;
      }));
  }

  /** Add a layer record and select it (the caller records the change). */
  function pushLayer(kind:String, key:String):Void
  {
    var l:Dynamic = {
      kind: kind,
      image: key,
      x: 640.0,
      y: 360.0,
      scale: 1.0,
      angle: 0.0,
      alpha: kind == 'overlay' ? 0.6 : 1.0,
      visible: true,
      front: kind == 'overlay',
      anim: '',
      fps: 24.0,
      blend: 'normal'
    };
    layerList().push(l);
    selTarget = 'layer:${layerList().length - 1}';
    selItem = -1;
    selCustom = -1;
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Main Menu Editor: added $kind "$key"');
  }

  function moveLayer(i:Int, d:Int):Void
  {
    var list = layerList();
    var j = i + d;
    if (j < 0 || j >= list.length) return;
    var t = list[i];
    list[i] = list[j];
    list[j] = t;
    selTarget = 'layer:$j';
    changed();
    rebuildBrowser();
    inspectorDirty = true;
  }

  /** Preview sprites of the layers behind (front = false) or in front of the entries. */
  function addLayerSprites(front:Bool):Void
  {
    var list = layerList();
    for (i in 0...list.length)
      if ((list[i].front == true) == front)
      {
        var s = golden.GoldenMainMenu.makeLayer(list[i]);
        if (s == null) continue;
        s.scrollFactor.set(1, 1); // the editor camera pans / zooms over the menu
        preview.add(s);
        targets.push({id: 'layer:$i', s: s});
      }
  }

  function inspectLayer(id:String):Void
  {
    var l:Dynamic = layerRec(id);
    if (l == null) return;
    var i = layerIndex(id);
    inspector.addHeader('Selected: ' + layerLabel(l));
    if (targetSprite(id) == null) inspector.addNote('Picture not found: images/${l.image}.png' + (l.kind == 'sprite' ? ' (+ .xml)' : ''));
    inspector.addChoice('Type', () -> ['image', 'sprite', 'overlay'], () -> l.kind ?? 'image', v -> edit(() ->
    {
      l.kind = v;
      inspectorDirty = true;
    }));
    inspector.addText('Picture (images/<key>)', () -> l.image ?? '', v -> edit(() -> l.image = v.trim()));
    if (l.kind == 'sprite')
    {
      inspector.addText('Animation prefix', () -> l.anim ?? '', v -> edit(() -> l.anim = v.trim()));
      inspector.addNumber('Frame rate', () -> l.fps ?? 24.0, v -> edit(() -> l.fps = v), 1, 1, 120);
    }
    inspector.addNumber('X (centre)', () -> l.x ?? 640.0, v -> edit(() -> l.x = v), 5);
    inspector.addNumber('Y (centre)', () -> l.y ?? 360.0, v -> edit(() -> l.y = v), 5);
    inspector.addNumber('Size', () -> l.scale ?? 1.0, v -> edit(() -> l.scale = Math.max(0.05, v)), 0.05, 0.05, 10);
    inspector.addNumber('Rotation', () -> l.angle ?? 0.0, v -> edit(() -> l.angle = v), 5, -360, 360);
    inspector.addNumber('Transparency', () -> l.alpha ?? 1.0, v -> edit(() -> l.alpha = Math.max(0, Math.min(1, v))), 0.05, 0, 1);
    inspector.addChoice('Blend', () -> ['normal', 'add', 'multiply', 'screen'], () -> l.blend ?? 'normal', v -> edit(() -> l.blend = v));
    inspector.addToggle('In front of the entries', () -> l.front == true, v -> edit(() -> l.front = v));
    inspector.addToggle('Visible', () -> l.visible != false, v -> edit(() -> l.visible = v));
    inspector.addButtons([{caption: 'Send back', fn: () -> moveLayer(i, -1)}, {caption: 'Bring forward', fn: () -> moveLayer(i, 1)}]);
    inspector.addButtons([
      {caption: 'Duplicate', fn: () -> edit(() ->
        {
          var c:Dynamic = haxe.Json.parse(haxe.Json.stringify(l));
          c.x = (c.x ?? 640.0) + 30;
          c.y = (c.y ?? 360.0) + 30;
          layerList().push(c);
          selTarget = 'layer:${layerList().length - 1}';
          inspectorDirty = true;
        })},
      {caption: 'Delete', fn: () -> edit(() ->
        {
          layerList().splice(i, 1);
          selTarget = null;
          inspectorDirty = true;
          trace('[GOLDEN EDITOR] Main Menu Editor: deleted layer $i');
        })},
      {caption: 'Deselect', fn: () -> select(null)}
    ]);
  }

  override function buildEditor():Void
  {
    scene = new flixel.group.FlxGroup();
    add(scene);
    preview = new FlxSpriteGroup();
    add(preview);
    var path = EditorFiles.modPath('data/golden/mainmenu.json');
    cfg = path != null && EditorFiles.exists(path) ? EditorFiles.loadJson(path) : null;
    if (cfg == null) cfg = {
      version: 1,
      background: 'menuBG',
      backgroundColor: '#FFFFFF',
      logo: '',
      logoX: 640.0,
      logoY: 110.0,
      logoScale: 1.0,
      music: '',
      spacing: 0.0,
      offsetX: 0.0,
      // the Golden menu's defaults: Story Mode, Freeplay, Editor, Mods, options gear; Credits hidden
      items: [for (b in ['storymode', 'freeplay', 'editors', 'mods', 'options', 'credits']) {id: b, visible: b != 'credits'}],
      custom: []
    };
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    browser.onSelect = it ->
    {
      var d:Dynamic = it.data;
      if (d.kind == 'layer')
      {
        selItem = -1;
        selCustom = -1;
        select('layer:' + d.index);
        inspectorDirty = true;
        return;
      }
      if (d.kind == 'element')
      {
        selItem = -1;
        selCustom = -1;
        selTarget = null;
        select(d.id);
        inspectorDirty = true;
        return;
      }
      selItem = d.kind == 'item' ? d.index : -1;
      selCustom = d.kind == 'custom' ? d.index : -1;
      // selecting an entry in the list also selects it in the preview (to drag / resize it)
      var tid:Null<String> = d.kind == 'item' ? (cfg.items : Array<Dynamic>)[d.index].id : (d.kind == 'custom' ? 'golden-custom${d.index}' : null);
      if (tid != null && targetSprite(tid) != null) select(tid);
      inspectorDirty = true;
    };
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('Add Entry', addCustom, 'Add a custom menu entry');
    addTool('Play intro', playIntroPreview, 'Play the menu entrance (as after the title screen)');
    addTool('Undo', undo, 'Undo (Ctrl+Z)');
    addTool('Redo', redo, 'Redo (Ctrl+Y)');
    addTool('Open Main Menu', () ->
    {
      if (dirty) doSave();
      leaving = true;
      FlxG.switchState(() -> new funkin.ui.mainmenu.MainMenuState());
    }, 'Save and open the real main menu');
    camWorld.zoom = floatingUI() ? 1.0 : (FlxG.width - leftW - rightW) / FlxG.width;
    centerWorkspaceOn(FlxG.width / 2, FlxG.height / 2);
    rebuildBrowser();
    if (floatingUI()) buildIrisBoxes();
    resetHistory();
    trace('[GOLDEN EDITOR] Main Menu Editor: ${(cfg.items : Array<Dynamic>).length} entries, ${(cfg.custom : Array<Dynamic>).length} custom');
  }

  function rebuildBrowser():Void
  {
    var items:Array<BrowserItem> = [];
    if (isGolden())
      for (id in golden.ui.GoldenMenuScene.order(cfg).concat(['buttons', 'gear']))
        items.push({folder: 'Menu elements (back to front)', label: golden.ui.GoldenMenuScene.NAMES.get(id) ?? id, data: {kind: 'element', id: id}});
    var list:Array<Dynamic> = cfg.items;
    for (i in 0...list.length)
      items.push({folder: 'Entries (order)', label: '${i + 1}. ${ENTRY_NAMES.get(list[i].id) ?? list[i].id}' + (list[i].visible == false ? ' (hidden)' : ''), data: {kind: 'item', index: i}});
    var cus:Array<Dynamic> = cfg.custom;
    for (i in 0...cus.length)
      items.push({folder: 'Custom entries', label: '${cus[i].label} -> ${cus[i].action}', data: {kind: 'custom', index: i}});
    var lays = layerList();
    for (i in 0...lays.length)
      items.push({folder: 'Images, sprites, overlays', label: layerLabel(lays[i]), data: {kind: 'layer', index: i}});
    browser.setItems(items);
  }

  function addCustom():Void
  {
    (cfg.custom : Array<Dynamic>).push({label: 'NEW ENTRY', action: 'song:bopeebo', atlas: ''});
    selCustom = (cfg.custom : Array<Dynamic>).length - 1;
    selItem = -1;
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Main Menu Editor: custom entry added');
  }

  override function serialize():String
    return haxe.Json.stringify(cfg);

  override function deserialize(s:String):Void
  {
    cfg = haxe.Json.parse(s);
    rebuildBrowser();
    inspectorDirty = true;
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  override function save():Null<String>
  {
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/golden/mainmenu.json'), cfg);
    if (err == null)
    {
      golden.GoldenMainMenu.clearCache();
      EditorFiles.reloadGameContent();
    }
    return err;
  }

  /** Preview sprites by target id ("background", "logo" or an entry name) for mouse editing. */
  var targets:Array<{id:String, s:FlxSprite}> = [];
  /** Selected target (moved/resized with the mouse). */
  var selTarget:Null<String> = null;
  var selBox:Array<FlxSprite> = [];
  var drag:Null<{mode:String, id:String, mx:Float, my:Float, a:Float, b:Float, c:Float, cx:Float, cy:Float, d0:Float, sx:Float, sy:Float, ss:Float}> = null;

  static final COLORS:Array<String> = ['#FFFFFF', '#FFC83D', '#FF5C5C', '#FF9F43', '#5CFF8A', '#5CC8FF', '#B07CFF', '#FF7CE0', '#1A1424'];
  static final COLOR_NAMES:Array<String> = ['None', 'Gold', 'Red', 'Orange', 'Green', 'Blue', 'Purple', 'Pink', 'Dark'];
  static final ENTRY_NAMES:Map<String, String> = [
    'storymode' => 'Story Mode', 'freeplay' => 'Freeplay', 'mods' => 'Mods', 'editors' => 'Editors', 'options' => 'Options', 'credits' => 'Credits',
    'merch' => 'Merch'
  ];

  override function rebuildPreview():Void
  {
    if (preview == null) return;
    preview.forEach(s -> s.destroy());
    preview.clear();
    if (scene != null)
    {
      scene.forEach(o -> o.destroy());
      scene.clear();
    }
    targets = [];
    entrySprites = [];
    if (isGolden())
    {
      rebuildGoldenPreview();
      return;
    }
    var bgKey:String = cfg.background ?? 'menuBG';
    var bg = new FlxSprite().loadGraphic(Paths.image(Assets.exists(Paths.image(bgKey)) ? bgKey : 'menuBG'));
    bg.setGraphicSize(Std.int(FlxG.width * 1.2));
    bg.updateHitbox();
    bg.screenCenter();
    bg.color = FlxColor.fromString(cfg.backgroundColor ?? '#FFFFFF') ?? FlxColor.WHITE;
    var bs:Float = cfg.bgScale ?? 1.0;
    if (bs != 1)
    {
      var cx = bg.x + bg.width / 2, cy = bg.y + bg.height / 2;
      bg.scale.set(bg.scale.x * bs, bg.scale.y * bs);
      bg.updateHitbox();
      bg.x = cx - bg.width / 2;
      bg.y = cy - bg.height / 2;
    }
    bg.x += cfg.bgX ?? 0.0;
    bg.y += cfg.bgY ?? 0.0;
    preview.add(bg);
    targets.push({id: 'background', s: bg});
    addLayerSprites(false);
    var entries:Array<{name:String, frames:flixel.graphics.frames.FlxAtlasFrames}> = [];
    for (it in (cfg.items : Array<Dynamic>))
    {
      if (it.visible == false) continue;
      var stl = style(it.id, false);
      var lbl:String = stl?.label ?? '';
      if (lbl != '') entries.push({name: it.id, frames: golden.GoldenMainMenu.labelFrames(it.id, lbl, stl.textColor, stl.selectedColor, stl.outlineColor)});
      else if (Assets.exists(Paths.file('images/mainmenu/${it.id}.xml'))) entries.push({name: it.id, frames: Paths.getSparrowAtlas('mainmenu/${it.id}')});
    }
    var cus:Array<Dynamic> = cfg.custom;
    for (i in 0...cus.length)
    {
      var e:Dynamic = cus[i];
      var atlas:String = e.atlas ?? '';
      var fr = atlas != '' && Assets.exists(Paths.file('images/$atlas.xml')) ? Paths.getSparrowAtlas(atlas) : golden.GoldenMainMenu.labelFrames('golden-custom$i',
        Std.string(e.label), e.textColor, e.selectedColor, e.outlineColor);
      entries.push({name: 'golden-custom$i', frames: fr});
    }
    var spacing:Float = (cfg.spacing ?? 0.0) > 0 ? cfg.spacing : (entries.length > 5 ? 140 : 160);
    var top = (FlxG.height - spacing * (entries.length - 1)) / 2;
    for (i in 0...entries.length)
    {
      var s = new FlxSprite();
      s.frames = entries[i].frames;
      s.animation.addByPrefix('idle', '${entries[i].name} idle', 24);
      s.animation.addByPrefix('selected', '${entries[i].name} selected', 24);
      s.animation.play(i == 0 ? 'selected' : 'idle');
      var st = style(entries[i].name, false);
      var sc:Float = st?.scale ?? 1.0;
      s.scale.set(sc, sc);
      s.updateHitbox();
      s.x = FlxG.width / 2 + (cfg.offsetX ?? 0.0) - s.width / 2 + (st?.dx ?? 0.0);
      s.y = top + spacing * i + (cfg.offsetY ?? 0.0) - s.height / 2 + (st?.dy ?? 0.0);
      var col:String = st?.color ?? '';
      if (col != '') s.color = FlxColor.fromString(col) ?? FlxColor.WHITE;
      preview.add(s);
      entrySprites.push(s);
      targets.push({id: entries[i].name, s: s});
    }
    var logoKey:String = cfg.logo ?? '';
    if (logoKey != '' && Assets.exists(Paths.image(logoKey)))
    {
      var l = new FlxSprite().loadGraphic(Paths.image(logoKey));
      var sc:Float = cfg.logoScale ?? 1.0;
      l.scale.set(sc, sc);
      l.updateHitbox();
      l.x = (cfg.logoX ?? 640.0) - l.width / 2;
      l.y = (cfg.logoY ?? 110.0) - l.height / 2;
      preview.add(l);
      targets.push({id: 'logo', s: l});
    }
    addLayerSprites(true);
    if (selTarget != null && !targets.exists(t -> t.id == selTarget)) selTarget = null;
    lastHandleLog = '';
    for (t in targets)
    {
      var c = worldToScreen(t.s.x + t.s.width / 2, t.s.y + t.s.height / 2);
      EditorUI.mapLog('menuitem:${t.id}', c.x - 1, c.y - 1, 2, 2);
    }
  }

  /** The real Golden menu, built by the same code as the game (golden.ui.GoldenMenuScene). */
  function rebuildGoldenPreview():Void
  {
    var S = golden.ui.GoldenMenuScene, T = golden.ui.GoldenMenuTheme;
    golden.GoldenMainMenu.clearCache();
    built = S.build(cfg, false);
    for (o in built.ordered)
    {
      scene.add(o.obj);
      if (o.id != 'weather') targets.push({id: o.id, s: built.sprites.get(o.id)});
    }
    // buttons: same entries, order, labels and places as the real menu
    var available = BUILTIN.concat(['merch']).concat([for (i in 0...(cfg.custom : Array<Dynamic>).length) 'golden-custom$i']);
    addLayerSprites(false); // editor layers: above the scene, behind the buttons (as in the game)
    previewButtons = [];
    var bo = S.buttonOrigin(cfg);
    var row = 0;
    for (id in S.buttonIds(cfg, available))
    {
      var b = new FlxSprite();
      b.frames = T.buttonFrames(id, S.buttonLabel(cfg, id));
      b.animation.addByPrefix('idle', '$id idle', 24);
      b.animation.addByPrefix('selected', '$id selected', 24);
      b.animation.play(row == 0 ? 'selected' : 'idle');
      b.updateHitbox();
      var st = style(id, false);
      b.setPosition(bo.x + (st?.dx ?? 0.0), bo.y + T.BUTTON_STEP * row + (st?.dy ?? 0.0));
      preview.add(b);
      previewButtons.push(b);
      targets.push({id: id, s: b});
      row++;
    }
    var gp = S.gearPlace(cfg);
    previewGear = new FlxSprite();
    previewGear.frames = S.gearFrames(gp.size);
    previewGear.animation.addByPrefix('idle', 'options idle', 24);
    previewGear.animation.play('idle');
    previewGear.updateHitbox();
    previewGear.setPosition(gp.x, gp.y);
    preview.add(previewGear);
    targets.push({id: 'gear', s: previewGear});
    addLayerSprites(true);
    if (selTarget != null && selTarget != 'weather' && selTarget != 'buttons' && !targets.exists(t -> t.id == selTarget)) selTarget = null;
    lastHandleLog = '';
    if (EditorUI.uiMapOn())
      for (t in targets)
      {
        // a point ON the visible picture (searching outwards from the centre), for tests that click it
        var gx = t.s.x + t.s.width / 2, gy = t.s.y + t.s.height / 2;
        var found = false;
        var r = 0.0;
        while (!found && r < Math.max(t.s.width, t.s.height) / 2)
        {
          for (k in 0...16)
          {
            var a = k / 16 * Math.PI * 2;
            var px = t.s.x + t.s.width / 2 + Math.cos(a) * r, py = t.s.y + t.s.height / 2 + Math.sin(a) * r;
            if (opaqueAt(t.s, px, py))
            {
              gx = px;
              gy = py;
              found = true;
              break;
            }
          }
          r += 6;
        }
        var c = worldToScreen(gx, gy);
        EditorUI.mapLog('menuitem:${t.id}', c.x - 1, c.y - 1, 2, 2);
      }
    trace('[GOLDEN EDITOR] Main Menu Editor: Golden menu preview: ' + [for (o in built.ordered) o.id].join(', ') + ', buttons '
      + [for (t in targets) if (previewButtons.contains(t.s)) t.id].join('/') + ', options gear; pictures: background ${built.bgPicture}, bench ${built.benchPicture}, logo ${built.logoPicture}, logo gear ${built.logoGearPicture}, light layers ${built.lightLayers}');
  }

  /**
   * Is the sprite's picture visible (not transparent) at this world point? Pictures like the dark panel
   * cover the whole screen but are see-through on one side: clicking there must reach what is behind.
   * Takes the sprite's scale and rotation into account.
   */
  function opaqueAt(s:FlxSprite, wx:Float, wy:Float):Bool
  {
    var cx = s.x - s.offset.x + s.origin.x, cy = s.y - s.offset.y + s.origin.y; // rotation centre in the world
    var a = -s.angle * Math.PI / 180;
    var dx = wx - cx, dy = wy - cy;
    var lx = (dx * Math.cos(a) - dy * Math.sin(a)) / (s.scale.x == 0 ? 1 : s.scale.x) + s.origin.x;
    var ly = (dx * Math.sin(a) + dy * Math.cos(a)) / (s.scale.y == 0 ? 1 : s.scale.y) + s.origin.y;
    if (lx < 0 || ly < 0 || lx >= s.frameWidth || ly >= s.frameHeight) return false;
    s.drawFrame(true);
    var fp = s.framePixels;
    return fp == null || (fp.getPixel32(Std.int(lx), Std.int(ly)) >>> 24) > 40;
  }

  static final LAYER_IDS:Array<String> = ['background', 'bench', 'weather', 'panel', 'logoGear', 'logo'];

  function isLayer(id:Null<String>):Bool
    return id != null && LAYER_IDS.contains(id);

  /** Golden settings block (created on demand). */
  function gold():Dynamic
  {
    if (cfg.golden == null) cfg.golden = {};
    return cfg.golden;
  }

  /** Saved settings of a Golden element (created on demand, from its current place in the preview). */
  function elRec(id:String):Dynamic
  {
    var g = gold();
    if (g.elements == null) g.elements = {};
    var e:Dynamic = Reflect.field(g.elements, id);
    if (e == null)
    {
      var s = targetSprite(id);
      e = {x: s != null ? s.x + s.width / 2 : 640.0, y: s != null ? s.y + s.height / 2 : 360.0, scale: 1.0, angle: 0.0, alpha: 1.0, visible: true};
      Reflect.setField(g.elements, id, e);
    }
    return e;
  }

  /** Move a layer one step forward (+1) or back (-1) in the drawing order. */
  function relayer(id:String, d:Int):Void
  {
    if (!isLayer(id)) return;
    var ord = golden.ui.GoldenMenuScene.order(cfg);
    var i = ord.indexOf(id), j = i + d;
    if (j < 0 || j >= ord.length) return;
    ord[i] = ord[j];
    ord[j] = id;
    gold().order = ord;
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Main Menu Editor: layer order ' + ord.join(' < '));
  }

  function rotate(id:String, deg:Float):Void
  {
    if (!isLayer(id) || id == 'weather') return;
    var e = elRec(id);
    e.angle = Math.round(((e.angle ?? 0.0) + deg) * 10) / 10;
    changed();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Main Menu Editor: rotated $id to ${e.angle} degrees');
  }

  /** The menu entrance, played on the preview with the game's own intro code. */
  function playIntroPreview():Void
  {
    if (!isGolden() || built == null) return;
    var sp = built.sprites;
    var parts:golden.ui.GoldenMenuTheme.IntroParts = {
      bg: sp.get('background'),
      layers: [],
      bench: sp.get('bench'),
      panel: sp.get('panel'),
      logoGear: sp.get('logoGear'),
      logo: sp.get('logo'),
      buttons: previewButtons,
      gear: previewGear
    };
    golden.ui.GoldenMenuTheme.prepareIntro(parts);
    golden.ui.GoldenMenuTheme.playIntro(parts, true);
    trace('[GOLDEN EDITOR] Main Menu Editor: playing the menu intro');
  }

  /** Style record of an entry (created on demand). */
  function style(name:String, create:Bool = true):Null<Dynamic>
  {
    if (cfg.styles == null)
    {
      if (!create) return null;
      cfg.styles = {};
    }
    var st:Dynamic = Reflect.field(cfg.styles, name);
    if (st == null && create)
    {
      st = {dx: 0.0, dy: 0.0, scale: 1.0, color: ''}; // float literals: hxcpp keeps a literal's field types
      Reflect.setField(cfg.styles, name, st);
    }
    return st;
  }

  function targetSprite(id:String):Null<FlxSprite>
  {
    for (t in targets)
      if (t.id == id) return t.s;
    return null;
  }

  function targetLabel(id:String):String
  {
    if (isExtra(id))
    {
      var l:Dynamic = layerRec(id);
      return l != null ? layerLabel(l) : id;
    }
    if (isGolden() && golden.ui.GoldenMenuScene.NAMES.exists(id)) return golden.ui.GoldenMenuScene.NAMES.get(id);
    if (id.startsWith('golden-custom'))
    {
      var e:Dynamic = (cfg.custom : Array<Dynamic>)[Std.parseInt(id.substr(13))];
      return e != null ? 'custom "${e.label}"' : id;
    }
    return id;
  }

  /** Position (a, b) and scale (c) of a target, in the units saved in the config. */
  function getPlace(id:String):{a:Float, b:Float, c:Float}
  {
    if (isExtra(id))
    {
      var l:Dynamic = layerRec(id);
      return {a: l?.x ?? 640.0, b: l?.y ?? 360.0, c: l?.scale ?? 1.0};
    }
    if (id == 'entries') return {a: cfg.offsetX ?? 0.0, b: cfg.offsetY ?? 0.0, c: 1.0};
    if (isGolden())
    {
      if (isLayer(id))
      {
        var e:Dynamic = golden.ui.GoldenMenuScene.el(cfg, id);
        var s = targetSprite(id);
        return {a: e?.x ?? (s != null ? s.x + s.width / 2 : 640.0), b: e?.y ?? (s != null ? s.y + s.height / 2 : 360.0), c: e?.scale ?? 1.0};
      }
      if (id == 'gear')
      {
        var g:Dynamic = gold().gear;
        var gp = golden.ui.GoldenMenuScene.gearPlace(cfg);
        return {a: gp.x + gp.size / 2, b: gp.y + gp.size / 2, c: g?.scale ?? 1.0};
      }
      if (id == 'buttons')
      {
        var b:Dynamic = gold().buttons;
        return {a: b?.dx ?? 0.0, b: b?.dy ?? 0.0, c: 1.0};
      }
    }
    return switch (id)
    {
      case 'background': {a: cfg.bgX ?? 0.0, b: cfg.bgY ?? 0.0, c: cfg.bgScale ?? 1.0};
      case 'logo': {a: cfg.logoX ?? 640.0, b: cfg.logoY ?? 110.0, c: cfg.logoScale ?? 1.0};
      default:
        var st = style(id, false);
        {a: st?.dx ?? 0.0, b: st?.dy ?? 0.0, c: st?.scale ?? 1.0};
    }
  }

  function setPlace(id:String, a:Float, b:Float, c:Float):Void
  {
    a = Math.round(a);
    b = Math.round(b);
    c = Math.round(Math.max(0.05, Math.min(10, c)) * 100) / 100;
    if (isExtra(id))
    {
      var l:Dynamic = layerRec(id);
      if (l == null) return;
      l.x = a;
      l.y = b;
      l.scale = c;
      return;
    }
    if (id == 'entries')
    {
      cfg.offsetX = a;
      cfg.offsetY = b;
      return;
    }
    if (isGolden())
    {
      if (isLayer(id))
      {
        var e = elRec(id);
        e.x = a;
        e.y = b;
        e.scale = c;
        return;
      }
      if (id == 'gear')
      {
        gold().gear = {x: a, y: b, scale: c};
        return;
      }
      if (id == 'buttons')
      {
        gold().buttons = {dx: a, dy: b};
        return;
      }
      // a single button: moved only (the Golden buttons keep their drawn size)
      var st = style(id);
      st.dx = a;
      st.dy = b;
      return;
    }
    switch (id)
    {
      case 'background':
        cfg.bgX = a;
        cfg.bgY = b;
        cfg.bgScale = c;
      case 'logo':
        cfg.logoX = a;
        cfg.logoY = b;
        cfg.logoScale = c;
      default:
        var st = style(id);
        st.dx = a;
        st.dy = b;
        st.scale = c;
    }
  }

  function select(id:Null<String>):Void
  {
    if (selTarget == id) return;
    selTarget = id;
    inspectorDirty = true;
    // keep the entries list in step with the preview
    if (id != null && browser != null)
    {
      var list:Array<Dynamic> = cfg.items;
      for (i in 0...list.length)
        if (list[i].id == id)
        {
          selItem = i;
          selCustom = -1;
        }
      if (id.startsWith('golden-custom'))
      {
        selCustom = Std.parseInt(id.substr(13));
        selItem = -1;
      }
    }
    if (id != null) trace('[GOLDEN EDITOR] Main Menu Editor: selected $id');
  }

  /** Handle (bottom-right corner) in world space for the selected target. */
  function handlePos(s:FlxSprite):{x:Float, y:Float}
    return {x: s.x + s.width, y: s.y + s.height};

  function mouseEditing():Void
  {
    if (preview == null || subState != null) return;
    var m = worldMouse();
    var mx = m.x, my = m.y;
    m.put();
    var hs = 12 / camWorld.zoom; // handle grab radius in world units
    if (FlxG.mouse.justPressed && mouseInWorkspace() && !FlxG.keys.pressed.SPACE)
    {
      var sel = selTarget != null ? targetSprite(selTarget) : null;
      if (moveMode != '')
      {
        // BG Move / Item Move: a drag anywhere moves the background / all the entries
        var gid = moveMode == 'bg' ? 'background' : (isGolden() ? 'buttons' : 'entries');
        var pl = getPlace(gid);
        var bgS = targetSprite('background');
        var group:Array<FlxSprite> = moveMode == 'bg' ? (bgS != null ? [bgS] : []) : (isGolden() ? previewButtons : entrySprites);
        groupStarts = [for (s in group) {s: s, x: s.x, y: s.y}];
        drag = {mode: 'group', id: gid, mx: mx, my: my, a: pl.a, b: pl.b, c: pl.c, cx: 0, cy: 0, d0: 1, sx: 0, sy: 0, ss: 1};
      }
      else if (sel != null && Math.abs(mx - handlePos(sel).x) <= hs && Math.abs(my - handlePos(sel).y) <= hs)
      {
        var pl = getPlace(selTarget);
        var cx = sel.x + sel.width / 2, cy = sel.y + sel.height / 2;
        drag = {mode: 'scale', id: selTarget, mx: mx, my: my, a: pl.a, b: pl.b, c: pl.c, cx: cx, cy: cy, d0: Math.max(4, Math.sqrt((mx - cx) * (mx - cx) + (my - cy) * (my - cy))), sx: sel.x, sy: sel.y, ss: sel.scale.x};
      }
      else
      {
        var hit:Null<String> = null;
        var i = targets.length - 1;
        while (i >= 0)
        {
          var t = targets[i--];
          if (!t.s.visible || t.s.alpha <= 0.02) continue;
          if (mx >= t.s.x && mx <= t.s.x + t.s.width && my >= t.s.y && my <= t.s.y + t.s.height && (!isGolden() || opaqueAt(t.s, mx, my)))
          {
            hit = t.id;
            break;
          }
        }
        select(hit);
        if (hit != null)
        {
          var pl = getPlace(hit);
          var hs2 = targetSprite(hit);
          drag = {mode: 'move', id: hit, mx: mx, my: my, a: pl.a, b: pl.b, c: pl.c, cx: 0, cy: 0, d0: 1, sx: hs2.x, sy: hs2.y, ss: hs2.scale.x};
        }
      }
    }
    if (drag != null && FlxG.mouse.pressed)
    {
      var s = targetSprite(drag.id);
      if (drag.mode == 'group')
      {
        setPlace(drag.id, drag.a + (mx - drag.mx), drag.b + (my - drag.my), drag.c);
        for (g in groupStarts)
        {
          g.s.x = g.x + (mx - drag.mx);
          g.s.y = g.y + (my - drag.my);
        }
      }
      else if (drag.mode == 'move')
      {
        setPlace(drag.id, drag.a + (mx - drag.mx), drag.b + (my - drag.my), drag.c);
        if (s != null)
        {
          // live: move the sprite; the preview is rebuilt on release
          s.x = drag.sx + (mx - drag.mx);
          s.y = drag.sy + (my - drag.my);
        }
      }
      else
      {
        var d = Math.sqrt((mx - drag.cx) * (mx - drag.cx) + (my - drag.cy) * (my - drag.cy));
        var k = Math.max(0.05, d / drag.d0);
        setPlace(drag.id, drag.a, drag.b, drag.c * k);
        if (s != null)
        {
          var k2 = getPlace(drag.id).c / drag.c;
          s.scale.set(drag.ss * k2, drag.ss * k2);
          s.updateHitbox();
          s.x = drag.cx - s.width / 2;
          s.y = drag.cy - s.height / 2;
        }
      }
    }
    if (drag != null && !FlxG.mouse.pressed)
    {
      var d = drag;
      drag = null;
      var pl = getPlace(d.id);
      if (pl.a != d.a || pl.b != d.b || pl.c != d.c)
      {
        trace('[GOLDEN EDITOR] Main Menu Editor: ${d.mode == "scale" ? "resized" : "moved"} ${d.id} to ${pl.a}, ${pl.b} scale ${pl.c}');
        changed();
        inspectorDirty = true;
      }
    }
    drawSelection();
  }

  var lastHandleLog:String = '';

  function drawSelection():Void
  {
    if (selBox.length == 0)
    {
      for (i in 0...5)
      {
        var b = new FlxSprite().makeGraphic(1, 1, 0xFFFFFFFF);
        b.color = i == 4 ? 0xFFFFC83D : 0xFFFFC83D;
        b.origin.set(0, 0);
        selBox.push(b);
        add(b);
      }
    }
    var s = selTarget != null ? targetSprite(selTarget) : null;
    for (b in selBox)
      b.visible = s != null;
    if (s == null) return;
    var t = 2 / camWorld.zoom, hs = 9 / camWorld.zoom;
    inline function rect(b:FlxSprite, x:Float, y:Float, w:Float, h:Float)
    {
      b.setPosition(x, y);
      b.scale.set(Math.max(w, 1), Math.max(h, 1));
    }
    rect(selBox[0], s.x, s.y, s.width, t);
    rect(selBox[1], s.x, s.y + s.height - t, s.width, t);
    rect(selBox[2], s.x, s.y, t, s.height);
    rect(selBox[3], s.x + s.width - t, s.y, t, s.height);
    var h = handlePos(s);
    rect(selBox[4], h.x - hs, h.y - hs, hs * 2, hs * 2);
    var sp = worldToScreen(h.x, h.y);
    var key = '${selTarget}:${Math.round(sp.x)}:${Math.round(sp.y)}';
    if (key != lastHandleLog)
    {
      lastHandleLog = key;
      EditorUI.mapLog('menu:handle', sp.x - 9, sp.y - 9, 18, 18);
    }
  }

  override function editorKeys():Void
  {
    if (selTarget == null) return;
    if (isExtra(selTarget))
    {
      var l:Dynamic = layerRec(selTarget);
      var big = FlxG.keys.pressed.SHIFT ? 15.0 : 5.0;
      if (l != null && (FlxG.keys.justPressed.R || FlxG.keys.justPressed.E))
      {
        l.angle = Math.round(((l.angle ?? 0.0) + (FlxG.keys.justPressed.R ? big : -big)) * 10) / 10;
        changed();
        inspectorDirty = true;
      }
      if (FlxG.keys.justPressed.PAGEUP) moveLayer(layerIndex(selTarget), 1);
      if (FlxG.keys.justPressed.PAGEDOWN) moveLayer(layerIndex(selTarget), -1);
    }
    if (isGolden() && isLayer(selTarget))
    {
      var big = FlxG.keys.pressed.SHIFT ? 15.0 : 5.0;
      if (FlxG.keys.justPressed.R) rotate(selTarget, big);
      if (FlxG.keys.justPressed.E) rotate(selTarget, -big);
      if (FlxG.keys.justPressed.PAGEUP) relayer(selTarget, 1);
      if (FlxG.keys.justPressed.PAGEDOWN) relayer(selTarget, -1);
      if (selTarget == 'weather') return;
    }
    var step = FlxG.keys.pressed.SHIFT ? 10 : 1;
    var dx = 0, dy = 0;
    if (FlxG.keys.justPressed.LEFT) dx = -step;
    if (FlxG.keys.justPressed.RIGHT) dx = step;
    if (FlxG.keys.justPressed.UP) dy = -step;
    if (FlxG.keys.justPressed.DOWN) dy = step;
    var ds = 1.0;
    if (FlxG.keys.justPressed.PLUS || FlxG.keys.justPressed.NUMPADPLUS) ds = 1.05;
    if (FlxG.keys.justPressed.MINUS || FlxG.keys.justPressed.NUMPADMINUS) ds = 1 / 1.05;
    if (FlxG.keys.pressed.CONTROL) ds = 1; // Ctrl +/- zooms the workspace
    if (dx == 0 && dy == 0 && ds == 1) return;
    var pl = getPlace(selTarget);
    setPlace(selTarget, pl.a + dx, pl.b + dy, pl.c * ds);
    changed();
    inspectorDirty = true;
  }

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    inspector.addHeader('Menu style');
    inspector.addChoice('Look', () -> ['Golden (Golden Engine menu)', 'Classic (FNF menu)'], () -> isGolden() ? 'Golden (Golden Engine menu)' : 'Classic (FNF menu)',
      v -> edit(() ->
      {
        cfg.theme = v.indexOf('Classic') == 0 ? 'classic' : 'golden';
        selTarget = null; // the two looks have different elements
        rebuildBrowser();
        inspectorDirty = true; // the properties differ between the looks: rebuild them now
        trace('[GOLDEN EDITOR] Main Menu Editor: menu style ${cfg.theme}');
      }));
    if (isExtra(selTarget)) inspectLayer(selTarget);
    if (isGolden())
    {
      rebuildGoldenInspector();
      return;
    }
    if (selTarget != null && !isExtra(selTarget))
    {
      var id = selTarget;
      inspector.addHeader('Selected: ${targetLabel(id)}');
      inspector.addNote('Drag it in the preview to move it; drag the yellow corner square to resize. Arrow keys nudge (Shift = 10), + / - resize.');
      var isPos = id == 'logo';
      inspector.addNumber(isPos ? 'X' : 'Move X', () -> getPlace(id).a, v -> edit(() -> setPlace(id, v, getPlace(id).b, getPlace(id).c)), 5);
      inspector.addNumber(isPos ? 'Y' : 'Move Y', () -> getPlace(id).b, v -> edit(() -> setPlace(id, getPlace(id).a, v, getPlace(id).c)), 5);
      inspector.addNumber('Size', () -> getPlace(id).c, v -> edit(() -> setPlace(id, getPlace(id).a, getPlace(id).b, v)), 0.05, 0.05, 10);
      if (id != 'background' && id != 'logo')
      {
        inspector.addText('Tint colour', () -> style(id, false)?.color ?? '', v -> edit(() -> style(id).color = v.trim()));
        inspector.addButtons([for (i in 0...5) {caption: COLOR_NAMES[i], fn: () -> edit(() -> style(id).color = COLORS[i] == '#FFFFFF' ? '' : COLORS[i]), tooltip: COLORS[i]}]);
        inspector.addButtons([for (i in 5...COLORS.length) {caption: COLOR_NAMES[i], fn: () -> edit(() -> style(id).color = COLORS[i]), tooltip: COLORS[i]}]);
        if (id.startsWith('golden-custom'))
        {
          var e:Dynamic = (cfg.custom : Array<Dynamic>)[Std.parseInt(id.substr(13))];
          inspector.addNote('Letter colours (generated label):');
          inspector.addText('Text colour', () -> e.textColor ?? '#FFFFFF', v -> edit(() -> e.textColor = v.trim()));
          inspector.addText('Selected colour', () -> e.selectedColor ?? '#FFC83D', v -> edit(() -> e.selectedColor = v.trim()));
        }
        else
        {
          inspector.addNote('The tint multiplies the FNF artwork colours (white = original).');
          inspector.addText('Rename (empty = FNF art)', () -> style(id, false)?.label ?? '', v -> edit(() -> style(id).label = v.trim()));
          inspector.addNote('A new name replaces the FNF button art with a generated label (text colours below).');
          inspector.addText('Text colour', () -> style(id, false)?.textColor ?? '#FFFFFF', v -> edit(() -> style(id).textColor = v.trim()));
          inspector.addText('Selected colour', () -> style(id, false)?.selectedColor ?? '#FFC83D', v -> edit(() -> style(id).selectedColor = v.trim()));
        }
      }
      else if (id == 'background')
        inspector.addText('Background tint', () -> cfg.backgroundColor ?? '', v -> edit(() -> cfg.backgroundColor = v.trim()));
      inspector.addButtons([
        {caption: 'Reset position/size', fn: () -> edit(() ->
          {
            if (id == 'logo') setPlace(id, 640, 110, 1) else setPlace(id, 0, 0, 1);
          })},
        {caption: 'Deselect', fn: () -> select(null)}
      ]);
    }
    inspector.addHeader('Background');
    inspector.addText('Background image', () -> cfg.background ?? '', v -> edit(() -> cfg.background = v.trim()));
    inspector.addText('Background tint', () -> cfg.backgroundColor ?? '', v -> edit(() -> cfg.backgroundColor = v.trim()));
    inspector.addButtons([{caption: 'Import background...', fn: () -> importImage('background', k -> cfg.background = k), tooltip: 'Copy a PNG into the mod (images/mainmenu/golden/)'}]);
    inspector.addHeader('Logo');
    inspector.addText('Logo image', () -> cfg.logo ?? '', v -> edit(() -> cfg.logo = v.trim()));
    inspector.addButtons([{caption: 'Import logo...', fn: () -> importImage('logo', k -> cfg.logo = k), tooltip: 'Copy a PNG into the mod and use it as the logo'}]);
    inspector.addNumber('Logo X', () -> cfg.logoX ?? 640.0, v -> edit(() -> cfg.logoX = v), 10);
    inspector.addNumber('Logo Y', () -> cfg.logoY ?? 110.0, v -> edit(() -> cfg.logoY = v), 10);
    inspector.addNumber('Logo scale', () -> cfg.logoScale ?? 1.0, v -> edit(() -> cfg.logoScale = v), 0.05, 0.05, 10);
    inspector.addHeader('Layout');
    inspector.addNumber('Spacing (0 = auto)', () -> cfg.spacing ?? 0.0, v -> edit(() -> cfg.spacing = v), 5, 0, 400);
    inspector.addNumber('Offset X', () -> cfg.offsetX ?? 0.0, v -> edit(() -> cfg.offsetX = v), 10);
    inspector.addHeader('Music');
    inspector.addText('Music (music/<key>/)', () -> cfg.music ?? '', v -> edit(() -> cfg.music = v.trim()));
    var list:Array<Dynamic> = cfg.items;
    if (selItem >= 0 && selItem < list.length)
    {
      var it:Dynamic = list[selItem];
      inspector.addHeader('Entry: ${it.id}');
      inspector.addToggle('Visible', () -> it.visible != false, v -> edit(() -> it.visible = v));
      inspector.addButtons([{caption: 'Move up', fn: () -> move(-1)}, {caption: 'Move down', fn: () -> move(1)}]);
    }
    var cus:Array<Dynamic> = cfg.custom;
    if (selCustom >= 0 && selCustom < cus.length)
    {
      var e:Dynamic = cus[selCustom];
      inspector.addHeader('Custom entry');
      inspector.addText('Label', () -> e.label, v -> edit(() -> e.label = v));
      inspector.addChoice('Action', () -> ACTIONS.concat([for (s in SongRegistry.instance.listEntryIds()) 'song:$s']), () -> e.action, v -> edit(() -> e.action = v));
      inspector.addText('Action (custom)', () -> e.action, v -> edit(() -> e.action = v.trim()));
      inspector.addText('Atlas (optional)', () -> e.atlas ?? '', v -> edit(() -> e.atlas = v.trim()));
      inspector.addButtons([{caption: 'Import button art...', fn: () -> importImage('button', k -> e.atlas = k, true), tooltip: 'A Sparrow PNG with its XML (frames "<name> idle" and "<name> selected")'}]);
      inspector.addNote('Atlas: a sparrow sheet in images/ with "<name> idle" and "<name> selected" frames; empty = generated from the label.');
      inspector.addButtons([{caption: 'Delete entry', fn: () ->
        {
          cus.splice(selCustom, 1);
          selCustom = -1;
          changed();
          rebuildBrowser();
          inspectorDirty = true;
        }}]);
    }
  }

  function rebuildGoldenInspector():Void
  {
    var S = golden.ui.GoldenMenuScene;
    var id = selTarget;
    if (id != null && !isExtra(id))
    {
      inspector.addHeader('Selected: ${targetLabel(id)}');
      if (id == 'weather')
      {
        var w = function():Dynamic
        {
          if (gold().weather == null)
          {
            var d:Dynamic = {};
            d.rain = 1.0;
            d.butterflies = true;
            gold().weather = d;
          }
          return gold().weather;
        };
        inspector.addToggle('Show weather', () -> S.el(cfg, 'weather')?.visible != false, v -> edit(() -> elRec('weather').visible = v));
        inspector.addNumber('Rain amount', () -> gold().weather?.rain ?? 1.0, v -> edit(() -> w().rain = Math.max(0, Math.min(3, v))), 0.1, 0, 3);
        inspector.addToggle('Butterflies', () -> gold().weather?.butterflies != false, v -> edit(() -> w().butterflies = v));
        inspector.addButtons([{caption: 'Send back (PgDn)', fn: () -> relayer(id, -1)}, {caption: 'Bring forward (PgUp)', fn: () -> relayer(id, 1)}]);
      }
      else
      {
        inspector.addNote('Drag to move, drag the yellow corner to resize. Arrows nudge (Shift = 10), + / - resize'
          + (isLayer(id) ? ', R / E rotate, PgUp / PgDn change the layer.' : '.'));
        var isButton = !isLayer(id) && id != 'gear' && id != 'buttons';
        inspector.addNumber(isButton || id == 'buttons' ? 'Move X' : 'X (centre)', () -> getPlace(id).a, v -> edit(() -> setPlace(id, v, getPlace(id).b, getPlace(id).c)), 5);
        inspector.addNumber(isButton || id == 'buttons' ? 'Move Y' : 'Y (centre)', () -> getPlace(id).b, v -> edit(() -> setPlace(id, getPlace(id).a, v, getPlace(id).c)), 5);
        if (!isButton && id != 'buttons')
          inspector.addNumber('Size', () -> getPlace(id).c, v -> edit(() -> setPlace(id, getPlace(id).a, getPlace(id).b, v)), 0.05, 0.05, 10);
        if (isLayer(id))
        {
          inspector.addNumber('Rotation', () -> S.el(cfg, id)?.angle ?? 0.0, v -> edit(() -> elRec(id).angle = v), 5, -360, 360);
          inspector.addNumber('Transparency', () -> S.el(cfg, id)?.alpha ?? 1.0, v -> edit(() -> elRec(id).alpha = Math.max(0, Math.min(1, v))), 0.05, 0, 1);
          inspector.addToggle('Visible', () -> S.el(cfg, id)?.visible != false, v -> edit(() -> elRec(id).visible = v));
          inspector.addButtons([{caption: 'Send back (PgDn)', fn: () -> relayer(id, -1)}, {caption: 'Bring forward (PgUp)', fn: () -> relayer(id, 1)}]);
          if (id != 'panel')
            inspector.addButtons([{caption: 'Change picture...', fn: () -> importImage(id, k -> elRec(id).image = k), tooltip: 'Copy a PNG into the mod and use it for this element'},
              {caption: 'Original picture', fn: () -> edit(() -> Reflect.deleteField(elRec(id), 'image'))}]);
        }
        if (isButton)
        {
          inspector.addText('Rename', () -> style(id, false)?.label ?? '', v -> edit(() -> style(id).label = v.trim()));
          inspector.addNote('The button keeps the Golden look with the new text.');
        }
        inspector.addButtons([{caption: 'Reset', fn: () -> edit(() -> resetElement(id))}, {caption: 'Deselect', fn: () -> select(null)}]);
      }
    }
    else if (id == null)
      inspector.addNote('Click anything in the preview (or pick it in the list on the left) to select it.');
    inspector.addHeader('Entries');
    var list:Array<Dynamic> = cfg.items;
    if (selItem >= 0 && selItem < list.length)
    {
      var it:Dynamic = list[selItem];
      inspector.addNote('Entry: ${it.id}');
      inspector.addToggle('Visible', () -> it.visible != false, v -> edit(() -> it.visible = v));
      inspector.addButtons([{caption: 'Move up', fn: () -> move(-1)}, {caption: 'Move down', fn: () -> move(1)}]);
    }
    else
      inspector.addNote('Pick an entry in the list to show/hide or reorder it (Credits is hidden in the Golden menu unless shown here).');
    var cus:Array<Dynamic> = cfg.custom;
    if (selCustom >= 0 && selCustom < cus.length)
    {
      var e:Dynamic = cus[selCustom];
      inspector.addHeader('Custom entry');
      inspector.addText('Label', () -> e.label, v -> edit(() -> e.label = v));
      inspector.addChoice('Action', () -> ACTIONS.concat([for (s in SongRegistry.instance.listEntryIds()) 'song:$s']), () -> e.action, v -> edit(() -> e.action = v));
      inspector.addButtons([{caption: 'Delete entry', fn: () ->
        {
          cus.splice(selCustom, 1);
          selCustom = -1;
          changed();
          rebuildBrowser();
          inspectorDirty = true;
        }}]);
    }
    inspector.addHeader('Music', true);
    inspector.addText('Music (music/<key>/)', () -> cfg.music ?? '', v -> edit(() -> cfg.music = v.trim()));
  }

  function resetElement(id:String):Void
  {
    if (isLayer(id) && gold().elements != null) Reflect.deleteField(gold().elements, id);
    else if (id == 'gear') Reflect.deleteField(gold(), 'gear');
    else if (id == 'buttons') Reflect.deleteField(gold(), 'buttons');
    else if (cfg.styles != null)
    {
      var st:Dynamic = Reflect.field(cfg.styles, id);
      if (st != null)
      {
        st.dx = 0.0;
        st.dy = 0.0;
      }
    }
    trace('[GOLDEN EDITOR] Main Menu Editor: reset $id');
  }

  /** Copy a PNG (and its XML when `sparrow`) into images/mainmenu/golden/ and use its key. */
  function importImage(what:String, use:String->Void, sparrow:Bool = false):Void
  {
    #if sys
    funkin.util.FileUtil.browseForFile('Main menu $what (PNG' + (sparrow ? ' + XML' : '') + ')', [funkin.util.FileUtil.FILE_FILTER_PNG], file ->
    {
      var src = file.fullPath;
      var name = EditorFiles.safeId(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(src)));
      var key = 'mainmenu/golden/$name';
      var err = EditorFiles.saveBytes(EditorFiles.modPath('images/$key.png'), sys.io.File.getBytes(src));
      var xml = haxe.io.Path.withoutExtension(src) + '.xml';
      if (err == null && sparrow)
      {
        if (!sys.FileSystem.exists(xml))
        {
          notify('Button art needs its Sparrow XML next to the PNG.', 0xFFFF5C5C);
          return;
        }
        err = EditorFiles.saveText(EditorFiles.modPath('images/$key.xml'), sys.io.File.getContent(xml));
      }
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      EditorFiles.reloadGameContent();
      edit(() -> use(key));
      inspectorDirty = true;
      trace('[GOLDEN EDITOR] Main Menu Editor: imported $what images/$key.png');
    }, () -> {});
    #end
  }

  function move(d:Int):Void
  {
    var list:Array<Dynamic> = cfg.items;
    var j = selItem + d;
    if (j < 0 || j >= list.length) return;
    var t = list[selItem];
    list[selItem] = list[j];
    list[j] = t;
    selItem = j;
    changed();
    rebuildBrowser();
    inspectorDirty = true;
  }

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
    rebuildBrowser();
  }

  override public function changed(?what:String):Void
  {
    super.changed(what);
    inspector.refresh();
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (armed && !leaving) mouseEditing();
    if (inspectorDirty) rebuildInspector();
  }
}
