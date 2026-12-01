package golden.editor.stage;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.data.stage.StageRegistry;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import funkin.util.FileUtil;
import golden.editor.EditorUI;
import golden.editor.PsychBox;
import haxe.io.Path;

using StringTools;

/**
 * Golden Engine — Stage Editor (inspired by Psych Engine's stage editor).
 *
 * Saves real FNF stage files (`data/stages/<id>.json` in the target mod), so the game loads them like any
 * stage. The preview is a real FNF Stage built from the document (GoldenPreviewStage) with real
 * characters. Editor-only organisation (folders, hidden/locked objects, preview characters) is kept in
 * `golden/stageeditor/<id>.json` next to it; hidden objects are left out of the stage file until shown.
 *
 * Layout: hierarchy (left), stage preview (centre), properties (right), character/camera bar (bottom),
 * file/edit/view tools (top).
 */
class StageEditorState extends GoldenEditorState
{
  static inline var BAR_H:Int = 64;
  static final CHARS:Array<String> = ['bf', 'dad', 'gf'];
  static final CHAR_LABEL:Map<String, String> = ['bf' => 'Boyfriend', 'dad' => 'Opponent', 'gf' => 'Girlfriend'];
  static final PARALLAX:Array<{name:String, v:Float}> = [
    {name: 'Static', v: 0.0}, {name: 'Far', v: 0.3}, {name: 'Slow', v: 0.6}, {name: 'Normal', v: 1.0}, {name: 'Fast front', v: 1.3}
  ];
  static final BLENDS:Array<String> = ['', 'add', 'multiply', 'screen', 'lighten', 'darken', 'difference', 'overlay', 'subtract', 'invert'];

  /** Kept across a Test Stage round trip. */
  static var keepId:Null<String> = null;

  var stageId:String = 'golden-stage';
  var raw:Dynamic;
  var meta:Dynamic;
  /** Back-to-front order of keys ("p:<prop name>" or "c:bf|dad|gf"); z-index comes from this order. */
  var order:Array<String> = [];

  var preview:Null<GoldenPreviewStage> = null;
  var inspector:Inspector;
  var browser:Browser;
  var inspectorDirty:Bool = true;
  var selected:Array<String> = [];
  var clipboard:Null<String> = null;

  var showGrid:Bool = false;
  var snapGrid:Bool = false;
  var gridSize:Int = 50;
  var cameraView:Bool = false;
  var cameraTarget:String = 'bf';
  var playAnim:Map<String, String> = [];

  var overlay:FlxSpriteGroup;
  var lines:Array<FlxSprite> = [];
  var lineUsed:Int = 0;
  var barText:FlxText;
  var newName:String = '';
  var newColor:String = '#4060A0';
  var existingKey:String = '';
  var saveAsId:String = '';
  var newFolder:String = '';

  var drag:Null<{mode:String, mx:Float, my:Float, start:Map<String, Dynamic>, cx:Float, cy:Float, d0:Float, a0:Float}> = null;

  public function new()
    super('Stage Editor');

  override function shortcutBottom():Float
    return FlxG.height - GoldenEditorState.BOTTOM - BAR_H - 4;

  override function shortcutHelp():Array<String>
    return [
      'Arrows move (Shift x10)   Page Up / Down layer   Delete remove',
      'Ctrl+C / Ctrl+V copy / paste   Ctrl+D duplicate   H / L hide / lock',
      'G grid   N snap   C camera view   Home reset view'
    ];

