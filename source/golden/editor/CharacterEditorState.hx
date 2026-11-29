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
import flixel.group.FlxSpriteGroup;
import funkin.util.FileUtil;
import haxe.io.Path;
import golden.editor.EditorUI;

using StringTools;

/**
 * Golden Engine — Character Editor. Opens any character the game knows (base game, mods, Animation
 * Studio exports) and edits its FNF character JSON without hand-editing: animations (prefix, frame rate,
 * loop, per-animation offsets with arrow keys), position offsets, camera offsets, scale, flip, sing time,
 * health icon, pixel mode, and a health bar colour (Golden: data/golden/healthcolors.json, applied by
 * PlayState). The preview is the real game character with the edits applied live; Save writes a copy
 * into the target mod (data/characters/<id>.json), so the original stays untouched.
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
  var browser:Browser;
  var inspector:Inspector;
  var inspectorDirty:Bool = true;
  var marker:FlxSprite;
  var ground:FlxSprite;

  // Psych-style overlays (screen space, inside the preview)
  var stage:Null<funkin.play.stage.Stage> = null;
  var showStage:Bool = true;
  var animList:FlxText;
  var animTitle:FlxText;
  var hint:FlxText;
  var barBg:FlxSprite;
  var barFill:FlxSprite;
  var icon:Null<HealthIcon> = null;
  var tab:String = 'Character';
  var tabButtons:Map<String, EButton> = [];
  var newAnimName:String = '';
  var newAnimPrefix:String = '';
  var newCharId:String = '';
  var saveAsId:String = '';
  var dragChar:Null<{mx:Float, my:Float, ox:Float, oy:Float}> = null;

  public function new()
    super('Character Editor');

  // (the Character Editor draws its own key list over the preview, Psych-style)
  override function showShortcutHelp():Bool
    return false;

  override function buildEditor():Void
  {
    ground = EditorUI.rect(-1000, 0, 2000, 2, 0xFF6A5F80);
    add(ground);
    marker = EditorUI.rect(0, 0, 12, 12, 0xFFFF5C8A);
    marker.scrollFactor.set(1, 1);
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM, 34));
    browser.onSelect = it ->
    {
      var d:Dynamic = it.data;
      if (d.kind == 'char') confirmDiscard(() -> loadChar(d.id));
      else
      {
        anim = d.name;
        playAnim();
        inspectorDirty = true;
      }
    };
    browser.collapse('Characters');
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('Play Anim (Space)', playAnim);
    addTool('Test Play', testPlay, 'Save, then play a song with this character as the player (F9 returns)');
    addTool('Open in Animation Studio', () ->
    {
      golden.editor.anim.AnimationStudioState.openCharacter = {id: charId, assetPath: data.assetPath, renderType: data.renderType, name: data.name ?? charId};
      trace('[GOLDEN EDITOR] Character Editor: opening "$charId" in the Animation Studio');
      leaving = true;
      FlxG.switchState(() -> new golden.editor.anim.AnimationStudioState());
    }, 'Edit this character\'s parts and animations (Animate-atlas characters and Studio projects)');
    // tabs over the properties
    var tx = FlxG.width - rightW + 6.0;
    for (t in ['Character', 'Animations', 'New'])
    {
      var b = ui(new EButton(tx, GoldenEditorState.TOP + 4, 100, 22, t, () -> setTab(t), t == 'New' ? 'Create a character from a sprite sheet, or save a copy' : 'Show the $t settings'));
      tabButtons.set(t, b);
      tx += 104;
    }
    inspector.y += 30;
    // overlays drawn over the preview (UI camera)
    var px = leftW + 10.0;
    animList = ui(new FlxText(px, GoldenEditorState.TOP + 8, 360, '', 16));
    animList.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);
    animList.borderSize = 2;
    animTitle = ui(new FlxText(leftW, GoldenEditorState.TOP + 8, FlxG.width - leftW - rightW - 10, '', 36));
    animTitle.setFormat(Paths.font('vcr.ttf'), 36, FlxColor.WHITE, RIGHT, OUTLINE, 0xFF000000);
    animTitle.borderSize = 3;
    hint = ui(new FlxText(leftW, FlxG.height - GoldenEditorState.BOTTOM - 112, FlxG.width - leftW - rightW - 10, '', 13));
    hint.setFormat(Paths.font('vcr.ttf'), 13, FlxColor.WHITE, RIGHT, OUTLINE, 0xFF000000);
    hint.text = 'W/S - Previous/Next animation\nSpace - Play animation\nArrows - Animation offset (Shift x10)\nDrag - Move character\nE/Q - Zoom in/out   I/J/K/L - Move camera';
    barBg = ui(new FlxSprite(leftW + 80, FlxG.height - GoldenEditorState.BOTTOM - 36).makeGraphic(300, 14, 0xFF000000));
    barFill = ui(new FlxSprite(leftW + 82, FlxG.height - GoldenEditorState.BOTTOM - 34).makeGraphic(296, 10, 0xFFFFFFFF));
    loadChar(keepId ?? 'bf');
    keepId = null;
    setTab('Character');
  }

  function setTab(t:String):Void
  {
    tab = t;
    for (k => b in tabButtons)
      b.toggled = k == t;
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Character Editor: tab "$t"');
  }

  /** A real FNF stage behind the character (Main Stage), like Psych's editor background. */
  function buildStageBg():Void
  {
    if (stage != null || !showStage) return;
    try
    {
      stage = StageRegistry.instance.fetchEntry('mainStage');
      if (stage != null)
      {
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

  /** Health bar colour: the saved one or the dominant colour of the icon. */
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
    icon.x = leftW + 8;
    icon.y = FlxG.height - GoldenEditorState.BOTTOM - 30 - icon.height / 2;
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

  function refreshOverlays():Void
  {
    if (data == null) return;
    var lines = [];
    for (a in (data.animations : Array<Dynamic>))
    {
      var o:Array<Dynamic> = a.offsets ?? [0, 0];
      lines.push((a.name == anim ? '> ' : '  ') + '${a.name}: [${o[0]}, ${o[1]}]');
    }
    animList.text = lines.join('\n');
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
    anim = list[(i + d + list.length) % list.length].name;
    playAnim();
    inspectorDirty = true;
    refreshOverlays();
    trace('[GOLDEN EDITOR] Character Editor: animation "$anim"');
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

  /** New character from a Sparrow sheet (PNG + XML): copied into the mod, animations guessed from prefixes. */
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

  function addAnimation():Void
  {
    var n = newAnimName.trim();
    if (n == '' || newAnimPrefix == '')
    {
      notify('Choose a prefix and type a name for the new animation.', 0xFFFFB347);
      return;
    }
    var list:Array<Dynamic> = data.animations;
    if (list.exists(a -> a.name == n))
    {
      notify('There is already an animation called "$n".', 0xFFFF5C5C);
      return;
    }
    list.push({name: n, prefix: newAnimPrefix, frameRate: 24, looped: false, offsets: [0.0, 0.0]});
    anim = n;
    newAnimName = '';
    reloadCharacter();
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Character Editor: animation "$n" added (prefix "$newAnimPrefix")');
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
    charId = id;
    clearColors();
    var c:Dynamic = Reflect.field(colorCache ?? {}, id);
    healthColor(id, 0);
    c = Reflect.field(colorCache, id);
    healthCol = c != null ? Std.string(c) : '';
    if (data.offsets == null) data.offsets = [0, 0];
    if (data.cameraOffsets == null) data.cameraOffsets = [0, 0];
    if (data.scale == null) data.scale = 1;
    if (data.healthIcon == null) data.healthIcon = {id: id};
    var anims:Array<Dynamic> = data.animations ?? [];
    anim = anims.length > 0 ? anims[0].name : 'idle';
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
    buildStageBg();
    refreshIcon();
    resetHistory();
    rebuildBrowser();
    inspectorDirty = true;
    refreshPreview();
    playAnim();
    refreshOverlays();
    trace('[GOLDEN EDITOR] Character Editor: opened "$id" (${anims.length} animations, ${data.renderType})');
  }

  static var thumbCache:Map<String, Null<openfl.display.BitmapData>> = [];

  /** The character's health icon (first frame) as a small picture for the list. */
  static function iconThumb(charId:String):Null<openfl.display.BitmapData>
  {
    if (thumbCache.exists(charId)) return thumbCache.get(charId);
    var out:Null<openfl.display.BitmapData> = null;
    try
    {
      var cd = CharacterDataParser.fetchCharacterData(charId);
      var iconId:String = cd?.healthIcon?.id ?? charId;
      var key = 'icons/icon-$iconId';
      if (!Assets.exists(Paths.image(key))) key = 'icons/icon-face';
      var b = openfl.utils.Assets.getBitmapData(Paths.image(key));
      if (b != null)
      {
        // legacy icons are 2-3 frames of 150 x 150 side by side: take the first one
        var w = b.width >= 300 ? 150 : b.width;
        out = new openfl.display.BitmapData(w, b.height, true, 0);
        out.copyPixels(b, new openfl.geom.Rectangle(0, 0, w, b.height), new openfl.geom.Point());
      }
    }
    catch (e:Dynamic) {}
    thumbCache.set(charId, out);
    return out;
  }

  function rebuildBrowser():Void
  {
    var items:Array<BrowserItem> = [];
    for (a in (data.animations : Array<Dynamic>))
      items.push({folder: 'Animations', label: a.name, data: {kind: 'anim', name: a.name}});
    var ids = CharacterDataParser.listCharacterIds();
    ids.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    for (id in ids)
      items.push({folder: 'Characters', label: id, thumb: iconThumb(id), data: {kind: 'char', id: id}});
    browser.setItems(items);
  }

  function animData():Null<Dynamic>
  {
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
    inspectorDirty = true;
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  /** Apply the edited data to the live game character. */
  override function rebuildPreview():Void
  {
    if (char == null || data == null) return;
    char.setScale(data.scale);
    char.flipX = data.flipX == true;
    char.globalOffsets = [data.offsets[0], data.offsets[1]];
    for (a in (data.animations : Array<Dynamic>))
    {
      var o:Array<Dynamic> = a.offsets ?? [0, 0];
      char.setAnimationOffsets(a.name, o[0], o[1]);
    }
    char.resetPosition();
    // stand on the Main Stage where BF stands (feet at 989.5, 885 like FNF), plus the character offsets
    var feetX = 989.5, feetY = 885.0;
    char.x = feetX - char.width / 2 + data.offsets[0];
    char.y = feetY - char.height + data.offsets[1];
    ground.setPosition(feetX - 1000, feetY);
    ground.visible = stage == null;
    if (char.hasAnimation(anim)) char.playAnimation(anim, false, true);
    marker.setPosition(char.x + char.width / 2 + data.cameraOffsets[0] - 6, char.y + char.height / 2 + data.cameraOffsets[1] - 6);
    if (!viewSet)
    {
      viewSet = true;
      camWorld.zoom = Math.min(0.9, 430 / Math.max(1, char.height)) * (FlxG.width - leftW - rightW) / FlxG.width * 1.4;
      centerWorkspaceOn(feetX, feetY - char.height / 2);
    }
    if (animList != null) refreshOverlays();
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

  function testPlay():Void
  {
    if (dirty) doSave();
    keepId = charId;
    golden.GoldenPlayOverrides.player = charId;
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

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    switch (tab)
    {
      case 'Animations':
        inspectAnimations();
      case 'New':
        inspectNew();
      default:
        inspectCharacter();
    }
  }

  function inspectCharacter():Void
  {
    inspector.addHeader('Character: $charId');
    inspector.addNote('Render type: ${data.renderType}');
    inspector.addText('Name', () -> data.name ?? '', v -> edit(() -> data.name = v));
    inspector.addText('Image file', () -> data.assetPath ?? '', v -> edit(() -> data.assetPath = v.trim()));
    inspector.addButtons([{caption: 'Reload image', fn: () ->
      {
        reloadCharacter();
        trace('[GOLDEN EDITOR] Character Editor: image reloaded (${data.assetPath})');
      }, tooltip: 'Rebuild the character from the image file (images/<path>.png + .xml)'}]);
    inspector.addText('Health icon', () -> data.healthIcon?.id ?? charId, v -> edit(() ->
    {
      data.healthIcon = {id: v};
      refreshIcon();
    }));
    inspector.addNumber('Sing time', () -> data.singTime ?? 8.0, v -> edit(() -> data.singTime = v), 1, 1, 64);
    inspector.addToggle('Flip X', () -> data.flipX == true, v -> edit(() -> data.flipX = v));
    inspector.addNumber('Scale', () -> data.scale, v -> edit(() -> data.scale = v), 0.05, 0.05, 20);
    inspector.addToggle('Pixel (no antialiasing)', () -> data.isPixel == true, v -> edit(() -> data.isPixel = v));
    inspector.addHeader('Position');
    inspector.addNumber('Offset X', () -> data.offsets[0], v -> edit(() -> data.offsets[0] = v), 5);
    inspector.addNumber('Offset Y', () -> data.offsets[1], v -> edit(() -> data.offsets[1] = v), 5);
    inspector.addNumber('Camera X', () -> data.cameraOffsets[0], v -> edit(() -> data.cameraOffsets[0] = v), 10);
    inspector.addNumber('Camera Y', () -> data.cameraOffsets[1], v -> edit(() -> data.cameraOffsets[1] = v), 10);
    inspector.addNote('Drag the character in the preview to change the offset; the pink square is the camera point.');
    inspector.addHeader('Health bar');
    inspector.addText('Health colour', () -> healthCol, v -> edit(() -> healthCol = v.trim()));
    var rgb = () -> FlxColor.fromString(healthCol == '' ? '#A1A1A1' : healthCol) ?? FlxColor.GRAY;
    inspector.addNumber('Red', () -> rgb().red, v -> edit(() -> healthCol = hexOf(Std.int(v), rgb().green, rgb().blue)), 5, 0, 255);
    inspector.addNumber('Green', () -> rgb().green, v -> edit(() -> healthCol = hexOf(rgb().red, Std.int(v), rgb().blue)), 5, 0, 255);
    inspector.addNumber('Blue', () -> rgb().blue, v -> edit(() -> healthCol = hexOf(rgb().red, rgb().green, Std.int(v))), 5, 0, 255);
    inspector.addButtons([{caption: 'Colour from icon', fn: () ->
      {
        var c = iconColor();
        if (c == null) return;
        edit(() -> healthCol = c);
        trace('[GOLDEN EDITOR] Character Editor: health colour from icon $c');
      }, tooltip: 'Use the main colour of the health icon'}, {caption: 'FNF default', fn: () -> edit(() -> healthCol = '')}]);
    inspector.addHeader('Preview');
    inspector.addToggle('Stage background', () -> showStage, v ->
    {
      showStage = v;
      if (v) buildStageBg() else releaseStageBg();
      rebuildPreview();
    });
  }

  static function hexOf(r:Int, g:Int, b:Int):String
    return '#' + StringTools.hex(Std.int(Math.max(0, Math.min(255, r))), 2) + StringTools.hex(Std.int(Math.max(0, Math.min(255, g))), 2)
      + StringTools.hex(Std.int(Math.max(0, Math.min(255, b))), 2);

  function inspectAnimations():Void
  {
    var list:Array<Dynamic> = data.animations;
    inspector.addHeader('Animations (${list.length})');
    inspector.addChoice('Animation', () -> [for (a in list) Std.string(a.name)], () -> anim, v ->
    {
      anim = v;
      playAnim();
      refreshOverlays();
      inspectorDirty = true;
    });
    var a = animData();
    if (a != null)
    {
      if (a.offsets == null) a.offsets = [0.0, 0.0];
      inspector.addHeader('Animation: ${a.name}');
      inspector.addText('Prefix', () -> a.prefix ?? '', v -> edit(() -> a.prefix = v));
      var pres = sheetPrefixes();
      if (pres.length > 0) inspector.addChoice('Pick prefix', () -> pres, () -> pres.contains(a.prefix) ? a.prefix : pres[0], v -> edit(() ->
      {
        a.prefix = v;
        reloadCharacter();
      }));
      inspector.addText('Frame indices', () -> a.frameIndices != null ? (a.frameIndices : Array<Dynamic>).join(',') : '', v -> edit(() ->
      {
        var idx = [for (x in v.split(',')) if (x.trim() != '') Std.parseInt(x.trim())].filter(i -> i != null);
        if (idx.length == 0) Reflect.deleteField(a, 'frameIndices') else a.frameIndices = idx;
      }));
      inspector.addNumber('Frame rate', () -> a.frameRate ?? 24.0, v -> edit(() -> a.frameRate = Std.int(v)), 1, 1, 120);
      inspector.addToggle('Looped', () -> a.looped == true, v -> edit(() -> a.looped = v));
      inspector.addNumber('Anim offset X', () -> a.offsets[0], v -> edit(() -> a.offsets[0] = v), 1);
      inspector.addNumber('Anim offset Y', () -> a.offsets[1], v -> edit(() -> a.offsets[1] = v), 1);
      inspector.addNote('Arrow keys nudge the animation offset (Shift = 10). W/S switch animations.');
      inspector.addButtons([
        {caption: 'Apply (reload)', fn: reloadCharacter, tooltip: 'Rebuild the character with the changed prefix / indices / frame rate'},
        {caption: 'Remove', fn: () -> edit(() ->
          {
            list.remove(a);
            anim = list.length > 0 ? list[0].name : 'idle';
            reloadCharacter();
            rebuildBrowser();
            trace('[GOLDEN EDITOR] Character Editor: animation "${a.name}" removed');
          })}
      ]);
    }
    inspector.addHeader('Add animation');
    var pres = sheetPrefixes();
    if (pres.length > 0 && newAnimPrefix == '') newAnimPrefix = pres[0];
    inspector.addChoice('Prefix', () -> pres.length > 0 ? pres : ['(no Sparrow XML)'], () -> newAnimPrefix, v ->
    {
      newAnimPrefix = v;
      if (newAnimName == '') newAnimName = guessAnimName(v) ?? '';
      inspectorDirty = true;
    });
    inspector.addText('Name', () -> newAnimName, v -> newAnimName = v);
    inspector.addNote('FNF names: idle, singLEFT, singDOWN, singUP, singRIGHT, singLEFTmiss..., hey, firstDeath, deathLoop, deathConfirm.');
    inspector.addButtons([{caption: 'Add animation', fn: addAnimation}]);
  }

  function inspectNew():Void
  {
    inspector.addHeader('New character');
    inspector.addNote('From a Sparrow sprite sheet (PNG + XML from Adobe Animate or a packer). The files are copied into the mod and the animations are named from their frame prefixes (idle, singLEFT...).');
    inspector.addText('New character id', () -> newCharId, v -> newCharId = v.trim());
    inspector.addButtons([{caption: 'Choose sprite sheet...', fn: () -> confirmDiscard(newFromSheet)}]);
    inspector.addHeader('Save a copy');
    inspector.addText('Save as id', () -> saveAsId, v -> saveAsId = EditorFiles.safeId(v));
    inspector.addButtons([{caption: 'Save As', fn: () ->
      {
        if (saveAsId == '') return;
        var old = charId;
        charId = saveAsId;
        saveAsId = '';
        doSave();
        trace('[GOLDEN EDITOR] Character Editor: "$old" saved as "$charId"');
        rebuildBrowser();
        inspectorDirty = true;
      }}]);
    inspector.addHeader('Other');
    inspector.addNote('Animation Studio: build characters from body-part images (toolbar: Open in Animation Studio).');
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

  override function editorKeys():Void
  {
    if (FlxG.keys.justPressed.SPACE) playAnim();
    var ctrl = FlxG.keys.pressed.CONTROL;
    if (!ctrl && FlxG.keys.justPressed.W) cycleAnim(-1);
    if (!ctrl && FlxG.keys.justPressed.S) cycleAnim(1);
    if (!ctrl && FlxG.keys.pressed.E) camWorld.zoom = Math.min(4, camWorld.zoom * 1.02);
    if (!ctrl && FlxG.keys.pressed.Q) camWorld.zoom = Math.max(0.1, camWorld.zoom / 1.02);
    var pan = 600 * FlxG.elapsed / camWorld.zoom;
    if (FlxG.keys.pressed.J) camWorld.scroll.x -= pan;
    if (FlxG.keys.pressed.L) camWorld.scroll.x += pan;
    if (FlxG.keys.pressed.I) camWorld.scroll.y -= pan;
    if (FlxG.keys.pressed.K) camWorld.scroll.y += pan;
    var a = animData();
    if (a == null) return;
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
    if (inspectorDirty) rebuildInspector();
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
      char.x = 989.5 - char.width / 2 + data.offsets[0];
      char.y = 885.0 - char.height + data.offsets[1];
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
        inspectorDirty = true;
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
