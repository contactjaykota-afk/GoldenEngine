package golden.editor;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.play.character.BaseCharacter;
import funkin.play.components.HealthIcon;
import funkin.data.stage.StageRegistry;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextFormat;
import flixel.text.FlxText.FlxTextFormatMarkerPair;
import funkin.util.FileUtil;
import haxe.io.Path;
import golden.editor.EditorUI;

using StringTools;

/**
 * Golden Engine — Character Editor. Opens any character the game knows (base game, mods, Animation
 * Studio exports) and edits its FNF character JSON without hand-editing: animations (prefix, frame rate,
 * loop, indices, per-animation offsets with arrow keys), position offsets, camera offsets, scale, flip, sing
 * time, health icon, pixel mode, and a health bar colour (Golden: data/golden/healthcolors.json, applied by
 * PlayState). The preview is the real game character on a real FNF stage with the edits applied live; Save
 * writes a copy into the target mod (data/characters/<id>.json), so the original stays untouched.
 *
 * Layout (user direction 2026-11-30, after Psych Engine's Character Editor): the stage fills the window;
 * the animation offset list is top-left, the current animation's name top-centre, a small grey "Settings"
 * box top-right with an "Animations | Character" box under it, the health icon and bar bottom-left and the
 * key list bottom-right. The boxes can be dragged by their tabs and folded with `_`.
 */
class CharacterEditorState extends GoldenEditorState
{
  static var colorCache:Null<Dynamic> = null;

  /** Health bar colour for a character (or the default). */
  public static function healthColor(charId:Null<String>, def:FlxColor):FlxColor
  {
    if (charId == null) return def;
    if (colorCache == null)
    {
      colorCache = {};
      var p = Paths.json('golden/healthcolors');
      if (Assets.exists(p))
      {
        try
          colorCache = haxe.Json.parse(Assets.getText(p))
        catch (e:Dynamic)
          trace('[GOLDEN] Invalid $p: $e');
      }
    }
    var v:Dynamic = Reflect.field(colorCache, charId);
    if (v == null) return def;
    var c = FlxColor.fromString(Std.string(v));
    if (c != null) trace('[GOLDEN] Health colour for $charId: $v');
    return c ?? def;
  }

  public static function clearColors():Void
    colorCache = null;

  var charId:String = 'bf';
  var data:Dynamic;
  var healthCol:String = '';
  var char:Null<BaseCharacter> = null;
  var anim:String = 'idle';
  var boxesDirty:Bool = true;
  var marker:FlxSprite;
  var ground:FlxSprite;

  // Psych-style overlays (screen space, UI camera)
  var stage:Null<funkin.play.stage.Stage> = null;
  var stageId:String = 'mainStage';
  var showStage:Bool = true;
  var animList:FlxText;
  var animTitle:FlxText;
  var hint:FlxText;
  var barBg:FlxSprite;
  var barFill:FlxSprite;
  var icon:Null<HealthIcon> = null;
  var newCharId:String = '';
  var saveAsId:String = '';
  var dragChar:Null<{mx:Float, my:Float, ox:Float, oy:Float}> = null;

  // floating boxes
  var settingsBox:PsychBox;
  var charBox:PsychBox;
  var pixelButton:EButton;
  var statusLabel:FlxText;

  /** Preview as the player (BF's side, flipped like PlayState does) or as the opponent (Dad's side). */
  var playable:Bool = true;

  /** Psych's "animation ghost": a see-through copy of the character frozen in another animation. */
  var ghost:Null<BaseCharacter> = null;
  var ghostAnim:String = NO_GHOST;

  static inline var NO_GHOST:String = '(none)';

  // the animation being edited (Psych: the fields are applied with Add/Update)
  var bufName:String = '';
  var bufPrefix:String = '';
  var bufFps:Float = 24;
  var bufLoop:Bool = false;
  var bufIndices:String = '';

  public function new()
    super('Character Editor');

  // (the Character Editor draws its own key list over the preview, Psych-style)
  override function showShortcutHelp():Bool
    return false;

  override function floatingUI():Bool
    return true;

  // (Save, mod and exits are in the Settings box's File tab)
  override function floatTools():Bool
    return false;