  override function buildEditor():Void
  {
    addTool('New', () -> confirmDiscard(() -> newStage('golden-stage')), 'New empty stage');
    addTool('Test Stage', testStage, 'Save, then play a song on this stage (F9 returns here)');
    addTool('Grid', () ->
    {
      showGrid = !showGrid;
      trace('[GOLDEN EDITOR] Stage Editor: grid ${showGrid ? "on" : "off"}');
    }, 'Show the grid (G)');
    addTool('Snap', () ->
    {
      snapGrid = !snapGrid;
      notify('Snap to grid ${snapGrid ? "on" : "off"} ($gridSize px)');
      trace('[GOLDEN EDITOR] Stage Editor: snap ${snapGrid ? "on" : "off"}');
    }, 'Snap moved objects to the grid (N)');
    addTool('Camera View', () -> setCameraView(!cameraView), 'Show what the gameplay camera sees (C)');
    addTool('Undo', undo, 'Undo (Ctrl+Z)');
    addTool('Redo', redo, 'Redo (Ctrl+Y)');

    overlay = new FlxSpriteGroup();
    if (floatingUI())
    {
      // Psych layout: the object properties live in the "Object" tab of the right box
      inspector = ui(new Inspector(FlxG.width - TAB_BOX_W - 10, 0, TAB_BOX_W, TAB_BOX_H));
      noAutoFrame.push(inspector);
    }
    else
    {
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM - BAR_H));
    browser.onSelect = it ->
    {
      var d:Dynamic = it.data;
      if (d.kind == 'obj') selectOnly(d.key);
    };
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM - BAR_H));
    }

    // bottom bar: characters + camera (Psych layout: a floating box bottom-left, info text top-centre)
    if (floatingUI()) buildPsychStage();
    else
    {
    var by = FlxG.height - GoldenEditorState.BOTTOM - BAR_H;
    ui(EditorUI.rect(0, by, FlxG.width, BAR_H, EditorUI.PANEL));
    ui(EditorUI.rect(0, by, FlxG.width, 1, EditorUI.ACCENT));
    ui(EditorUI.text(8, by + 6, 90, 'CHARACTERS', 11, EditorUI.ACCENT));
    var bx = 8.0;
    for (c in CHARS)
    {
      ui(new EButton(bx, by + 24, 96, 22, CHAR_LABEL.get(c), () -> selectOnly('c:$c'), 'Select ${CHAR_LABEL.get(c)} (drag it in the preview)'));
      bx += 100;
    }
    ui(EditorUI.text(bx + 14, by + 6, 120, 'CAMERA', 11, EditorUI.ACCENT));
    bx += 14;
    for (c in CHARS)
    {
      ui(new EButton(bx, by + 24, 88, 22, 'Focus ' + (c == 'bf' ? 'BF' : (c == 'dad' ? 'Opp' : 'GF')), () ->
      {
        cameraTarget = c;
        setCameraView(true);
      }, 'Preview the gameplay camera on ${CHAR_LABEL.get(c)}'));
      bx += 92;
    }
    ui(new EButton(bx, by + 24, 26, 22, '-', () -> zoomView(1 / 1.2), 'Zoom out (wheel)'));
    ui(new EButton(bx + 30, by + 24, 26, 22, '+', () -> zoomView(1.2), 'Zoom in (wheel)'));
    ui(new EButton(bx + 60, by + 24, 110, 22, 'Reset view', resetView, 'Fit the whole stage (Home)'));
    barText = ui(EditorUI.text(bx + 180, by + 8, FlxG.width - bx - 190, '', 12, EditorUI.TEXT));
    }

    var id = keepId ?? 'mainStage';
    keepId = null;
    if (!loadStage(id)) newStage('golden-stage');
    resetHistory();
  }

  override function floatingUI():Bool
    return true;

  // ---- Psych Engine layout (user direction 2026-11-30: "exactly like" Psych's Stage Editor) ----------

  static inline var TAB_BOX_W:Int = 330;
  static inline var TAB_BOX_H:Int = 400;

  var spriteBox:Null<PsychBox> = null;
  var stageBox:PsychBox;
  var tabBox:PsychBox;
  var camText:FlxText;
  var camHit:PsychBox;
  var lastSel:String = '';

  // Psych's editor has no toolbar / side panels / key list: everything is placed by hand
  override function floatTools():Bool
    return false;

  override function showShortcutHelp():Bool
    return false;

  static final DIRECTORIES:Array<String> = ['shared', 'week1', 'week2', 'week3', 'week4', 'week5', 'week6', 'week7', 'weekend1'];

  function buildPsychStage():Void
  {
    // Sprite List (top-left) + the button column next to it
    spriteBox = box(new PsychBox('sprites', 60, 40, 240, 8 + 8 * 24 + 18, ['Sprite List']));
    spriteBox.radioList('Sprite List', 10, 6, 222, 8, () ->
    {
      if (order == null) return [];
      var rev = order.copy();
      rev.reverse(); // front first
      return [
        for (k in rev)
          {key: k, label: (k.startsWith('c:') ? '- ${labelOf(k)} -' : labelOf(k)) + (isHidden(k) ? ' (hidden)' : '') + (isLocked(k) ? ' (locked)' : '')}
      ];
    }, k -> selected.contains(k), (k, shift) ->
    {
      if (shift)
      {
        if (selected.contains(k)) selected.remove(k) else selected.push(k);
        inspectorDirty = true;
      }
      else
        selectOnly(k);
      tabBox.selectTab('Object');
    });
    var btns = box(new PsychBox('spritebuttons', 312, 60, 82, 150, ['Buttons'], true));
    btns.button('Buttons', 0, 0, 82, 'Move Up', () -> moveSelected(1), 'Bring the selected object forward (Page Up)');
    btns.button('Buttons', 0, 30, 82, 'Move Down', () -> moveSelected(-1), 'Send the selected object back (Page Down)');
    btns.dropButton('Buttons', 0, 60, 82, 'New', () -> ['Import image...', 'Existing image...', 'Colour box', 'New folder...'], v -> newObject(v), 0xFF1E8C1E,
      'Add an object to the stage');
    btns.button('Buttons', 0, 90, 82, 'Duplicate', duplicateSelected, 'Duplicate the selection (Ctrl+D)', 0xFF2442D6);
    btns.button('Buttons', 0, 120, 82, 'Delete', deleteSelected, 'Delete the selection (Delete)', 0xFFD62424);

    // Stage box (top-right)
    stageBox = box(new PsychBox('stage', FlxG.width - TAB_BOX_W - 10, 40, TAB_BOX_W, 64, ['Stage']));
    stageBox.label('Stage', 10, 6, 'Stage:');
    stageBox.dropdown('Stage', 10, 22, 160, () -> StageRegistry.instance.listEntryIds(), () -> stageId, v -> confirmDiscard(() ->
    {
      loadStage(v);
      resetHistory();
    }), 'Stage');
    stageBox.button('Stage', 190, 8, 128, 'Reload', () -> confirmDiscard(() ->
    {
      if (loadStage(stageId)) resetHistory();
    }), 'Load the stage file again (drops unsaved edits)');
    stageBox.button('Stage', 190, 36, 128, 'Load Template', () -> confirmDiscard(() ->
    {
      newStage('golden-stage');
      resetHistory();
    }), 'Start from the empty FNF stage template (Boyfriend, Opponent, Girlfriend)', 0xFFE02020);

    // Meta | Data | Object
    tabBox = box(new PsychBox('stagetabs', FlxG.width - TAB_BOX_W - 10, 40 + PsychBox.TAB_H + 64 + 12, TAB_BOX_W, TAB_BOX_H, ['Meta', 'Data', 'Object']));
    // the Object tab shows the inspector on top of this box: draw it after the box
    if (inspector != null)
    {
      remove(inspector, true);
      add(inspector);
    }
    var t = tabBox;
    t.onTab = v -> trace('[GOLDEN EDITOR] Stage Editor: tab "$v"');
    // Meta
    t.label('Meta', 10, 6, 'Display Name:');
    t.field('Meta', 10, 22, 300, () -> raw?.name ?? '', v -> edit(() -> raw.name = v), 'Display name');
    t.label('Meta', 10, 48, 'Save As (stage id):');
    t.field('Meta', 10, 64, 180, () -> saveAsId, v -> saveAsId = EditorFiles.safeId(v), 'Save as id');
    t.button('Meta', 200, 62, 110, 'Save As', () ->
    {
      if (saveAsId == '')
      {
        notify('Type an id for the copy first.', 0xFFFFB347);
        return;
      }
      stageId = saveAsId;
      saveAsId = '';
      doSave();
      t.refresh();
    }, 'Save a copy under a new id (data/stages/<id>.json)');
    t.liveLabel('Meta', 10, 96, 300, () -> 'Saving into: ' + (EditorFiles.target() ?? '(no mod)'));
    t.button('Meta', 10, 114, 140, 'Change Mod', cycleTarget, 'Mod the editor saves into (click to cycle)');
    t.button('Meta', 160, 114, 150, 'Test Stage', testStage, 'Save, then play a song on this stage (F9 returns here)');
    t.button('Meta', 10, 146, 140, 'Undo', undo, 'Undo (Ctrl+Z)');
    t.button('Meta', 160, 146, 150, 'Redo', redo, 'Redo (Ctrl+Y)');
    t.button('Meta', 10, 178, 140, 'Editors', () ->
    {
      exitTarget = 'hub';
      leave();
    }, 'Back to the Editors list');
    t.button('Meta', 160, 178, 150, 'Main Menu', () ->
    {
      exitTarget = 'menu';
      leave();
    }, 'Back to the main menu (Esc)');
    t.label('Meta', 10, 214, 'Folders: pick one for the selection in Object.\nNew > New folder... makes one.', 0xFFCFCFCF);
    // Data
    t.label('Data', 10, 6, 'Compiled Assets:');
    t.dropdown('Data', 10, 22, 160, () ->
    {
      var d = DIRECTORIES.copy();
      var cur:String = raw?.directory ?? 'shared';
      if (!d.contains(cur)) d.push(cur);
      return d;
    }, () -> raw?.directory ?? 'shared', v -> edit(() -> raw.directory = v), 'Compiled Assets');
    t.label('Data', 10, 52, 'Camera Offsets:');
    var ys = [86, 126, 166];
    for (i in 0...3)
    {
      var c = ['dad', 'gf', 'bf'][i];
      t.label('Data', 10, ys[i] - 16, ['Opponent:', 'Girlfriend:', 'Boyfriend:'][i]);
      t.stepper('Data', 10, ys[i], 50, () -> camOff(c, 0), v -> edit(() -> setCamOff(c, 0, v)), 10, null, null, '$c camera X');
      t.stepper('Data', 110, ys[i], 50, () -> camOff(c, 1), v -> edit(() -> setCamOff(c, 1, v)), 10, null, null, '$c camera Y');
    }
    t.label('Data', 10, 196, 'Camera Data:');
    t.label('Data', 10, 214, 'Zoom:');
    t.stepper('Data', 10, 230, 50, () -> num(raw, 'cameraZoom', 1.0), v -> edit(() -> raw.cameraZoom = Math.max(0.05, v)), 0.05, 0.05, 5, 'Zoom');
    t.label('Data', 10, 260, 'Songs and events move the camera; the stage\nsets the zoom and these offsets.', 0xFFCFCFCF);
    t.button('Data', 200, 300, 110, 'Save', doSave, 'Save into the target mod (Ctrl+S)');
    t.selectTab('Data');

    // bottom: camera target (click to change), F1 help, grid check boxes
    camText = ui(new FlxText(40, FlxG.height - 44, 420, '', 24));
    camText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);
    camText.borderSize = 2;
    camHit = box(new PsychBox('camtarget', 40, FlxG.height - 44, 420, 30, ['Camera'], true));
    var help = ui(new FlxText(0, FlxG.height - 44, FlxG.width, 'Press F1 for Help', 24));
    help.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, 0xFF000000);
    help.borderSize = 2;
    var checks = box(new PsychBox('grid', FlxG.width - 340, FlxG.height - 34, 290, 24, ['Grid'], true));
    checks.check('Grid', 0, 4, 'Show Grid?', () -> showGrid, v ->
    {
      showGrid = v;
      trace('[GOLDEN EDITOR] Stage Editor: grid ${showGrid ? "on" : "off"}');
    });
    checks.check('Grid', 140, 4, 'Snap to Grid?', () -> snapGrid, v ->
    {
      snapGrid = v;
      trace('[GOLDEN EDITOR] Stage Editor: snap ${snapGrid ? "on" : "off"}');
    });
    barText = ui(new FlxText(400, 10, FlxG.width - 400 - TAB_BOX_W - 30, '', 14));
    barText.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, CENTER, OUTLINE, 0xFF000000);
    barText.borderSize = 2;
  }

  function camOff(c:String, i:Int):Float
  {
    var d:Dynamic = raw == null ? null : Reflect.field(raw.characters, c);
    if (d == null || d.cameraOffsets == null) return 0;
    return d.cameraOffsets[i];
  }

  function setCamOff(c:String, i:Int, v:Float):Void
  {
    var d:Dynamic = Reflect.field(raw.characters, c);
    if (d.cameraOffsets == null) d.cameraOffsets = [0.0, 0.0];
    d.cameraOffsets[i] = v;
  }

  function moveSelected(d:Int):Void
  {
    if (selected.length != 1) return;
    var k = selected[0];
    edit(() -> moveOrder(k, d));
  }

  function newObject(kind:String):Void
  {
    switch (kind)
    {
      case 'Import image...':
        importImage();
      case 'Colour box':
        addColorBox();
      case 'Existing image...':
        openSubState(new golden.ui.GoldenDialogs.GoldenPromptSubState('Image key already in the game or a mod (e.g. stageback):', existingKey, v ->
        {
          existingKey = v.trim();
          if (existingKey != '') addImageFromKey(existingKey);
        }));
      case 'New folder...':
        openSubState(new golden.ui.GoldenDialogs.GoldenPromptSubState('New folder name:', '', v ->
        {
          var nf = v.trim();
          if (nf == '' || (meta.folderList : Array<String>).contains(nf)) return;
          edit(() -> (meta.folderList : Array<String>).push(nf));
          trace('[GOLDEN EDITOR] Stage Editor: folder "$nf" created');
        }));
      default:
    }
    tabBox.selectTab('Object');
  }

  static final CAM_CYCLE:Array<String> = ['', 'bf', 'dad', 'gf'];

  /** Per-frame upkeep of the Psych layout: the Object tab shows the inspector, camera text, list selection. */
  function updatePsychStage():Void
  {
    var showInsp = tabBox.selected == 'Object' && !tabBox.folded;
    if (inspector.visible != showInsp)
    {
      inspector.visible = showInsp;
      inspector.active = showInsp;
      // the group setter shows every row: re-run the layout so rows outside the panel hide again
      if (showInsp) inspector.setHeight(inspector.ph);
    }
    if (inspector.x != tabBox.x || inspector.y != tabBox.y + PsychBox.TAB_H)
    {
      inspector.x = tabBox.x;
      inspector.y = tabBox.y + PsychBox.TAB_H;
    }
    camText.text = 'Camera Target: ' + (cameraView ? CHAR_LABEL.get(cameraTarget) : 'Free');
    if (FlxG.mouse.justReleased && subState == null && EditorUI.mouseOver(camUI, camText.x, camText.y, camText.textField.textWidth + 8, 30))
    {
      var i = CAM_CYCLE.indexOf(cameraView ? cameraTarget : '');
      var n = CAM_CYCLE[(i + 1) % CAM_CYCLE.length];
      if (n == '') setCameraView(false);
      else
      {
        cameraTarget = n;
        setCameraView(true);
      }
    }
    var sel = selected.join(',');
    if (sel != lastSel)
    {
      lastSel = sel;
      spriteBox.refresh();
    }
    if (FlxG.keys.justPressed.F1 && subState == null) openSubState(new golden.ui.GoldenDialogs.GoldenMessageSubState('Stage Editor - Help', [
      'Click an object (or pick it in the Sprite List) to select it; Shift+click adds more.',
      'Drag to move. Arrows nudge (Shift x10). Page Up / Down: layer. Delete: remove.',
      'Ctrl+C / Ctrl+V copy / paste   Ctrl+D duplicate   H hide   L lock',
      'G grid   N snap   C camera view   Home reset view',
      'Mouse wheel zoom   Right-drag / Space+drag pan',
      'Ctrl+S save   Ctrl+Z / Ctrl+Y undo / redo   Esc back'
    ].join('\n')));
  }

  // ---- document ----------------------------------------------------------------------------------

  static function num(d:Dynamic, f:String, def:Float):Float
  {
    var v:Dynamic = Reflect.field(d, f);
    return v == null ? def : Std.parseFloat(Std.string(v));
  }

  static function arr2(d:Dynamic, f:String, a:Float, b:Float):Array<Float>
  {
    var v:Dynamic = Reflect.field(d, f);
    if (Std.isOfType(v, Array) && (v : Array<Dynamic>).length >= 2) return [Std.parseFloat(Std.string(v[0])), Std.parseFloat(Std.string(v[1]))];
    if (v != null && !Std.isOfType(v, Array)) return [Std.parseFloat(Std.string(v)), Std.parseFloat(Std.string(v))];
    return [a, b];
  }

  function props():Array<Dynamic>
    return raw.props;

  function propByName(n:String):Null<Dynamic>
  {
    for (p in props())
      if (p.name == n) return p;
    return null;
  }

  function objOf(key:String):Null<Dynamic>
  {
    if (key.startsWith('p:')) return propByName(key.substr(2));
    if (key.startsWith('c:')) return Reflect.field(raw.characters, key.substr(2));
    return null;
  }

  function labelOf(key:String):String
    return key.startsWith('c:') ? CHAR_LABEL.get(key.substr(2)) : key.substr(2);

  function isHidden(key:String):Bool
    return (meta.hidden : Array<String>).contains(key);

  function isLocked(key:String):Bool
    return (meta.locked : Array<String>).contains(key);

  function folderOf(key:String):String
  {
    var f:Dynamic = Reflect.field(meta.folders, key);
    return f == null ? '' : Std.string(f);
  }

  function uniqueName(base:String):String
  {
    var b = base.trim() == '' ? 'object' : base.trim();
    var n = b, i = 2;
    while (propByName(n) != null)
      n = b + i++;
    return n;
  }

  /** Normalise a prop so every field the editor uses exists (FNF defaults). */
  function normProp(p:Dynamic):Void
  {
    if (p.name == null || p.name == '') p.name = uniqueName('object');
    p.position = arr2(p, 'position', 0.0, 0.0);
    p.scale = arr2(p, 'scale', 1.0, 1.0);
    p.scroll = arr2(p, 'scroll', 1.0, 1.0);
    p.alpha = num(p, 'alpha', 1.0);
    p.angle = num(p, 'angle', 0.0);
    if (p.animations == null) p.animations = [];
    for (a in (p.animations : Array<Dynamic>))
    {
      a.offsets = arr2(a, 'offsets', 0.0, 0.0);
      a.frameRate = Std.int(num(a, 'frameRate', 24));
      if (a.looped == null) a.looped = false;
    }
    if (p.flipX == null) p.flipX = false;
    if (p.flipY == null) p.flipY = false;
    if (p.isPixel == null) p.isPixel = false;
  }

  function normChar(c:Dynamic):Void
  {
    c.position = arr2(c, 'position', 0.0, 0.0);
    c.cameraOffsets = arr2(c, 'cameraOffsets', 0.0, 0.0);
    c.scroll = arr2(c, 'scroll', 1.0, 1.0);
    c.scale = num(c, 'scale', 1.0);
    c.alpha = num(c, 'alpha', 1.0);
    c.angle = num(c, 'angle', 0.0);
  }

  function emptyMeta():Dynamic
    return {folders: {}, folderList: ['Background', 'Middle Ground', 'Foreground'], hidden: [], locked: [], preview: {bf: 'bf', dad: 'dad', gf: 'gf'}, hiddenProps: []};

  function newStage(id:String):Void
  {
    stageId = id;
    raw = {
      version: Std.string(StageRegistry.STAGE_DATA_VERSION),
      name: 'New Stage',
      cameraZoom: 1.0,
      props: [],
      characters: {
        bf: {zIndex: 300, position: [989.5, 885.0], cameraOffsets: [-100.0, -100.0]},
        dad: {zIndex: 200, position: [335.0, 885.0], cameraOffsets: [150.0, -100.0]},
        gf: {zIndex: 100, position: [751.5, 787.0], cameraOffsets: [0.0, 0.0]}
      }
    };
    meta = emptyMeta();
    for (c in CHARS)
      normChar(Reflect.field(raw.characters, c));
    order = ['c:gf', 'c:dad', 'c:bf'];
    selected = [];
    rebuildAll();
    resetView();
    trace('[GOLDEN EDITOR] Stage Editor: new stage "$id"');
  }

  function loadStage(id:String):Bool
  {
    var path = Paths.json('stages/$id');
    if (!Assets.exists(path))
    {
      notify('Stage "$id" not found.', 0xFFFF5C5C);
      return false;
    }
    var r:Dynamic = null;
    try
      r = haxe.Json.parse(Assets.getText(path))
    catch (e:Dynamic)
    {
      notify('Could not read stage "$id": $e', 0xFFFF5C5C);
      return false;
    }
    if (r == null || r.characters == null) return false;
    stageId = id;
    raw = r;
    if (raw.props == null) raw.props = [];
    var mp = EditorFiles.modPath('golden/stageeditor/$id.json');
    meta = mp != null && EditorFiles.exists(mp) ? EditorFiles.loadJson(mp) : null;
    if (meta == null) meta = emptyMeta();
    for (f in Reflect.fields(emptyMeta()))
      if (Reflect.field(meta, f) == null) Reflect.setField(meta, f, Reflect.field(emptyMeta(), f));
    // hidden objects are kept out of the stage file; bring them back into the document
    for (hp in (meta.hiddenProps : Array<Dynamic>))
      if (propByName(hp.name) == null) props().push(hp);
    meta.hiddenProps = [];
    for (p in props())
      normProp(p);
    for (c in CHARS)
    {
      if (Reflect.field(raw.characters, c) == null) Reflect.setField(raw.characters, c, {zIndex: 0, position: [0.0, 0.0]});
      normChar(Reflect.field(raw.characters, c));
    }
    // order by z-index (stable)
    var all:Array<{k:String, z:Float, i:Int}> = [];
    var i = 0;
    for (p in props())
      all.push({k: 'p:' + p.name, z: num(p, 'zIndex', 0), i: i++});
    for (c in CHARS)
      all.push({k: 'c:$c', z: num(Reflect.field(raw.characters, c), 'zIndex', 0), i: i++});
    all.sort((a, b) -> a.z == b.z ? a.i - b.i : (a.z < b.z ? -1 : 1));
    order = [for (x in all) x.k];
    selected = [];
    rebuildAll();
    resetView();
    trace('[GOLDEN EDITOR] Stage Editor: loaded "$id" (${props().length} objects)');
    return true;
  }

  override function serialize():String
    return haxe.Json.stringify({id: stageId, raw: raw, meta: meta, order: order});

  override function deserialize(s:String):Void
  {
    var d:Dynamic = haxe.Json.parse(s);
    stageId = d.id;
    raw = d.raw;
    meta = d.meta;
    order = d.order;
    selected = selected.filter(k -> objOf(k) != null);
    rebuildAll();
  }

  override function refreshPanels():Void
  {
    rebuildBrowser();
    inspectorDirty = true;
  }

  function rebuildAll():Void
  {
    rebuildPreview();
    rebuildBrowser();
    inspectorDirty = true;
  }

  /** Stage file as the game reads it: z-index from the order, hidden objects left out. */
  function stageForGame():Dynamic
  {
    var out:Dynamic = haxe.Json.parse(haxe.Json.stringify(raw));
    var z = 0;
    var zOf:Map<String, Int> = [];
    for (k in order)
    {
      z += 10;
      zOf.set(k, z);
    }
    var list:Array<Dynamic> = [];
    for (p in (out.props : Array<Dynamic>))
    {
      var k = 'p:' + p.name;
      p.zIndex = zOf.get(k) ?? 0;
      if (!isHidden(k)) list.push(p);
    }
    out.props = list;
    for (c in CHARS)
      Reflect.setField(Reflect.field(out.characters, c), 'zIndex', zOf.get('c:$c') ?? 0);
    return out;
  }

  override function save():Null<String>
  {
    var data = stageForGame();
    // make sure FNF can read what we write
    var parsed = StageRegistry.instance.parseEntryDataRaw(haxe.Json.stringify(data), '$stageId.json');
    if (parsed == null) return 'The stage data is not valid for FNF (see the log).';
    var err = EditorFiles.saveText(EditorFiles.modPath('data/stages/$stageId.json'), haxe.Json.stringify(data, null, '  '));
    if (err != null) return err;
    var m:Dynamic = haxe.Json.parse(haxe.Json.stringify(meta));
    m.hiddenProps = [for (p in props()) if (isHidden('p:' + p.name)) p];
    err = EditorFiles.saveJson(EditorFiles.modPath('golden/stageeditor/$stageId.json'), m);
    if (err != null) return err;
    releasePreview();
    EditorFiles.reloadGameContent();
    rebuildPreview();
    trace('[GOLDEN EDITOR] Stage Editor: saved "$stageId" (${(data.props : Array<Dynamic>).length} objects)');
    return null;
  }

  function confirmDiscard(fn:Void->Void):Void
  {
    if (!dirty)
    {
      fn();
      return;
    }
    openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved changes to "$stageId"?', fn));
  }

  // ---- preview -----------------------------------------------------------------------------------

  function releasePreview():Void
  {
    if (preview == null) return;
    remove(preview, true);
    try
    {
      ScriptEventDispatcher.callEvent(preview, new ScriptEvent(DESTROY, false));
      preview.destroy();
    }
    catch (e:Dynamic)
      trace('[GOLDEN EDITOR] Stage preview release: $e');
    preview = null;
  }

  override function rebuildPreview():Void
  {
    if (raw == null) return;
    releasePreview();
    var data = stageForGame();
    var sd = StageRegistry.instance.parseEntryDataRaw(haxe.Json.stringify(data), '$stageId.json');
    if (sd == null)
    {
      notify('Stage data could not be parsed (see the log).', 0xFFFF5C5C);
      return;
    }
    try
    {
      preview = new GoldenPreviewStage(stageId, sd);
      preview.revive();
      ScriptEventDispatcher.callEvent(preview, new ScriptEvent(CREATE, false));
      for (c in CHARS)
      {
        if (isHidden('c:$c')) continue;
        var id:String = Reflect.field(meta.preview, c) ?? c;
        var ch = CharacterDataParser.fetchCharacter(id);
        if (ch == null) continue;
        preview.addCharacter(ch, c == 'bf' ? BF : (c == 'dad' ? DAD : GF));
      }
      preview.refresh();
      insert(0, preview);
      for (k => an in playAnim)
      {
        var sp = spriteOf(k);
        if (sp != null && Std.isOfType(sp, funkin.play.stage.Bopper)) cast(sp, funkin.play.stage.Bopper).playAnimation(an, true);
      }
    }
    catch (e:Dynamic)
    {
      notify('Stage preview failed: $e', 0xFFFF5C5C);
      trace('[GOLDEN EDITOR] Stage preview failed: $e');
      preview = null;
    }
    if (cameraView) applyCameraView();
  }

  function spriteOf(key:String):Null<FlxSprite>
  {
    if (preview == null) return null;
    if (key.startsWith('p:')) return preview.getNamedProp(key.substr(2));
    return switch (key)
    {
      case 'c:bf': preview.getBoyfriend();
      case 'c:dad': preview.getDad();
      case 'c:gf': preview.getGirlfriend();
      default: null;
    }
  }

  function zoomView(k:Float):Void
  {
    camWorld.zoom = Math.max(0.05, Math.min(8, camWorld.zoom * k));
    trace('[GOLDEN EDITOR] Stage Editor: view zoom ${Math.round(camWorld.zoom * 100)}%');
  }

  /** Frame all objects (or the default area) in the workspace. */
  function resetView():Void
  {
    cameraView = false;
    var minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
    for (k in order)
    {
      var s = spriteOf(k);
      if (s == null) continue;
      minX = Math.min(minX, s.x);
      minY = Math.min(minY, s.y);
      maxX = Math.max(maxX, s.x + s.width);
      maxY = Math.max(maxY, s.y + s.height);
    }
    if (minX > maxX)
    {
      minX = -200;
      minY = -100;
      maxX = 1600;
      maxY = 1100;
    }
    var aw = FlxG.width - leftW - rightW, ah = FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM - BAR_H;
    camWorld.zoom = Math.max(0.05, Math.min(aw / (maxX - minX + 200) / (aw / FlxG.width), ah / (maxY - minY + 200) / (ah / FlxG.height)) * 0.9);
    camWorld.zoom = Math.min(camWorld.zoom, (aw / FlxG.width));
    centerWorkspaceOn((minX + maxX) / 2, (minY + maxY) / 2);
  }

  override public function workspaceCenter():{x:Float, y:Float}
    return floatingUI() ? {x: FlxG.width / 2, y: FlxG.height / 2} : {x: (leftW + (FlxG.width - rightW)) / 2, y: (GoldenEditorState.TOP + (FlxG.height - GoldenEditorState.BOTTOM - BAR_H)) / 2};

  override public function mouseInWorkspace():Bool
  {
    if (floatingUI()) return super.mouseInWorkspace();
    var p = FlxG.mouse.getViewPosition(camUI);
    var r = p.x > leftW && p.x < FlxG.width - rightW && p.y > GoldenEditorState.TOP && p.y < FlxG.height - GoldenEditorState.BOTTOM - BAR_H;
    p.put();
    return r;
  }

  function setCameraView(on:Bool):Void
  {
    cameraView = on;
    if (on) applyCameraView();
    trace('[GOLDEN EDITOR] Stage Editor: camera view ${on ? "on (" + cameraTarget + ")" : "off"}');
  }

  /** Frame the workspace like the gameplay camera focused on the chosen character. */
  function applyCameraView():Void
  {
    var c:BaseCharacter = cast spriteOf('c:$cameraTarget');
    if (c == null) return;
    var aw = FlxG.width - leftW - rightW;
    camWorld.zoom = aw / FlxG.width * num(raw, 'cameraZoom', 1.0);
    centerWorkspaceOn(c.cameraFocusPoint.x, c.cameraFocusPoint.y);
  }

  // ---- hierarchy (left) --------------------------------------------------------------------------

  function rebuildBrowser():Void
  {
    if (raw == null) return;
    if (browser == null)
    {
      spriteBox?.refresh();
      return;
    }
    var items:Array<BrowserItem> = [];
    var rev = order.copy();
    rev.reverse(); // front first, like a layer list
    for (k in rev)
    {
      var f = folderOf(k);
      var folder = k.startsWith('c:') ? 'Characters' : (f == '' ? 'Objects' : 'Objects/' + f);
      var tag = (isHidden(k) ? ' (hidden)' : '') + (isLocked(k) ? ' (locked)' : '');
      items.push({folder: folder, label: labelOf(k) + tag, data: {kind: 'obj', key: k}});
    }
    for (fname in (meta.folderList : Array<String>))
      if (!items.exists(it -> it.folder == 'Objects/' + fname)) items.push({folder: 'Objects/' + fname, label: '(empty folder)', data: {kind: 'none'}});
    browser.setItems(items);
  }

  function selectOnly(key:Null<String>):Void
  {
    selected = key == null ? [] : [key];
    inspectorDirty = true;
    if (key != null) trace('[GOLDEN EDITOR] Stage Editor: selected ${labelOf(key)}');
  }

  // ---- edits -------------------------------------------------------------------------------------

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
    rebuildBrowser();
    inspectorDirty = true;
  }

  function moveOrder(key:String, d:Int):Void
  {
    var i = order.indexOf(key);
    var j = i + d;
    if (i < 0 || j < 0 || j >= order.length) return;
    order[i] = order[j];
    order[j] = key;
    trace('[GOLDEN EDITOR] Stage Editor: ${labelOf(key)} moved ${d > 0 ? "forward" : "back"} (layer ${j + 1} of ${order.length})');
  }

  function addProp(p:Dynamic, ?folder:String):Void
  {
    p.name = uniqueName(p.name);
    normProp(p);
    props().push(p);
    // new objects go in front of the background, behind the characters
    var firstChar = order.indexOf('c:gf');
    if (firstChar < 0) firstChar = order.length;
    order.insert(firstChar, 'p:' + p.name);
    if (folder != null && folder != '') Reflect.setField(meta.folders, 'p:' + p.name, folder);
    selected = ['p:' + p.name];
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Stage Editor: added "${p.name}" (${p.assetPath})');
  }

  /** Where new objects appear: the centre of the visible workspace. */
  function viewCenter():{x:Float, y:Float}
  {
    var c = workspaceCenter();
    return {
      x: camWorld.scroll.x + camWorld.viewMarginX + (c.x - camWorld.x) / camWorld.zoom,
      y: camWorld.scroll.y + camWorld.viewMarginY + (c.y - camWorld.y) / camWorld.zoom
    };
  }

  function addImageFromKey(key:String, ?name:String):Void
  {
    if (!Assets.exists(Paths.image(key)))
    {
      notify('Image "$key" not found (images/$key.png in an enabled mod or the game).', 0xFFFF5C5C);
      return;
    }
    var v = viewCenter();
    var animated = Assets.exists(Paths.file('images/$key.xml'));
    // centre the new object in the view (frame size: the first Sparrow frame or the whole image)
    var w = 400.0, h = 300.0;
    var bmp = openfl.utils.Assets.exists(Paths.image(key)) ? openfl.utils.Assets.getBitmapData(Paths.image(key)) : null;
    if (bmp != null)
    {
      w = bmp.width;
      h = bmp.height;
    }
    if (animated)
    {
      try
      {
        var st = Xml.parse(Assets.getText(Paths.file('images/$key.xml'))).firstElement().elementsNamed('SubTexture').next();
        w = Std.parseFloat(st.get('frameWidth') ?? st.get('width'));
        h = Std.parseFloat(st.get('frameHeight') ?? st.get('height'));
      }
      catch (e:Dynamic) {}
    }
    var p:Dynamic = {name: name ?? Path.withoutDirectory(key), assetPath: key, position: [Math.round(v.x - w / 2) + 0.0, Math.round(v.y - h / 2) + 0.0], scale: [1.0, 1.0], scroll: [1.0, 1.0], alpha: 1.0, angle: 0.0};
    if (animated)
    {
      // a Sparrow sheet: one animation per prefix found in the XML
      p.animType = 'sparrow';
      p.animations = [for (pre in sparrowPrefixes(key)) {name: pre.trim().replace(' ', '_'), prefix: pre, frameRate: 24, looped: true, offsets: [0.0, 0.0]}];
      if ((p.animations : Array<Dynamic>).length > 0) p.startingAnimation = p.animations[0].name;
    }
    addProp(p);
  }

  static function sparrowPrefixes(key:String):Array<String>
  {
    var out:Array<String> = [];
    try
    {
      var x = Xml.parse(Assets.getText(Paths.file('images/$key.xml'))).firstElement();
      for (st in x.elementsNamed('SubTexture'))
      {
        var n = st.get('name');
        var pre = ~/\d+$/.replace(n, '');
        if (!out.contains(pre)) out.push(pre);
      }
    }
    catch (e:Dynamic)
      trace('[GOLDEN EDITOR] Could not read images/$key.xml: $e');
    return out;
  }

  /** Copy a PNG (and its Sparrow XML, if any) into the mod's images/stages/<stage>/ and add it. */
  function importImage():Void
  {
    #if sys
    FileUtil.browseForMultipleFiles('Import stage images (PNG; a Sparrow XML next to it makes it animated)', [FileUtil.FILE_FILTER_PNG], paths ->
    {
      for (src in paths)
      {
        var base = EditorFiles.safeId(Path.withoutExtension(Path.withoutDirectory(src)));
        var rel = 'stages/$stageId/$base';
        var dst = EditorFiles.modPath('images/$rel.png');
        var err = EditorFiles.saveBytes(dst, sys.io.File.getBytes(src));
        if (err != null)
        {
          notify(err, 0xFFFF5C5C);
          continue;
        }
        var xml = Path.withoutExtension(src) + '.xml';
        if (sys.FileSystem.exists(xml)) EditorFiles.saveText(EditorFiles.modPath('images/$rel.xml'), sys.io.File.getContent(xml));
        trace('[GOLDEN EDITOR] Stage Editor: imported $src -> images/$rel.png');
        pendingImports.push({key: rel, name: base});
      }
      // the new files must be visible to the asset system before they can be used
      releasePreview();
      EditorFiles.reloadGameContent();
      for (pi in pendingImports)
        addImageFromKey(pi.key, pi.name);
      pendingImports = [];
      rebuildPreview();
    }, () -> notify('Import cancelled.'));
    #end
  }

  var pendingImports:Array<{key:String, name:String}> = [];

  function addColorBox():Void
  {
    var v = viewCenter();
    var c = newColor.startsWith('#') ? newColor : '#' + newColor;
    addProp({name: 'box', assetPath: c, position: [Math.round(v.x - 200) + 0.0, Math.round(v.y - 100) + 0.0], scale: [400.0, 200.0], scroll: [1.0, 1.0], alpha: 1.0, angle: 0.0});
  }

  function deleteSelected():Void
  {
    var dels = selected.filter(k -> k.startsWith('p:'));
    if (dels.length == 0) return;
    for (k in dels)
    {
      props().remove(propByName(k.substr(2)));
      order.remove(k);
      Reflect.deleteField(meta.folders, k);
      (meta.hidden : Array<String>).remove(k);
      (meta.locked : Array<String>).remove(k);
    }
    selected = [];
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Stage Editor: deleted ${dels.length} object(s)');
  }

  function duplicateSelected():Void
  {
    var made:Array<String> = [];
    for (k in selected.filter(k -> k.startsWith('p:')))
    {
      var c:Dynamic = haxe.Json.parse(haxe.Json.stringify(propByName(k.substr(2))));
      c.name = uniqueName(c.name);
      c.position = [c.position[0] + 30.0, c.position[1] + 30.0];
      props().push(c);
      order.insert(order.indexOf(k) + 1, 'p:' + c.name);
      var f = folderOf(k);
      if (f != '') Reflect.setField(meta.folders, 'p:' + c.name, f);
      made.push('p:' + c.name);
    }
    if (made.length == 0) return;
    selected = made;
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Stage Editor: duplicated ${made.length} object(s)');
  }

  function copySelected():Void
  {
    var list = [for (k in selected.filter(k -> k.startsWith('p:'))) propByName(k.substr(2))];
    if (list.length == 0) return;
    clipboard = haxe.Json.stringify(list);
    notify('Copied ${list.length} object(s).');
  }

  function paste():Void
  {
    if (clipboard == null) return;
    var list:Array<Dynamic> = haxe.Json.parse(clipboard);
    var made:Array<String> = [];
    for (c in list)
    {
      c.name = uniqueName(c.name);
      c.position = [c.position[0] + 40.0, c.position[1] + 40.0];
      normProp(c);
      props().push(c);
      order.insert(Std.int(Math.max(0, order.indexOf('c:gf'))), 'p:' + c.name);
      made.push('p:' + c.name);
    }
    selected = made;
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Stage Editor: pasted ${made.length} object(s)');
  }

  function resetTransform(key:String):Void
  {
    var o = objOf(key);
    if (o == null) return;
    edit(() ->
    {
      if (key.startsWith('p:'))
      {
        if (!Std.string(o.assetPath).startsWith('#')) o.scale = [1.0, 1.0];
        o.angle = 0.0;
        o.alpha = 1.0;
        o.flipX = false;
        o.flipY = false;
      }
      else
      {
        o.scale = 1.0;
        o.angle = 0.0;
        o.alpha = 1.0;
      }
    });
  }

  // ---- properties (right) ------------------------------------------------------------------------

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    if (stageBox != null)
    {
      stageBox.refresh();
      tabBox.refresh();
      spriteBox.refresh();
    }
    inspector.clearRows();
    if (selected.length == 1)
    {
      var k = selected[0];
      if (k.startsWith('p:')) inspectProp(k) else inspectChar(k.substr(2));
    }
    else if (selected.length > 1)
    {
      inspector.addHeader('${selected.length} objects selected');
      inspector.addNote('Drag any of them to move them all. Shift+click adds/removes objects.');
      inspector.addButtons([{caption: 'Duplicate', fn: duplicateSelected}, {caption: 'Delete', fn: deleteSelected}]);
      var pf = (meta.folderList : Array<String>);
      inspector.addChoice('Move to folder', () -> ['(none)'].concat(pf), () -> '(none)', v -> edit(() ->
      {
        for (s in selected)
          if (v == '(none)') Reflect.deleteField(meta.folders, s) else Reflect.setField(meta.folders, s, v);
      }));
    }
    if (floatingUI())
    {
      if (selected.length == 0) inspector.addNote('Pick an object in the Sprite List (or click it in the stage) to edit it here.');
    }
    else
      inspectStage();
  }

  function inspectProp(k:String):Void
  {
    var p:Dynamic = objOf(k);
    if (p == null) return;
    var solid = Std.string(p.assetPath).startsWith('#');
    var sp = spriteOf(k);
    // ---- OBJECT: what most people change ----
    inspector.addHeader('Object: ${p.name}');
    inspector.addText('Name', () -> p.name, v ->
    {
      var nv = v.trim();
      if (nv == '' || nv == p.name) return;
      if (propByName(nv) != null)
      {
        notify('Another object is already called "$nv".', 0xFFFF5C5C);
        return;
      }
      edit(() ->
      {
        var nk = 'p:' + nv;
        order[order.indexOf(k)] = nk;
        var f = folderOf(k);
        Reflect.deleteField(meta.folders, k);
        if (f != '') Reflect.setField(meta.folders, nk, f);
        for (lst in [(meta.hidden : Array<String>), (meta.locked : Array<String>)])
          if (lst.remove(k)) lst.push(nk);
        p.name = nv;
        selected = [nk];
      });
    });
    inspector.addText(solid ? 'Colour (#RRGGBB)' : 'Image', () -> p.assetPath, v -> edit(() -> p.assetPath = v.trim()));
    inspector.addNumber('X', () -> p.position[0], v -> edit(() -> p.position[0] = v), 5);
    inspector.addNumber('Y', () -> p.position[1], v -> edit(() -> p.position[1] = v), 5);
    if (solid)
    {
      inspector.addNumber('Width', () -> p.scale[0], v -> edit(() -> p.scale[0] = Math.max(1, v)), 10, 1);
      inspector.addNumber('Height', () -> p.scale[1], v -> edit(() -> p.scale[1] = Math.max(1, v)), 10, 1);
    }
    else
    {
      if (sp == null) inspector.addNote('Image not found: check the path.', 0xFFFF5C5C);
      inspector.addNumber('Width (px)', () -> sp != null ? sp.width : 0.0, v -> if (sp != null && sp.frameWidth > 0) edit(() -> p.scale[0] = v / sp.frameWidth), 10);
      inspector.addNumber('Height (px)', () -> sp != null ? sp.height : 0.0, v -> if (sp != null && sp.frameHeight > 0) edit(() -> p.scale[1] = v / sp.frameHeight), 10);
    }
    inspector.addNumber('Rotation', () -> p.angle, v -> edit(() -> p.angle = v), 5);
    inspector.addNumber('Opacity', () -> p.alpha, v -> edit(() -> p.alpha = Math.max(0, Math.min(1, v))), 0.1, 0, 1);
    inspector.addToggle('Visible', () -> !isHidden(k), v -> edit(() -> setFlag(meta.hidden, k, !v)));
    inspector.addNote('Layer ${order.indexOf(k) + 1} of ${order.length} (1 = back)');
    inspector.addButtons([
      {caption: 'Bring forward', fn: () -> edit(() -> moveOrder(k, 1)), tooltip: 'Draw in front of the next object (PageUp)'},
      {caption: 'Send back', fn: () -> edit(() -> moveOrder(k, -1)), tooltip: 'Draw behind the previous object (PageDown)'}
    ]);
    inspector.addButtons([
      {caption: 'Duplicate', fn: duplicateSelected, tooltip: 'Ctrl+D'}, {caption: 'Delete', fn: deleteSelected, tooltip: 'Delete key'},
      {caption: 'Reset transform', fn: () -> resetTransform(k), tooltip: 'Scale 1, no rotation, full opacity, no flip'}
    ]);
    // ---- BACKGROUND MOVEMENT (parallax) ----
    inspector.addHeader('Background movement');
    inspector.addNote('How much it moves when the camera moves. Far things move less. Camera View shows it.');
    inspector.addButtons([for (pr in PARALLAX.slice(0, 3)) {caption: pr.name, fn: () -> edit(() -> p.scroll = [pr.v, pr.v]), tooltip: 'Scroll factor ${pr.v}'}]);
    inspector.addButtons([for (pr in PARALLAX.slice(3)) {caption: pr.name, fn: () -> edit(() -> p.scroll = [pr.v, pr.v]), tooltip: 'Scroll factor ${pr.v}'}]);
    // ---- ANIMATION ----
    if (!solid)
    {
      var anims:Array<Dynamic> = p.animations;
      inspector.addHeader('Animation', anims.length == 0);
      inspector.addChoice('Sheet type', () -> ['sparrow', 'packer'], () -> p.animType ?? 'sparrow', v -> edit(() -> p.animType = v));
      inspector.addNumber('Dance every (beats, 0 = never)', () -> num(p, 'danceEvery', 0), v -> edit(() -> p.danceEvery = Math.max(0, v)), 1, 0, 16);
      for (i in 0...anims.length)
      {
        var a:Dynamic = anims[i];
        var n = i + 1;
        inspector.addText('#$n Name', () -> a.name, v -> edit(() -> a.name = v.trim()));
        inspector.addText('#$n Prefix', () -> a.prefix ?? '', v -> edit(() -> a.prefix = v));
        inspector.addNumber('#$n Frame rate', () -> num(a, 'frameRate', 24), v -> edit(() -> a.frameRate = Std.int(Math.max(1, v))), 1, 1, 120);
        inspector.addToggle('#$n Loop', () -> a.looped == true, v -> edit(() -> a.looped = v));
        inspector.addNumber('#$n Offset X', () -> a.offsets[0], v -> edit(() -> a.offsets[0] = v), 1);
        inspector.addNumber('#$n Offset Y', () -> a.offsets[1], v -> edit(() -> a.offsets[1] = v), 1);
        inspector.addButtons([
          {caption: 'Play #$n', fn: () -> previewAnim(k, a.name)},
          {caption: 'Remove #$n', fn: () -> edit(() -> anims.remove(a))}
        ]);
      }
      if (anims.length > 0)
        inspector.addChoice('Starting animation', () -> ['(none)'].concat([for (a in anims) Std.string(a.name)]), () -> p.startingAnimation ?? '(none)',
          v -> edit(() -> p.startingAnimation = v == '(none)' ? null : v));
      inspector.addButtons([
        {
          caption: 'Add animation',
          fn: () -> edit(() -> anims.push({name: 'anim${anims.length + 1}', prefix: '', frameRate: 24, looped: true, offsets: [0.0, 0.0]})),
          tooltip: 'Animations need a Sparrow (PNG + XML) or Packer sheet; the prefix is the frame name without its number'
        }
      ]);
    }
    // ---- ADVANCED (folded) ----
    inspector.addHeader('Advanced', true);
    if (!solid)
    {
      inspector.addNumber('Scale X', () -> p.scale[0], v -> edit(() -> p.scale[0] = v), 0.05);
      inspector.addNumber('Scale Y', () -> p.scale[1], v -> edit(() -> p.scale[1] = v), 0.05);
    }
    inspector.addNumber('Scroll X', () -> p.scroll[0], v -> edit(() -> p.scroll[0] = v), 0.05);
    inspector.addNumber('Scroll Y', () -> p.scroll[1], v -> edit(() -> p.scroll[1] = v), 0.05);
    inspector.addToggle('Smooth (antialiasing)', () -> p.isPixel != true, v -> edit(() -> p.isPixel = !v));
    inspector.addChoice('Blend', () -> BLENDS.map(b -> b == '' ? 'normal' : b), () -> (p.blend ?? '') == '' ? 'normal' : p.blend, v -> edit(() -> p.blend = v == 'normal' ? '' : v));
    inspector.addToggle('Flip X', () -> p.flipX == true, v -> edit(() -> p.flipX = v));
    inspector.addToggle('Flip Y', () -> p.flipY == true, v -> edit(() -> p.flipY = v));
    if (!solid) inspector.addText('Tint (#RRGGBB)', () -> p.color ?? '#FFFFFF', v -> edit(() -> p.color = v.trim()));
    inspector.addToggle('Locked (no mouse)', () -> isLocked(k), v -> edit(() -> setFlag(meta.locked, k, v)));
    inspector.addChoice('Folder', () -> ['(none)'].concat(meta.folderList), () -> folderOf(k) == '' ? '(none)' : folderOf(k), v -> edit(() ->
    {
      if (v == '(none)') Reflect.deleteField(meta.folders, k) else Reflect.setField(meta.folders, k, v);
    }));
  }

  function previewAnim(k:String, name:String):Void
  {
    var sp = spriteOf(k);
    if (sp == null || !Std.isOfType(sp, funkin.play.stage.Bopper))
    {
      notify('Save the animation first (it must be valid for the sheet).', 0xFFFFB347);
      return;
    }
    playAnim.set(k, name);
    cast(sp, funkin.play.stage.Bopper).playAnimation(name, true);
    trace('[GOLDEN EDITOR] Stage Editor: playing animation "$name" on ${labelOf(k)}');
  }

  function setFlag(list:Array<String>, k:String, on:Bool):Void
  {
    list.remove(k);
    if (on) list.push(k);
  }

  function inspectChar(c:String):Void
  {
    var d:Dynamic = Reflect.field(raw.characters, c);
    var k = 'c:$c';
    inspector.addHeader('Character: ${CHAR_LABEL.get(c)}');
    inspector.addChoice('Preview character', () -> CharacterDataParser.listCharacterIds(), () -> Reflect.field(meta.preview, c) ?? c,
      v -> edit(() -> Reflect.setField(meta.preview, c, v)));
    inspector.addNote('Only for the preview: songs choose the real characters.');
    inspector.addNumber('X (feet)', () -> d.position[0], v -> edit(() -> d.position[0] = v), 5);
    inspector.addNumber('Y (feet)', () -> d.position[1], v -> edit(() -> d.position[1] = v), 5);
    inspector.addNumber('Scale', () -> d.scale, v -> edit(() -> d.scale = Math.max(0.05, v)), 0.05, 0.05, 10);
    inspector.addNumber('Opacity', () -> d.alpha, v -> edit(() -> d.alpha = Math.max(0, Math.min(1, v))), 0.1, 0, 1);
    inspector.addNumber('Rotation', () -> d.angle, v -> edit(() -> d.angle = v), 5);
    inspector.addToggle('Visible in editor', () -> !isHidden(k), v -> edit(() -> setFlag(meta.hidden, k, !v)));
    inspector.addButtons([
      {caption: 'Bring forward', fn: () -> edit(() -> moveOrder(k, 1))}, {caption: 'Send back', fn: () -> edit(() -> moveOrder(k, -1))}
    ]);
    inspector.addButtons([
      {
        caption: 'Reset position',
        fn: () -> edit(() -> d.position = c == 'bf' ? [989.5, 885.0] : (c == 'dad' ? [335.0, 885.0] : [751.5, 787.0])),
        tooltip: 'Back to FNF\'s standard spot'
      }
    ]);
    inspector.addHeader('Camera on ${CHAR_LABEL.get(c)}');
    inspector.addNumber('Camera X offset', () -> d.cameraOffsets[0], v -> edit(() -> d.cameraOffsets[0] = v), 10);
    inspector.addNumber('Camera Y offset', () -> d.cameraOffsets[1], v -> edit(() -> d.cameraOffsets[1] = v), 10);
    inspector.addButtons([{
      caption: 'Preview camera',
      fn: () ->
      {
        cameraTarget = c;
        setCameraView(true);
      }
    }]);
    inspector.addHeader('Advanced', true);
    inspector.addNumber('Scroll X', () -> d.scroll[0], v -> edit(() -> d.scroll[0] = v), 0.05);
    inspector.addNumber('Scroll Y', () -> d.scroll[1], v -> edit(() -> d.scroll[1] = v), 0.05);
  }

  function inspectStage():Void
  {
    inspector.addHeader('Stage: $stageId');
    inspector.addText('Display name', () -> raw.name ?? '', v -> edit(() -> raw.name = v));
    inspector.addNumber('Default camera zoom', () -> num(raw, 'cameraZoom', 1.0), v -> edit(() -> raw.cameraZoom = Math.max(0.05, v)), 0.05, 0.05, 5);
    inspector.addNote('Camera follow and bounds are controlled by songs/events in FNF; the stage sets the zoom and the per-character camera offsets.');
    inspector.addHeader('Add objects');
    inspector.addButtons([{caption: 'Import images...', fn: importImage, tooltip: 'PNG files (with a Sparrow XML next to them = animated); copied into the mod'}]);
    inspector.addText('Existing image key', () -> existingKey, v -> existingKey = v.trim());
    inspector.addButtons([{caption: 'Add existing image', fn: () -> addImageFromKey(existingKey), tooltip: 'An image already in the game or a mod, e.g. stageback'}]);
    inspector.addText('Box colour', () -> newColor, v -> newColor = v.trim());
    inspector.addButtons([{caption: 'Add colour box', fn: addColorBox, tooltip: 'A solid rectangle (sky, floor...)'}]);
    inspector.addText('New folder name', () -> newFolder, v -> newFolder = v.trim());
    inspector.addButtons([{
      caption: 'Create folder',
      fn: () ->
      {
        if (newFolder == '' || (meta.folderList : Array<String>).contains(newFolder)) return;
        var nf = newFolder;
        edit(() -> (meta.folderList : Array<String>).push(nf));
        trace('[GOLDEN EDITOR] Stage Editor: folder "$nf" created');
        newFolder = '';
      }
    }]);
    inspector.addHeader('File');
    inspector.addChoice('Load stage', () -> StageRegistry.instance.listEntryIds(), () -> stageId, v -> confirmDiscard(() ->
    {
      loadStage(v);
      resetHistory();
    }));
    inspector.addText('Save as (stage id)', () -> saveAsId, v -> saveAsId = EditorFiles.safeId(v));
    inspector.addButtons([{
      caption: 'Save As',
      fn: () ->
      {
        if (saveAsId == '') return;
        stageId = saveAsId;
        saveAsId = '';
        doSave();
        inspectorDirty = true;
      },
      tooltip: 'Save a copy under a new id (data/stages/<id>.json)'
    }]);
    inspector.addNote('Saved into mods/<mod>/data/stages/$stageId.json (FNF stage format).\nShortcuts: Delete, Ctrl+D duplicate, Ctrl+C/V, arrows nudge (Shift = 10), PageUp/PageDown layer, H hide/show, L lock, G grid, N snap, C camera view, Home reset view.');
  }

  // ---- mouse + gizmos ----------------------------------------------------------------------------

  /** Mouse position in the screen space of a sprite with its scroll factor (props can have parallax). */
  function hit(s:FlxSprite, mx:Float, my:Float):Bool
  {
    var sx = s.x + camWorld.scroll.x * (1 - s.scrollFactor.x), sy = s.y + camWorld.scroll.y * (1 - s.scrollFactor.y);
    return mx >= sx && mx <= sx + s.width && my >= sy && my <= sy + s.height;
  }

  /** On-screen (world-with-parallax) rectangle of a sprite. */
  function rectOf(s:FlxSprite):{x:Float, y:Float, w:Float, h:Float}
    return {x: s.x + camWorld.scroll.x * (1 - s.scrollFactor.x), y: s.y + camWorld.scroll.y * (1 - s.scrollFactor.y), w: s.width, h: s.height};

  function topAt(mx:Float, my:Float):Null<String>
  {
    var i = order.length - 1;
    while (i >= 0)
    {
      var k = order[i--];
      if (isHidden(k) || isLocked(k)) continue;
      var s = spriteOf(k);
      if (s != null && s.visible && hit(s, mx, my)) return k;
    }
    return null;
  }

  function startValues():Map<String, Dynamic>
  {
    var m:Map<String, Dynamic> = [];
    for (k in selected)
    {
      var o = objOf(k);
      if (o == null) continue;
      m.set(k, {
        x: o.position[0],
        y: o.position[1],
        sx: Std.isOfType(o.scale, Array) ? o.scale[0] : o.scale,
        sy: Std.isOfType(o.scale, Array) ? o.scale[1] : o.scale,
        a: num(o, 'angle', 0)
      });
    }
    return m;
  }

  function mouseEditing():Void
  {
    if (subState != null || raw == null) return;
    var m = worldMouse();
    var mx = m.x, my = m.y;
    m.put();
    var hs = 9 / camWorld.zoom;
    var single = selected.length == 1 ? spriteOf(selected[0]) : null;
    if (FlxG.mouse.justPressed && mouseInWorkspace() && !FlxG.keys.pressed.SPACE)
    {
      var r = single != null ? rectOf(single) : null;
      if (r != null && !isLocked(selected[0]) && Math.abs(mx - (r.x + r.w)) <= hs && Math.abs(my - (r.y + r.h)) <= hs)
        drag = {mode: 'scale', mx: mx, my: my, start: startValues(), cx: r.x + r.w / 2, cy: r.y + r.h / 2, d0: Math.max(4, Math.sqrt(r.w * r.w + r.h * r.h) / 2), a0: 0};
      else if (r != null && !isLocked(selected[0]) && selected[0].startsWith('p:') && Math.abs(mx - (r.x + r.w / 2)) <= hs && Math.abs(my - (r.y - 30 / camWorld.zoom)) <= hs)
        drag = {mode: 'rotate', mx: mx, my: my, start: startValues(), cx: r.x + r.w / 2, cy: r.y + r.h / 2, d0: 1, a0: Math.atan2(my - (r.y + r.h / 2), mx - (r.x + r.w / 2))};
      else
      {
        // a click inside an already selected object drags it, even when something is drawn over it
        var k:Null<String> = null;
        if (!FlxG.keys.pressed.SHIFT) for (sk in selected)
        {
          var ss = spriteOf(sk);
          if (ss != null && !isLocked(sk) && hit(ss, mx, my)) k = sk;
        }
        if (k == null) k = topAt(mx, my);
        if (FlxG.keys.pressed.SHIFT && k != null)
        {
          if (selected.contains(k)) selected.remove(k) else selected.push(k);
          inspectorDirty = true;
          trace('[GOLDEN EDITOR] Stage Editor: ${selected.length} selected');
        }
        else if (k != null && !selected.contains(k)) selectOnly(k);
        else if (k == null)
        {
          if (selected.length > 0) selectOnly(null);
        }
        if (k != null && selected.contains(k)) drag = {mode: 'move', mx: mx, my: my, start: startValues(), cx: 0, cy: 0, d0: 1, a0: 0};
      }
    }
    if (drag != null && FlxG.mouse.pressed)
    {
      for (k => st in drag.start)
      {
        var o = objOf(k);
        var s = spriteOf(k);
        switch (drag.mode)
        {
          case 'move':
            var nx:Float = st.x + (mx - drag.mx), ny:Float = st.y + (my - drag.my);
            if (snapGrid)
            {
              nx = Math.round(nx / gridSize) * gridSize;
              ny = Math.round(ny / gridSize) * gridSize;
            }
            o.position = [Math.round(nx) + 0.0, Math.round(ny) + 0.0];
            if (s != null)
            {
              // characters are placed by their feet (position - origin), props by their top-left corner
              var isChar = k.startsWith('c:');
              s.x = o.position[0] - (isChar ? cast(s, BaseCharacter).characterOrigin.x : 0);
              s.y = o.position[1] - (isChar ? cast(s, BaseCharacter).characterOrigin.y : 0);
            }
          case 'scale':
            var d = Math.sqrt((mx - drag.cx) * (mx - drag.cx) + (my - drag.cy) * (my - drag.cy));
            var f = Math.max(0.02, d / drag.d0);
            if (k.startsWith('c:')) o.scale = Math.round(st.sx * f * 100) / 100 + 0.0;
            else o.scale = [Math.round(st.sx * f * 1000) / 1000 + 0.0, Math.round(st.sy * f * 1000) / 1000 + 0.0];
            if (s != null && !k.startsWith('c:') && !Std.string(o.assetPath).startsWith('#'))
            {
              s.scale.set(o.scale[0], o.scale[1]);
              s.updateHitbox();
            }
          case 'rotate':
            var a = Math.atan2(my - drag.cy, mx - drag.cx);
            var deg:Float = st.a + (a - drag.a0) * 180 / Math.PI;
            if (FlxG.keys.pressed.SHIFT) deg = Math.round(deg / 15) * 15;
            o.angle = Math.round(deg * 10) / 10 + 0.0;
            if (s != null) s.angle = o.angle;
        }
      }
    }
    if (drag != null && !FlxG.mouse.pressed)
    {
      var d = drag;
      drag = null;
      var moved = false;
      for (k => st in d.start)
      {
        var o = objOf(k);
        var sx:Float = Std.isOfType(o.scale, Array) ? o.scale[0] : o.scale;
        if (o.position[0] != st.x || o.position[1] != st.y || sx != st.sx || num(o, 'angle', 0) != st.a) moved = true;
      }
      if (moved)
      {
        var k0 = selected[0];
        var o0 = objOf(k0);
        trace('[GOLDEN EDITOR] Stage Editor: ${d.mode == "move" ? "moved" : (d.mode == "scale" ? "scaled" : "rotated")} ${selected.length} object(s); ${labelOf(k0)} at ${o0.position[0]}, ${o0.position[1]} scale ${Std.isOfType(o0.scale, Array) ? o0.scale[0] : o0.scale} angle ${num(o0, 'angle', 0)}');
        changed();
        inspectorDirty = true;
      }
    }
  }

  function line(x:Float, y:Float, w:Float, h:Float, c:FlxColor):Void
  {
    var s:FlxSprite;
    if (lineUsed < lines.length) s = lines[lineUsed];
    else
    {
      s = new FlxSprite().makeGraphic(1, 1, 0xFFFFFFFF);
      s.origin.set(0, 0);
      lines.push(s);
      overlay.add(s);
    }
    lineUsed++;
    s.visible = true;
    s.setPosition(x, y);
    s.scale.set(Math.max(1, w), Math.max(1, h));
    s.color = c;
    s.alpha = c.alphaFloat;
  }

  function drawOverlay():Void
  {
    lineUsed = 0;
    var t = 1.5 / camWorld.zoom;
    if (showGrid)
    {
      var x0 = camWorld.scroll.x + camWorld.viewMarginX, y0 = camWorld.scroll.y + camWorld.viewMarginY;
      var vw = camWorld.width / camWorld.zoom, vh = camWorld.height / camWorld.zoom;
      var step = gridSize;
      while (vw / step > 80)
        step *= 2;
      var gx = Math.floor(x0 / step) * step;
      while (gx < x0 + vw)
      {
        line(gx, y0, t * 0.7, vh, gx == 0 ? 0x99FFC83D : 0x33FFFFFF);
        gx += step;
      }
      var gy = Math.floor(y0 / step) * step;
      while (gy < y0 + vh)
      {
        line(x0, gy, vw, t * 0.7, gy == 0 ? 0x99FFC83D : 0x33FFFFFF);
        gy += step;
      }
    }
    // gameplay camera frame
    if (cameraView)
    {
      var c:BaseCharacter = cast spriteOf('c:$cameraTarget');
      if (c != null)
      {
        var z = num(raw, 'cameraZoom', 1.0);
        var w = FlxG.width / z, h = FlxG.height / z;
        var fx = c.cameraFocusPoint.x - w / 2, fy = c.cameraFocusPoint.y - h / 2;
        for (r in [[fx, fy, w, t * 2], [fx, fy + h, w, t * 2], [fx, fy, t * 2, h], [fx + w, fy, t * 2, h]])
          line(r[0], r[1], r[2], r[3], 0xFF5CC8FF);
      }
    }
    for (k in selected)
    {
      var s = spriteOf(k);
      if (s == null) continue;
      var r = rectOf(s);
      var col:FlxColor = isLocked(k) ? 0xFFFF7A5C : 0xFFFFC83D;
      line(r.x, r.y, r.w, t, col);
      line(r.x, r.y + r.h - t, r.w, t, col);
      line(r.x, r.y, t, r.h, col);
      line(r.x + r.w - t, r.y, t, r.h, col);
      if (selected.length == 1 && !isLocked(k))
      {
        var hs = 7 / camWorld.zoom;
        line(r.x + r.w - hs, r.y + r.h - hs, hs * 2, hs * 2, 0xFFFFC83D); // scale handle
        if (k.startsWith('p:'))
        {
          line(r.x + r.w / 2 - t / 2, r.y - 30 / camWorld.zoom, t, 30 / camWorld.zoom, 0xFF5CC8FF);
          line(r.x + r.w / 2 - hs, r.y - 30 / camWorld.zoom - hs, hs * 2, hs * 2, 0xFF5CC8FF); // rotate handle
        }
        var hp = worldToScreen(r.x + r.w, r.y + r.h);
        var rp = worldToScreen(r.x + r.w / 2, r.y - 30 / camWorld.zoom);
        var cp = worldToScreen(r.x + r.w / 2, r.y + r.h / 2);
        var key = '${Math.round(hp.x)},${Math.round(hp.y)},${Math.round(rp.x)},${Math.round(cp.y)}';
        if (key != lastGizmoLog)
        {
          lastGizmoLog = key;
          EditorUI.mapLog('stage:scale', hp.x - 1, hp.y - 1, 2, 2);
          EditorUI.mapLog('stage:rotate', rp.x - 1, rp.y - 1, 2, 2);
          EditorUI.mapLog('stage:center', cp.x - 1, cp.y - 1, 2, 2);
        }
      }
    }
    for (i in lineUsed...lines.length)
      lines[i].visible = false;
  }

  var lastGizmoLog:String = '';

  function updateBar():Void
  {
    if (selected.length == 0)
    {
      barText.text = 'Stage "$stageId": ${props().length} objects. Click an object to select it; Shift+click for more. Wheel = zoom, right drag = pan.';
      return;
    }
    var k = selected[0];
    var o = objOf(k);
    var s = spriteOf(k);
    if (o == null) return;
    var sc = Std.isOfType(o.scale, Array) ? '${o.scale[0]} x ${o.scale[1]}' : '${o.scale}';
    barText.text = '${labelOf(k)}${selected.length > 1 ? " (+" + (selected.length - 1) + ")" : ""}   X ${o.position[0]}  Y ${o.position[1]}'
      + (s != null ? '   ${Math.round(s.width)} x ${Math.round(s.height)} px' : '') + '   scale $sc   angle ${num(o, 'angle', 0)}';
  }

  override function editorKeys():Void
  {
    var ctrl = FlxG.keys.pressed.CONTROL;
    if (FlxG.keys.justPressed.DELETE) deleteSelected();
    if (ctrl && FlxG.keys.justPressed.D) duplicateSelected();
    if (ctrl && FlxG.keys.justPressed.C) copySelected();
    if (ctrl && FlxG.keys.justPressed.V) paste();
    if (!ctrl && FlxG.keys.justPressed.G) showGrid = !showGrid;
    if (!ctrl && FlxG.keys.justPressed.N) snapGrid = !snapGrid;
    if (!ctrl && FlxG.keys.justPressed.C) setCameraView(!cameraView);
    if (!ctrl && FlxG.keys.justPressed.H && selected.length > 0) edit(() -> for (k in selected)
      setFlag(meta.hidden, k, !isHidden(k)));
    if (!ctrl && FlxG.keys.justPressed.L && selected.length > 0) edit(() -> for (k in selected)
      setFlag(meta.locked, k, !isLocked(k)));
    if (FlxG.keys.justPressed.HOME) resetView();
    if (selected.length > 0)
    {
      var step = FlxG.keys.pressed.SHIFT ? 10.0 : 1.0;
      var dx = 0.0, dy = 0.0;
      if (FlxG.keys.justPressed.LEFT) dx = -step;
      if (FlxG.keys.justPressed.RIGHT) dx = step;
      if (FlxG.keys.justPressed.UP) dy = -step;
      if (FlxG.keys.justPressed.DOWN) dy = step;
      if (dx != 0 || dy != 0) edit(() -> for (k in selected)
      {
        var o = objOf(k);
        if (o != null && !isLocked(k)) o.position = [o.position[0] + dx, o.position[1] + dy];
      });
      if (selected.length == 1 && FlxG.keys.justPressed.PAGEUP) edit(() -> moveOrder(selected[0], 1));
      if (selected.length == 1 && FlxG.keys.justPressed.PAGEDOWN) edit(() -> moveOrder(selected[0], -1));
    }
  }

  // ---- test in gameplay --------------------------------------------------------------------------

  function testStage():Void
  {
    doSave();
    if (dirty) return; // save failed (message shown)
    keepId = stageId;
    golden.GoldenPlayOverrides.stage = stageId;
    golden.studio.GoldenStudio.editorReturn = () -> FlxG.switchState(() -> new StageEditorState());
    var err = golden.studio.GoldenStudio.playSong('bopeebo', 'normal');
    if (err != null)
    {
      golden.GoldenPlayOverrides.clear();
      notify(err, 0xFFFF5C5C);
      keepId = null;
    }
    else
    {
      releasePreview();
      leaving = true;
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;
    if (armed) mouseEditing();
    drawOverlay();
    updateBar();
    if (inspectorDirty) rebuildInspector();
    if (spriteBox != null) updatePsychStage();
  }

  override function create():Void
  {
    super.create();
    add(overlay);
    golden.GoldenPlayOverrides.clear();
  }

  override function destroy():Void
  {
    releasePreview();
    super.destroy();
  }
}
