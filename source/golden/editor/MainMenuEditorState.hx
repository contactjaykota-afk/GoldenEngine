package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxColor;
import funkin.data.song.SongRegistry;
import golden.editor.EditorUI;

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
  var preview:FlxSpriteGroup;
  var inspector:Inspector;
  var browser:Browser;
  var inspectorDirty:Bool = true;
  var selItem:Int = -1;
  var selCustom:Int = -1;

  public function new()
    super('Main Menu Editor');

  override function buildEditor():Void
  {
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
      items: [for (b in BUILTIN) {id: b, visible: true}],
      custom: []
    };
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    browser.onSelect = it ->
    {
      var d:Dynamic = it.data;
      selItem = d.kind == 'item' ? d.index : -1;
      selCustom = d.kind == 'custom' ? d.index : -1;
      // selecting an entry in the list also selects it in the preview (to drag / resize it)
      var tid:Null<String> = d.kind == 'item' ? (cfg.items : Array<Dynamic>)[d.index].id : (d.kind == 'custom' ? 'golden-custom${d.index}' : null);
      if (tid != null && targetSprite(tid) != null) select(tid);
      inspectorDirty = true;
    };
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('Add Entry', addCustom, 'Add a custom menu entry');
    addTool('Undo', undo, 'Undo (Ctrl+Z)');
    addTool('Redo', redo, 'Redo (Ctrl+Y)');
    addTool('Open Main Menu', () ->
    {
      if (dirty) doSave();
      leaving = true;
      FlxG.switchState(() -> new funkin.ui.mainmenu.MainMenuState());
    }, 'Save and open the real main menu');
    camWorld.zoom = (FlxG.width - leftW - rightW) / FlxG.width;
    centerWorkspaceOn(FlxG.width / 2, FlxG.height / 2);
    rebuildBrowser();
    resetHistory();
    trace('[GOLDEN EDITOR] Main Menu Editor: ${(cfg.items : Array<Dynamic>).length} entries, ${(cfg.custom : Array<Dynamic>).length} custom');
  }

  function rebuildBrowser():Void
  {
    var items:Array<BrowserItem> = [];
    var list:Array<Dynamic> = cfg.items;
    for (i in 0...list.length)
      items.push({folder: 'Entries (order)', label: '${i + 1}. ${ENTRY_NAMES.get(list[i].id) ?? list[i].id}' + (list[i].visible == false ? ' (hidden)' : ''), data: {kind: 'item', index: i}});
    var cus:Array<Dynamic> = cfg.custom;
    for (i in 0...cus.length)
      items.push({folder: 'Custom entries', label: '${cus[i].label} -> ${cus[i].action}', data: {kind: 'custom', index: i}});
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
    targets = [];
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
      s.y = top + spacing * i - s.height / 2 + (st?.dy ?? 0.0);
      var col:String = st?.color ?? '';
      if (col != '') s.color = FlxColor.fromString(col) ?? FlxColor.WHITE;
      preview.add(s);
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
    if (selTarget != null && !targets.exists(t -> t.id == selTarget)) selTarget = null;
    lastHandleLog = '';
    for (t in targets)
    {
      var c = worldToScreen(t.s.x + t.s.width / 2, t.s.y + t.s.height / 2);
      EditorUI.mapLog('menuitem:${t.id}', c.x - 1, c.y - 1, 2, 2);
    }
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
      if (sel != null && Math.abs(mx - handlePos(sel).x) <= hs && Math.abs(my - handlePos(sel).y) <= hs)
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
          if (mx >= t.s.x && mx <= t.s.x + t.s.width && my >= t.s.y && my <= t.s.y + t.s.height)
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
      if (drag.mode == 'move')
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
        trace('[GOLDEN EDITOR] Main Menu Editor: ${d.mode == "move" ? "moved" : "resized"} ${d.id} to ${pl.a}, ${pl.b} scale ${pl.c}');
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
    if (selTarget != null)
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