  override function buildEditor():Void
  {
    leftW = 0;
    rightW = 0;
    ground = EditorUI.rect(-1000, 0, 2000, 2, 0xFF6A5F80);
    add(ground);
    marker = EditorUI.rect(0, 0, 12, 12, 0xFFFF5C8A);
    marker.scrollFactor.set(1, 1);

    // overlays drawn over the preview (UI camera)
    animList = ui(new FlxText(10, 10, 420, '', 16));
    animList.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);
    animList.borderSize = 2;
    animTitle = ui(new FlxText(0, 10, FlxG.width, '', 32));
    animTitle.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, CENTER, OUTLINE, 0xFF000000);
    animTitle.borderSize = 3;
    hint = ui(new FlxText(FlxG.width - 430, 0, 420, '', 14));
    hint.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, RIGHT, OUTLINE, 0xFF000000);
    hint.borderSize = 2;
    hint.text = [
      'E/Q - Camera Zoom In/Out',
      'JKLI - Move Camera',
      'W/S - Previous/Next Animation',
      'Space - Play Animation',
      'Arrow Keys - Move Character Offset',
      'Z - Reset Current Offset',
      'Hold Shift to Move 10x faster',
      'Drag - Move Character   Right-drag - Pan',
      'Ctrl+S - Save   Ctrl+Z/Y - Undo/Redo   Esc - Exit'
    ].join('\n');
    hint.y = FlxG.height - 10 - hint.height;
    EditorUI.mapLog('shortcuts', hint.x, hint.y, hint.width, hint.height);
    barBg = ui(new FlxSprite(78, FlxG.height - 52).makeGraphic(404, 20, 0xFF000000));
    barFill = ui(new FlxSprite(82, FlxG.height - 48).makeGraphic(396, 12, 0xFFFFFFFF));

    loadChar(keepId ?? 'bf'); // first: the boxes read the character data while they are built
    keepId = null;
    buildBoxes();
  }

  // ---- the floating boxes ------------------------------------------------------------------------

  function buildBoxes():Void
  {
    settingsBox = ui(new PsychBox('settings', FlxG.width - 274, 10, 262, 156, ['Settings', 'File']));
    var s = settingsBox;
    // Settings (as in Psych)
    s.label('Settings', 10, 6, 'Character:');
    s.dropdown('Settings', 10, 22, 122, () -> characterIds(), () -> charId, v -> confirmDiscard(() -> loadChar(v)), 'Character');
    s.button('Settings', 140, 20, 112, 'Reload Char', () -> confirmDiscard(() -> loadChar(charId)), 'Load the character file again (drops unsaved edits)');
    s.button('Settings', 140, 46, 112, 'Load Template', loadTemplate, 'Replace the animations with the FNF template (idle + 4 sing poses) for this sprite sheet (Ctrl+Z undoes)',
      0xFFE03A3A);
    s.check('Settings', 10, 74, 'Playable Character', () -> playable, v -> setPlayable(v));
    s.button('Settings', 10, 100, 122, 'Test Play', testPlay, 'Save, then play Bopeebo with this character (playable: as the player, otherwise as the opponent; F9 returns)');
    s.button('Settings', 140, 100, 112, 'Save', doSave, 'Save into the target mod (Ctrl+S)');
    s.liveLabel('Settings', 10, 126, 244, () -> 'Saving into: ' + (EditorFiles.target() ?? '(no mod)'), 0xFFE6E6E6);
    statusLabel = s.liveLabel('Settings', 10, 140, 244, () -> '', 0xFFE6E6E6);
    // File: new / save as / mod / leave
    s.label('File', 10, 6, 'New character id:');
    s.field('File', 10, 22, 112, () -> newCharId, v -> newCharId = v.trim(), 'New character id');
    s.button('File', 130, 20, 110, 'From Sheet...', () -> confirmDiscard(newFromSheet), 'Make a character from a Sparrow sprite sheet (PNG + XML): files are copied into the mod');
    s.label('File', 10, 46, 'Save as id:');
    s.field('File', 10, 62, 112, () -> saveAsId, v -> saveAsId = EditorFiles.safeId(v), 'Save as id');
    s.button('File', 130, 60, 110, 'Save As', saveAs, 'Save a copy of this character under the new id');
    s.button('File', 10, 90, 112, 'Change Mod', cycleTarget, 'Mod the editor saves into (click to cycle)');
    s.check('File', 130, 92, 'Stage BG', () -> showStage, v ->
    {
      showStage = v;
      if (v) buildStageBg() else releaseStageBg();
      rebuildPreview();
    });
    s.button('File', 10, 116, 112, 'Anim Studio', openAnimationStudio, 'Edit this character\'s parts and animations in the Animation Studio');
    s.button('File', 130, 116, 54, 'Editors', () ->
    {
      exitTarget = 'hub';
      leave();
    }, 'Back to the Editors list');
    s.button('File', 188, 116, 52, 'Menu', () ->
    {
      exitTarget = 'menu';
      leave();
    }, 'Back to the main menu (Esc)');

    pixelButton = ui(new EButton(settingsBox.x - 92, 10, 84, 20, 'Pixel BG', togglePixelStage, 'Switch the background between the Main Stage and the pixel School'));

    charBox = ui(new PsychBox('character', FlxG.width - 376, settingsBox.y + PsychBox.TAB_H + 156 + 12, 364, 250, ['Animations', 'Character']));
    var c = charBox;
    c.onTab = t -> trace('[GOLDEN EDITOR] Character Editor: tab "$t"');
    // Animations
    c.label('Animations', 15, 6, 'Animations:');
    c.dropdown('Animations', 15, 22, 152, () -> animNames(), () -> anim, v -> selectAnim(v), 'Animations');
    c.label('Animations', 185, 6, 'Animation Ghost:');
    c.dropdown('Animations', 185, 22, 152, () -> [NO_GHOST].concat(animNames()), () -> ghostAnim, v ->
    {
      ghostAnim = v;
      refreshGhost();
    }, 'Animation Ghost');
    c.label('Animations', 15, 48, 'Animation name:');
    c.field('Animations', 15, 64, 152, () -> bufName, v -> bufName = v.trim(), 'Animation name');
    c.label('Animations', 185, 48, 'Framerate:');
    c.stepper('Animations', 185, 64, 40, () -> bufFps, v -> bufFps = Math.round(v), 1, 1, 120, 'Framerate');
    c.label('Animations', 15, 90, 'Animation on .XML/.TXT file:');
    c.field('Animations', 15, 106, 134, () -> bufPrefix, v -> bufPrefix = v, 'Animation prefix');
    c.dropdown('Animations', 151, 106, 16, () ->
    {
      var p = sheetPrefixes();
      return p.length > 0 ? p : ['(no Sparrow XML)'];
    }, () -> bufPrefix, v ->
    {
      if (v.startsWith('(')) return;
      bufPrefix = v;
      if (bufName == '' || !animNames().contains(bufName)) bufName = guessAnimName(v) ?? bufName;
    }, 'Prefix list');
    c.check('Animations', 185, 106, 'Should it Loop?', () -> bufLoop, v -> bufLoop = v);
    c.label('Animations', 15, 132, 'ADVANCED - Animation Indices:');
    c.field('Animations', 15, 148, 322, () -> bufIndices, v -> bufIndices = v, 'Animation indices');
    c.label('Animations', 15, 174, 'Offset X / Y:');
    c.stepper('Animations', 15, 190, 40, () -> animOffset(0), v -> setAnimOffset(0, v), 1, null, null, 'Offset X');
    c.stepper('Animations', 95, 190, 40, () -> animOffset(1), v -> setAnimOffset(1, v), 1, null, null, 'Offset Y');
    c.button('Animations', 185, 188, 88, 'Add/Update', addOrUpdateAnimation, 'Add the animation from the fields above, or update the one with that name');
    c.button('Animations', 277, 188, 70, 'Remove', removeAnimation, 'Remove the selected animation');
    c.label('Animations', 15, 222, 'Arrows move the offset. Add/Update applies.', 0xFFD0D0D0);

    // Character
    c.label('Character', 15, 6, 'Image file name:');
    c.field('Character', 15, 22, 200, () -> data.assetPath ?? '', v -> edit(() -> data.assetPath = v.trim()), 'Image file');
    c.button('Character', 228, 20, 120, 'Reload Image', () ->
    {
      reloadCharacter();
      trace('[GOLDEN EDITOR] Character Editor: image reloaded (${data.assetPath})');
    }, 'Rebuild the character from the image file (images/<path>.png + .xml)');
    c.label('Character', 15, 48, 'Health icon:');
    c.field('Character', 15, 64, 82, () -> data.healthIcon?.id ?? charId, v -> edit(() ->
    {
      data.healthIcon = {id: v.trim()};
      refreshIcon();
    }), 'Health icon');
    c.label('Character', 110, 48, 'Name:');
    c.field('Character', 110, 64, 105, () -> data.name ?? '', v -> edit(() -> data.name = v), 'Name');
    c.label('Character', 228, 48, 'Health colour:');
    c.field('Character', 228, 64, 120, () -> healthCol, v -> edit(() -> healthCol = v.trim()), 'Health colour');
    c.label('Character', 15, 90, 'Sing Animation length:');
    c.stepper('Character', 15, 106, 30, () -> data.singTime ?? 8.0, v -> edit(() -> data.singTime = v), 1, 1, 64, 'Sing time');
    c.check('Character', 88, 106, 'Flip X', () -> data.flipX == true, v -> edit(() -> data.flipX = v));
    c.label('Character', 228, 90, 'Character X/Y:');
    c.stepper('Character', 228, 106, 30, () -> data.offsets[0], v -> edit(() -> data.offsets[0] = v), 5, null, null, 'Offset X');
    c.stepper('Character', 296, 106, 30, () -> data.offsets[1], v -> edit(() -> data.offsets[1] = v), 5, null, null, 'Offset Y');
    c.label('Character', 15, 130, 'Scale:');
    c.stepper('Character', 15, 146, 30, () -> data.scale, v -> edit(() -> data.scale = v), 0.05, 0.05, 20, 'Scale');
    c.check('Character', 88, 146, 'No Antialiasing', () -> data.isPixel == true, v -> edit(() -> data.isPixel = v));
    c.label('Character', 228, 130, 'Camera X/Y:');
    c.stepper('Character', 228, 146, 30, () -> data.cameraOffsets[0], v -> edit(() -> data.cameraOffsets[0] = v), 10, null, null, 'Camera X');
    c.stepper('Character', 296, 146, 30, () -> data.cameraOffsets[1], v -> edit(() -> data.cameraOffsets[1] = v), 10, null, null, 'Camera Y');
    c.label('Character', 15, 172, 'Health bar R/G/B:');
    var rgb = () -> FlxColor.fromString(healthCol == '' ? '#A1A1A1' : healthCol) ?? FlxColor.GRAY;
    c.stepper('Character', 15, 188, 30, () -> rgb().red, v -> edit(() -> healthCol = hexOf(Std.int(v), rgb().green, rgb().blue)), 5, 0, 255, 'Red');
    c.stepper('Character', 84, 188, 30, () -> rgb().green, v -> edit(() -> healthCol = hexOf(rgb().red, Std.int(v), rgb().blue)), 5, 0, 255, 'Green');
    c.stepper('Character', 153, 188, 30, () -> rgb().blue, v -> edit(() -> healthCol = hexOf(rgb().red, rgb().green, Std.int(v))), 5, 0, 255, 'Blue');
    c.button('Character', 228, 186, 120, 'Save Character', doSave, 'Save into the target mod (Ctrl+S)');
    c.button('Character', 15, 220, 124, 'Get Icon Color', () ->
    {
      var col = iconColor();
      if (col == null) return;
      edit(() -> healthCol = col);
      trace('[GOLDEN EDITOR] Character Editor: health colour from icon $col');
    }, 'Use the main colour of the health icon');
    c.button('Character', 143, 220, 92, 'FNF Colour', () -> edit(() -> healthCol = ''), 'Use FNF\'s default health bar colour');
    c.liveLabel('Character', 242, 223, 120, () -> '${data?.renderType ?? "?"}', 0xFFD0D0D0);
  }

  function characterIds():Array<String>
  {
    var ids = CharacterDataParser.listCharacterIds();
    ids.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return ids;
  }

  function animNames():Array<String>
    return data == null ? [] : [for (a in (data.animations : Array<Dynamic>)) Std.string(a.name)];

  /** Is the mouse over the preview (not over a box or button)? */
  override public function mouseInWorkspace():Bool
  {
    if (!FlxG.mouse.visible) return false;
    if (settingsBox.containsMouse() || charBox.containsMouse() || pixelButton.isHovered()) return false;
    var p = FlxG.mouse.getViewPosition(camUI);
    var r = p.x >= 0 && p.x < FlxG.width && p.y >= 0 && p.y < FlxG.height;
    p.put();
    return r;
  }

  /** The character is framed left of the boxes, like Psych. */
  override public function workspaceCenter():{x:Float, y:Float}
    return {x: (FlxG.width - 380) / 2 + 20, y: FlxG.height / 2 + 20};

  function setPlayable(v:Bool):Void
  {
    playable = v;
    viewSet = false;
    rebuildPreview();
    trace('[GOLDEN EDITOR] Character Editor: playable ${v ? "on (player side)" : "off (opponent side)"}');
  }

  function togglePixelStage():Void
  {
    stageId = stageId == 'school' ? 'mainStage' : 'school';
    pixelButton.toggled = stageId == 'school';
    releaseStageBg();
    showStage = true;
    buildStageBg();
    viewSet = false;
    rebuildPreview();
    boxesDirty = true;
    trace('[GOLDEN EDITOR] Character Editor: background "$stageId"');
  }

  function openAnimationStudio():Void
  {
    golden.editor.anim.AnimationStudioState.openCharacter = {id: charId, assetPath: data.assetPath, renderType: data.renderType, name: data.name ?? charId};
    trace('[GOLDEN EDITOR] Character Editor: opening "$charId" in the Animation Studio');
    leaving = true;
    FlxG.switchState(() -> new golden.editor.anim.AnimationStudioState());
  }

  function saveAs():Void
  {
    if (saveAsId == '')
    {
      notify('Type an id to save the copy as first.', 0xFFFFB347);
      return;
    }
    var old = charId;
    charId = saveAsId;
    saveAsId = '';
    doSave();
    trace('[GOLDEN EDITOR] Character Editor: "$old" saved as "$charId"');
    boxesDirty = true;
  }

  /** A real FNF stage behind the character (Main Stage, or the School with Pixel BG), like Psych's editor. */
  function buildStageBg():Void
  {
    if (stage != null || !showStage) return;
    try
    {
      stage = StageRegistry.instance.fetchEntry(stageId);
      if (stage != null)
      {
        // like LoadingState: the stage's art lives in its week library (the School in week6)
        Paths.setCurrentLevel(@:privateAccess stage._data?.directory ?? 'shared');
        stage.revive();
        ScriptEventDispatcher.callEvent(stage, new ScriptEvent(CREATE, false));
        insert(0, stage);
      }
    }
    catch (e:Dynamic)
    {
      trace('[GOLDEN EDITOR] Character Editor stage: $e');
      stage = null;
    }
  }

  function releaseStageBg():Void
  {
    if (stage == null) return;
    remove(stage, true);
    try
      ScriptEventDispatcher.callEvent(stage, new ScriptEvent(DESTROY, false))
    catch (e:Dynamic) {}
    stage = null;
  }

  /** Health bar colour: the saved one or FNF's grey. */
  function barColor():FlxColor
  {
    if (healthCol != '') return FlxColor.fromString(healthCol) ?? FlxColor.WHITE;
    return 0xFFA1A1A1;
  }

  function refreshIcon():Void
  {
    if (icon != null)
    {
      remove(icon, true);
      icon.destroy();
    }
    icon = new HealthIcon(data.healthIcon?.id ?? charId, 0);
    icon.autoUpdate = false;
    @:privateAccess icon.loadCharacter(data.healthIcon?.id ?? charId); // gameplay loads it later; load it now
    icon.snapToTargetSize();
    icon.cameras = [camUI];
    icon.scrollFactor.set();
    icon.setGraphicSize(Std.int(icon.width * 0.6));
    icon.updateHitbox();
    icon.x = 10;
    icon.y = FlxG.height - 42 - icon.height / 2;
    add(icon);
    trace('[GOLDEN EDITOR] Character Editor: health icon "${icon.characterId}"');
  }

  /** Dominant (most common opaque, non-dark) colour of the health icon: a good default bar colour. */
  function iconColor():Null<String>
  {
    if (icon == null || icon.pixels == null) return null;
    var counts:Map<Int, Int> = [];
    var b = icon.pixels;
    var w = Std.int(Math.min(b.width, 150)); // first frame (icons are 2-3 frames side by side)
    var y = 0;
    while (y < b.height)
    {
      var x = 0;
      while (x < w)
      {
        var c = b.getPixel32(x, y);
        if ((c >>> 24) > 200)
        {
          var r = (c >> 16) & 255, g = (c >> 8) & 255, bl = c & 255;
          if (r + g + bl > 120 && !(r > 230 && g > 230 && bl > 230))
          {
            var k = ((r >> 4) << 8) | ((g >> 4) << 4) | (bl >> 4);
            counts.set(k, (counts.get(k) ?? 0) + 1);
          }
        }
        x += 2;
      }
      y += 2;
    }
    var best = -1, bestN = 0;
    for (k => n in counts)
      if (n > bestN)
      {
        best = k;
        bestN = n;
      }
    if (best < 0) return null;
    var r = ((best >> 8) & 15) * 17, g = ((best >> 4) & 15) * 17, bl = (best & 15) * 17;
    return '#' + StringTools.hex(r, 2) + StringTools.hex(g, 2) + StringTools.hex(bl, 2);
  }

  /** Frame prefixes in the character's Sparrow XML (for the prefix picker). */
  function sheetPrefixes():Array<String>
  {
    var out:Array<String> = [];
    var paths:Array<String> = [Std.string(data.assetPath)];
    for (a in (data.animations : Array<Dynamic>))
      if (a.assetPath != null && !paths.contains(a.assetPath)) paths.push(a.assetPath);
    for (ap in paths)
    {
      var xp = Paths.file('images/$ap.xml');
      if (!Assets.exists(xp)) continue;
      try
      {
        for (st in Xml.parse(Assets.getText(xp)).firstElement().elementsNamed('SubTexture'))
        {
          var pre = ~/\d+$/.replace(st.get('name'), '');
          if (!out.contains(pre)) out.push(pre);
        }
      }
      catch (e:Dynamic) {}
    }
    return out;
  }

  /** Guess FNF animation names from frame prefixes ("BF idle dance" -> idle, "BF NOTE LEFT" -> singLEFT...). */
  public static function guessAnimName(prefix:String):Null<String>
  {
    var p = prefix.toLowerCase();
    var miss = p.indexOf('miss') >= 0;
    for (d in ['left', 'down', 'up', 'right'])
      if (p.indexOf(d) >= 0) return 'sing' + d.toUpperCase() + (miss ? 'miss' : '');
    if (p.indexOf('idle') >= 0 || p.indexOf('dance') >= 0) return 'idle';
    if (p.indexOf('hey') >= 0 || p.indexOf('cheer') >= 0) return 'hey';
    if (p.indexOf('dies') >= 0 || p.indexOf('death') >= 0) return 'firstDeath';
    if (p.indexOf('dead loop') >= 0 || p.indexOf('deathloop') >= 0) return 'deathLoop';
    if (p.indexOf('retry') >= 0 || p.indexOf('confirm') >= 0) return 'deathConfirm';
    return null;
  }

  function newFromSheet():Void
  {
    #if sys
    var id = EditorFiles.safeId(newCharId);
    if (id == '')
    {
      notify('Type an id for the new character first.', 0xFFFFB347);
      return;
    }
    FileUtil.browseForMultipleFiles('Character sprite sheet (PNG with its Sparrow XML next to it)', [FileUtil.FILE_FILTER_PNG], paths ->
    {
      if (paths.length == 0) return;
      var png = paths[0];
      var xml = Path.withoutExtension(png) + '.xml';
      if (!sys.FileSystem.exists(xml))
      {
        notify('No Sparrow XML next to ${Path.withoutDirectory(png)} (needs ${Path.withoutDirectory(xml)}).', 0xFFFF5C5C);
        return;
      }
      var mod = EditorFiles.target();
      var err = EditorFiles.saveBytes(EditorFiles.modPath('images/characters/$id.png', mod), sys.io.File.getBytes(png));
      if (err == null) err = EditorFiles.saveText(EditorFiles.modPath('images/characters/$id.xml', mod), sys.io.File.getContent(xml));
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      var anims:Array<Dynamic> = [];
      var used:Array<String> = [];
      try
      {
        var seen:Array<String> = [];
        for (st in Xml.parse(sys.io.File.getContent(xml)).firstElement().elementsNamed('SubTexture'))
        {
          var pre = ~/\d+$/.replace(st.get('name'), '');
          if (seen.contains(pre)) continue;
          seen.push(pre);
          var n = guessAnimName(pre) ?? EditorFiles.safeId(pre);
          if (used.contains(n)) n = n + '-alt';
          used.push(n);
          anims.push({name: n, prefix: pre, frameRate: 24, looped: n == 'idle' ? false : false, offsets: [0.0, 0.0]});
        }
      }
      catch (e:Dynamic)
      {
        notify('Could not read the XML: $e', 0xFFFF5C5C);
        return;
      }
      var cd:Dynamic = {
        version: '1.0.1',
        name: id,
        renderType: 'sparrow',
        assetPath: 'characters/$id',
        scale: 1.0,
        offsets: [0.0, 0.0],
        cameraOffsets: [0.0, 0.0],
        singTime: 8.0,
        flipX: false,
        isPixel: false,
        healthIcon: {id: id},
        animations: anims
      };
      err = EditorFiles.saveJson(EditorFiles.modPath('data/characters/$id.json', mod), cd);
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      trace('[GOLDEN EDITOR] Character Editor: new character "$id" from ${Path.withoutDirectory(png)} (${anims.length} animations: ${[for (a in anims) a.name].join(", ")})');
      releaseStageBg();
      EditorFiles.reloadGameContent();
      loadChar(id);
      notify('Created "$id" with ${anims.length} animations. Check the names and offsets, then save.');
    }, () -> notify('Cancelled.'));
    #end
  }

  static final LIST_MARK = new FlxTextFormatMarkerPair(new FlxTextFormat(0xFFF5C542), '@');

  function refreshOverlays():Void
  {
    if (data == null) return;
    var lines = [];
    for (a in (data.animations : Array<Dynamic>))
    {
      var o:Array<Dynamic> = a.offsets ?? [0, 0];
      var line = '${a.name}: [${o[0]}, ${o[1]}]';
      lines.push(a.name == anim ? '@$line@' : line);
    }
    animList.applyMarkup(lines.join('\n'), [LIST_MARK]);
    animTitle.text = anim;
    barFill.color = barColor();
  }

  function cycleAnim(d:Int):Void
  {
    var list:Array<Dynamic> = data.animations;
    if (list.length == 0) return;
    var i = 0;
    for (j in 0...list.length)
      if (list[j].name == anim) i = j;
    selectAnim(list[(i + d + list.length) % list.length].name);
  }

  function selectAnim(name:String):Void
  {
    anim = name;
    loadAnimBuffer();
    playAnim();
    refreshOverlays();
    boxesDirty = true;
    trace('[GOLDEN EDITOR] Character Editor: animation "$anim"');
  }

  /** Fill the animation fields from the selected animation (Psych does this when one is picked). */
  function loadAnimBuffer():Void
  {
    var a = animData();
    if (a == null)
    {
      bufName = bufPrefix = bufIndices = '';
      bufFps = 24;
      bufLoop = false;
      return;
    }
    bufName = a.name;
    bufPrefix = a.prefix ?? '';
    bufFps = a.frameRate ?? 24;
    bufLoop = a.looped == true;
    bufIndices = a.frameIndices != null ? (a.frameIndices : Array<Dynamic>).join(',') : '';
  }

  function animOffset(i:Int):Float
  {
    var a = animData();
    if (a == null || a.offsets == null) return 0;
    return a.offsets[i];
  }

  function setAnimOffset(i:Int, v:Float):Void
  {
    var a = animData();
    if (a == null) return;
    if (a.offsets == null) a.offsets = [0.0, 0.0];
    a.offsets[i] = v;
    changed();
  }

  /** Psych's Add/Update: update the animation with the typed name, or add it. */
  function addOrUpdateAnimation():Void
  {
    var n = bufName.trim();
    if (n == '' || bufPrefix.trim() == '')
    {
      notify('Type an animation name and its name in the .XML (prefix) first.', 0xFFFFB347);
      return;
    }
    var idx:Array<Int> = [];
    for (x in bufIndices.split(','))
    {
      var i = Std.parseInt(x.trim());
      if (i != null) idx.push(i);
    }
    var list:Array<Dynamic> = data.animations;
    var a:Dynamic = null;
    for (x in list)
      if (x.name == n) a = x;
    var isNew = a == null;
    if (isNew)
    {
      a = {name: n, offsets: [0.0, 0.0]};
      list.push(a);
    }
    a.prefix = bufPrefix.trim();
    a.frameRate = Std.int(bufFps);
    a.looped = bufLoop;
    if (idx.length == 0) Reflect.deleteField(a, 'frameIndices') else a.frameIndices = idx;
    anim = n;
    reloadCharacter();
    changed();
    boxesDirty = true;
    if (isNew) trace('[GOLDEN EDITOR] Character Editor: animation "$n" added (prefix "${a.prefix}")');
    else
      trace('[GOLDEN EDITOR] Character Editor: animation "$n" updated (prefix "${a.prefix}", ${a.frameRate} fps)');
    if (!char.hasAnimation(n)) notify('"$n" has no frames: check the name in the .XML.', 0xFFFFB347);
  }

  function removeAnimation():Void
  {
    var list:Array<Dynamic> = data.animations;
    var a = animData();
    if (a == null) return;
    list.remove(a);
    anim = list.length > 0 ? list[0].name : 'idle';
    if (ghostAnim == a.name) ghostAnim = NO_GHOST;
    loadAnimBuffer();
    reloadCharacter();
    changed();
    boxesDirty = true;
    trace('[GOLDEN EDITOR] Character Editor: animation "${a.name}" removed');
  }

  /** Psych's "Load Template": the FNF animation set (idle + 4 sing poses), prefixes guessed from the sheet. */
  function loadTemplate():Void
  {
    var pres = sheetPrefixes();
    var anims:Array<Dynamic> = [];
    for (n in ['idle', 'singLEFT', 'singDOWN', 'singUP', 'singRIGHT'])
    {
      var pre = '';
      for (p in pres)
        if (pre == '' && guessAnimName(p) == n) pre = p;
      anims.push({name: n, prefix: pre, frameRate: 24, looped: false, offsets: [0.0, 0.0]});
    }
    data.animations = anims;
    data.offsets = [0.0, 0.0];
    data.cameraOffsets = [0.0, 0.0];
    data.scale = 1.0;
    data.singTime = 8.0;
    data.flipX = false;
    data.isPixel = false;
    anim = 'idle';
    ghostAnim = NO_GHOST;
    loadAnimBuffer();
    reloadCharacter();
    changed();
    boxesDirty = true;
    trace('[GOLDEN EDITOR] Character Editor: template loaded (${[for (a in anims) a.prefix != '' ? a.name : '${a.name}?'].join(", ")})');
    notify('Template loaded: idle and the 4 sing poses' + (pres.length == 0 ? ' (no Sparrow XML: type the prefixes)' : '') + '. Ctrl+Z undoes.');
  }

  /** Rebuild the game character from the edited data (needed when animations or the image change). */
  function reloadCharacter():Void
  {
    if (char != null)
    {
      remove(char, true);
      char.destroy();
      char = null;
    }
    // build from the in-memory data through FNF's character cache (nothing is written until Save)
    var tmpId = charId;
    @:privateAccess
    {
      var cd = CharacterDataParser.migrateCharacterData(haxe.Json.stringify(data), tmpId);
      cd = CharacterDataParser.validateCharacterData(tmpId, cd);
      if (cd != null) CharacterDataParser.characterCache.set(tmpId, cd);
      else notify('The character data is not valid (see the log).', 0xFFFF5C5C);
    }
    char = CharacterDataParser.fetchCharacter(tmpId);
    if (char != null)
    {
      add(char);
      add(marker);
    }
    refreshGhost();
    rebuildPreview();
    playAnim();
  }

  static var keepId:Null<String> = null;
  var viewSet:Bool = false;

  function confirmDiscard(fn:Void->Void):Void
  {
    if (!dirty) fn();
    else
      openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved changes to "$charId"?', fn));
  }

  function loadChar(id:String):Void
  {
    var path = Paths.json('characters/$id');
    try
    {
      data = haxe.Json.parse(Assets.getText(path));
    }
    catch (e:Dynamic)
    {
      notify('Could not read $path: $e', 0xFFFF5C5C);
      return;
    }
    if (dirty) CharacterDataParser.loadCharacterCache(); // drop the previous character's unsaved preview data
    charId = id;
    clearColors();
    healthColor(id, 0);
    var c:Dynamic = Reflect.field(colorCache, id);
    healthCol = c != null ? Std.string(c) : '';
    if (data.offsets == null) data.offsets = [0, 0];
    if (data.cameraOffsets == null) data.cameraOffsets = [0, 0];
    if (data.scale == null) data.scale = 1;
    if (data.healthIcon == null) data.healthIcon = {id: id};
    var anims:Array<Dynamic> = data.animations ?? [];
    anim = anims.length > 0 ? anims[0].name : 'idle';
    ghostAnim = NO_GHOST;
    // FNF's playable characters (bf, pico-playable...) preview on the player side, the others as the opponent
    playable = id.startsWith('bf') || id.endsWith('-playable') || id.endsWith('-player');
    if (char != null)
    {
      remove(char, true);
      char.destroy();
    }
    char = CharacterDataParser.fetchCharacter(id);
    if (char == null) notify('The game could not build "$id" (check its assets).', 0xFFFF5C5C);
    else
    {
      add(char);
      add(marker);
    }
    refreshGhost();
    buildStageBg();
    refreshIcon();
    resetHistory();
    loadAnimBuffer();
    boxesDirty = true;
    viewSet = false;
    refreshPreview();
    playAnim();
    refreshOverlays();
    trace('[GOLDEN EDITOR] Character Editor: opened "$id" (${anims.length} animations, ${data.renderType})');
  }

  function animData():Null<Dynamic>
  {
    if (data == null) return null;
    for (a in (data.animations : Array<Dynamic>))
      if (a.name == anim) return a;
    return null;
  }

  function playAnim():Void
  {
    if (char == null) return;
    if (char.hasAnimation(anim)) char.playAnimation(anim, true, true);
    else
      notify('Animation "$anim" has no frames (check its prefix).', 0xFFFFB347);
  }

  override function serialize():String
    return haxe.Json.stringify({d: data, c: healthCol, a: anim});

  override function deserialize(s:String):Void
  {
    var o:Dynamic = haxe.Json.parse(s);
    data = o.d;
    healthCol = o.c;
    anim = o.a;
    loadAnimBuffer();
    boxesDirty = true;
  }

  override function refreshPanels():Void
    boxesDirty = true;

  /** Where the character stands: the stage's BF spot (playable) or Dad spot, like PlayState. */
  function slotPos():{x:Float, y:Float}
  {
    var slot = playable ? 'bf' : 'dad';
    if (stage != null)
    {
      try
      {
        var sd:Dynamic = @:privateAccess stage._data.characters;
        var cd:Dynamic = Reflect.field(sd, slot);
        if (cd != null && cd.position != null) return {x: cd.position[0], y: cd.position[1]};
      }
      catch (e:Dynamic) {}
    }
    return playable ? {x: 989.5, y: 885.0} : {x: 335.0, y: 885.0};
  }

  /** Apply the edited data to a game character (the preview or the ghost). */
  function placeChar(c:BaseCharacter):Void
  {
    c.setScale(data.scale);
    // PlayState flips the player (BF side): flipX in the data means "flip when used as the opponent"
    c.flipX = playable ? data.flipX != true : data.flipX == true;
    c.globalOffsets = [data.offsets[0], data.offsets[1]];
    for (a in (data.animations : Array<Dynamic>))
    {
      var o:Array<Dynamic> = a.offsets ?? [0, 0];
      c.setAnimationOffsets(a.name, o[0], o[1]);
    }
    c.resetPosition();
    var p = slotPos();
    c.x = p.x - c.width / 2 + data.offsets[0];
    c.y = p.y - c.height + data.offsets[1];
  }

  /** Apply the edited data to the live game character. */
  override function rebuildPreview():Void
  {
    if (char == null || data == null) return;
    placeChar(char);
    var p = slotPos();
    ground.setPosition(p.x - 1000, p.y);
    ground.visible = stage == null;
    if (char.hasAnimation(anim)) char.playAnimation(anim, false, true);
    marker.setPosition(char.x + char.width / 2 + data.cameraOffsets[0] - 6, char.y + char.height / 2 + data.cameraOffsets[1] - 6);
    if (ghost != null)
    {
      placeChar(ghost);
      showGhostFrame();
    }
    if (!viewSet)
    {
      viewSet = true;
      camWorld.zoom = Math.min(0.8, 300 / Math.max(1, char.height));
      centerWorkspaceOn(p.x, p.y - char.height / 2);
    }
    if (animList != null) refreshOverlays();
  }

  /** The ghost: a second copy of the character, see-through, frozen on the first frame of `ghostAnim`. */
  function refreshGhost():Void
  {
    if (ghost != null)
    {
      remove(ghost, true);
      ghost.destroy();
      ghost = null;
    }
    if (ghostAnim == NO_GHOST || char == null || data == null) return;
    ghost = CharacterDataParser.fetchCharacter(charId);
    if (ghost == null) return;
    ghost.alpha = 0.5;
    ghost.active = false;
    insert(members.indexOf(char), ghost);
    placeChar(ghost);
    showGhostFrame();
    trace('[GOLDEN EDITOR] Character Editor: ghost "$ghostAnim"');
  }

  function showGhostFrame():Void
  {
    if (ghost == null || !ghost.hasAnimation(ghostAnim)) return;
    ghost.active = true;
    ghost.playAnimation(ghostAnim, true, true);
    ghost.update(0);
    ghost.active = false;
  }

  override function save():Null<String>
  {
    var mod = EditorFiles.target();
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/characters/$charId.json', mod), data);
    if (err != null) return err;
    var cp = EditorFiles.modPath('data/golden/healthcolors.json', mod);
    var colors:Dynamic = EditorFiles.exists(cp) ? (EditorFiles.loadJson(cp) ?? {}) : {};
    if (healthCol == '') Reflect.deleteField(colors, charId) else Reflect.setField(colors, charId, healthCol);
    err = EditorFiles.saveJson(cp, colors);
    if (err != null) return err;
    clearColors();
    EditorFiles.reloadGameContent();
    return null;
  }

  override function onTargetChanged():Void
    boxesDirty = true;

  function testPlay():Void
  {
    if (dirty) doSave();
    keepId = charId;
    if (playable) golden.GoldenPlayOverrides.player = charId;
    else
      golden.GoldenPlayOverrides.opponent = charId;
    releaseStageBg();
    golden.studio.GoldenStudio.editorReturn = () -> FlxG.switchState(() -> new CharacterEditorState());
    var err = golden.studio.GoldenStudio.playSong('bopeebo', 'normal');
    if (err != null)
    {
      golden.GoldenPlayOverrides.clear();
      notify(err, 0xFFFF5C5C);
    }
    else
      leaving = true;
  }

  static function hexOf(r:Int, g:Int, b:Int):String
    return '#' + StringTools.hex(Std.int(Math.max(0, Math.min(255, r))), 2) + StringTools.hex(Std.int(Math.max(0, Math.min(255, g))), 2)
      + StringTools.hex(Std.int(Math.max(0, Math.min(255, b))), 2);

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
  }

  override public function changed(?what:String):Void
  {
    super.changed(what);
    boxesDirty = true;
  }

  override function editorKeys():Void
  {
    if (FlxG.keys.justPressed.SPACE) playAnim();
    var ctrl = FlxG.keys.pressed.CONTROL;
    if (!ctrl && FlxG.keys.justPressed.W) cycleAnim(-1);
    if (!ctrl && FlxG.keys.justPressed.S) cycleAnim(1);
    if (!ctrl && FlxG.keys.pressed.E) camWorld.zoom = Math.min(4, camWorld.zoom * 1.02);
    if (!ctrl && FlxG.keys.pressed.Q) camWorld.zoom = Math.max(0.1, camWorld.zoom / 1.02);
    var pan = 600 * FlxG.elapsed / camWorld.zoom * (FlxG.keys.pressed.SHIFT ? 2 : 1);
    if (FlxG.keys.pressed.J) camWorld.scroll.x -= pan;
    if (FlxG.keys.pressed.L) camWorld.scroll.x += pan;
    if (FlxG.keys.pressed.I) camWorld.scroll.y -= pan;
    if (FlxG.keys.pressed.K) camWorld.scroll.y += pan;
    var a = animData();
    if (a == null) return;
    if (!ctrl && FlxG.keys.justPressed.Z)
    {
      a.offsets = [0.0, 0.0];
      changed();
      trace('[GOLDEN EDITOR] Character Editor: ${a.name} offset reset');
      return;
    }
    var step = FlxG.keys.pressed.SHIFT ? 10 : 1;
    var dx = (FlxG.keys.justPressed.LEFT ? 1 : 0) - (FlxG.keys.justPressed.RIGHT ? 1 : 0);
    var dy = (FlxG.keys.justPressed.UP ? 1 : 0) - (FlxG.keys.justPressed.DOWN ? 1 : 0);
    if (dx != 0 || dy != 0)
    {
      if (a.offsets == null) a.offsets = [0, 0];
      a.offsets[0] += dx * step;
      a.offsets[1] += dy * step;
      changed();
      trace('[GOLDEN EDITOR] Character Editor: ${a.name} offset ${a.offsets[0]}, ${a.offsets[1]}');
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;
    if (armed && char != null && subState == null) dragCharacter();
    if (boxesDirty)
    {
      boxesDirty = false;
      settingsBox.refresh();
      charBox.refresh();
    }
    statusLabel.text = previewError ?? ((dirty ? 'Unsaved changes' : 'No unsaved changes'));
    statusLabel.color = previewError != null ? 0xFFFF8080 : (dirty ? 0xFFFFD27A : 0xFFE6E6E6);
  }

  /** Drag the character in the preview to change its position offset. */
  function dragCharacter():Void
  {
    var m = worldMouse();
    if (FlxG.mouse.justPressed && mouseInWorkspace() && !FlxG.keys.pressed.SPACE && char.overlapsPoint(m))
      dragChar = {mx: m.x, my: m.y, ox: data.offsets[0], oy: data.offsets[1]};
    if (dragChar != null && FlxG.mouse.pressed)
    {
      data.offsets[0] = Math.round(dragChar.ox + m.x - dragChar.mx) + 0.0;
      data.offsets[1] = Math.round(dragChar.oy + m.y - dragChar.my) + 0.0;
      var p = slotPos();
      char.x = p.x - char.width / 2 + data.offsets[0];
      char.y = p.y - char.height + data.offsets[1];
      marker.setPosition(char.x + char.width / 2 + data.cameraOffsets[0] - 6, char.y + char.height / 2 + data.cameraOffsets[1] - 6);
    }
    if (dragChar != null && !FlxG.mouse.pressed)
    {
      var d = dragChar;
      dragChar = null;
      if (data.offsets[0] != d.ox || data.offsets[1] != d.oy)
      {
        trace('[GOLDEN EDITOR] Character Editor: moved to offset ${data.offsets[0]}, ${data.offsets[1]}');
        changed();
      }
    }
    m.put();
  }

  override function destroy():Void
  {
    releaseStageBg();
    // unsaved edits were put in FNF's character cache for the preview: restore the files' versions
    if (dirty) CharacterDataParser.loadCharacterCache();
    super.destroy();
  }
}
