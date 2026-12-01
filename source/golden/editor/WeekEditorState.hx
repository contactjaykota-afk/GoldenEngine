package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.song.SongRegistry;
import funkin.data.story.level.LevelRegistry;
import golden.editor.EditorUI;

using StringTools;

/**
 * Golden Engine — Week Editor. Edits FNF story weeks (data/levels/<id>.json, the format Story Mode
 * reads) with a live story-menu preview: name, title graphic, background colour, menu characters
 * (props), songs (add/remove/reorder), visibility, and an unlock requirement (Golden:
 * data/golden/weeks.json, checked by Level.isUnlocked). Saved into the target mod.
 */
class WeekEditorState extends GoldenEditorState
{
  static var rulesCache:Null<Dynamic> = null;

  /** Golden unlock rules: { "<level id>": { "requires": "<level id>" } } merged from enabled mods. */
  public static function isLevelUnlocked(levelId:String):Bool
  {
    if (rulesCache == null)
    {
      rulesCache = {};
      var path = Paths.json('golden/weeks');
      if (Assets.exists(path))
      {
        try
          rulesCache = haxe.Json.parse(Assets.getText(path))
        catch (e:Dynamic)
          trace('[GOLDEN] Invalid $path: $e');
      }
    }
    var r:Dynamic = Reflect.field(rulesCache, levelId);
    if (r == null || r.requires == null || r.requires == '') return true;
    // Checked against the saved scores directly: FNF builds define UNLOCK_EVERYTHING, which makes
    // Save.hasBeatenLevel() always true.
    for (d in ['easy', 'normal', 'hard', 'erect', 'nightmare'])
    {
      var sc = funkin.save.Save.instance.getLevelScore(r.requires, d);
      if (sc != null && sc.score > 0) return true;
    }
    return false;
  }

  public static function clearRules():Void
    rulesCache = null;

  var levelId:String = 'new-week';
  var level:Dynamic;
  var requires:String = '';
  var preview:FlxSpriteGroup;


  var addSongChoice:String = 'bopeebo';
  var inspectorDirty:Bool = true;

  static final PROPS:Array<String> = ['(none)', 'bf', 'dad', 'gf', 'mom', 'darnell'];

  public function new()
  {
    super('Week Editor');
  }

  // Psych Engine layout (user direction 2026-11-30: like Psych Engine's week editor)
  override function floatingUI():Bool
    return true;

  // Psych's week editor: no side panels, no key list; the boxes are placed by hand
  override function floatTools():Bool
    return false;

  override function showShortcutHelp():Bool
    return false;

  // the preview is the story menu at its real size: no pan / zoom
  override public function mouseInWorkspace():Bool
    return false;

  var weekBox:PsychBox;
  var bottomBox:PsychBox;

  override function buildEditor():Void
  {
    preview = new FlxSpriteGroup();
    add(preview);
    camWorld.zoom = 1;
    camWorld.scroll.set(0, 0);
    newWeek(); // first: the boxes read the week while they are built

    // bottom-centre buttons (Psych: Load Week / Freeplay / Save Week)
    bottomBox = box(new PsychBox('weekbuttons', 384, FlxG.height - 52, 512, 24, ['Buttons'], true));
    bottomBox.dropButton('Buttons', 0, 0, 160, 'Load Week', () -> ['+ New week'].concat(LevelRegistry.instance.listEntryIds()),
      v -> confirmDiscard(() -> v == '+ New week' ? newWeek() : loadWeek(v)), null, 'Open another week (or start a new one)');
    bottomBox.button('Buttons', 176, 0, 160, 'Story Mode', openStory, 'Save, reload and open Story Mode');
    bottomBox.button('Buttons', 352, 0, 160, 'Save Week', doSave, 'Save into the target mod (Ctrl+S)');

    // the Week / Lock box (bottom-right)
    weekBox = box(new PsychBox('week', FlxG.width - 262, FlxG.height - 330, 250, 300, ['Lock', 'Week']));
    var b = weekBox;
    b.onTab = t -> trace('[GOLDEN EDITOR] Week Editor: tab "$t"');
    b.label('Week', 10, 6, 'Songs:');
    b.field('Week', 10, 22, 208, () -> (level.songs : Array<String>).join(', '), v ->
    {
      level.songs = [for (s in v.split(',')) if (s.trim() != '') s.trim().toLowerCase()];
      changed();
    }, 'Songs');
    b.dropdown('Week', 222, 22, 18, () ->
    {
      var ids = SongRegistry.instance.listEntryIds();
      ids.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      return ids;
    }, () -> '', v ->
    {
      (level.songs : Array<String>).push(v);
      trace('[GOLDEN EDITOR] Week Editor: song "$v" added');
      changed();
    }, 'Add song');
    b.label('Week', 10, 46, 'Characters:');
    for (s in 0...3)
      b.field('Week', 10 + s * 77, 62, 72, () -> propName(s), v -> setProp(s, v.trim()), ['Opponent', 'Player', 'Girlfriend'][s]);
    b.label('Week', 10, 88, 'Background Asset:');
    b.field('Week', 10, 104, 230, () -> level.background ?? '', v ->
    {
      level.background = v.trim();
      changed();
    }, 'Background');
    b.label('Week', 10, 130, 'Display Name:');
    b.field('Week', 10, 146, 230, () -> level.name ?? '', v ->
    {
      level.name = v;
      changed();
    }, 'Name');
    b.label('Week', 10, 172, 'Title Graphic:');
    b.field('Week', 10, 188, 230, () -> level.titleAsset ?? '', v ->
    {
      level.titleAsset = v.trim();
      changed();
    }, 'Title graphic');
    b.label('Week', 10, 214, 'Week File:');
    b.field('Week', 10, 230, 150, () -> levelId, v ->
    {
      levelId = EditorFiles.safeId(v);
      changed();
    }, 'Week ID');
    b.check('Week', 10, 256, 'Hide Week from Story Mode?', () -> level.visible != true, v ->
    {
      level.visible = !v;
      changed();
    });
    b.label('Week', 10, 280, 'Background: #RRGGBB or an image key', 0xFFCFCFCF);

    b.label('Lock', 10, 6, 'Locked until this week is beaten:');
    b.dropdown('Lock', 10, 22, 230, () -> ['(none)'].concat(LevelRegistry.instance.listEntryIds().filter(x -> x != levelId)),
      () -> requires == '' ? '(none)' : requires, v ->
      {
        requires = v == '(none)' ? '' : v;
        changed();
      }, 'Requires beating');
    b.label('Lock', 10, 48, 'Difficulties come from each song\n(set in the Chart Editor).', 0xFFCFCFCF);
    b.liveLabel('Lock', 10, 92, 230, () -> 'Saving into: ' + (EditorFiles.target() ?? '(no mod)'));
    b.button('Lock', 10, 110, 112, 'Change Mod', cycleTarget, 'Mod the editor saves into (click to cycle)');
    b.button('Lock', 10, 146, 112, 'Editors', () ->
    {
      exitTarget = 'hub';
      leave();
    }, 'Back to the Editors list');
    b.button('Lock', 128, 146, 112, 'Main Menu', () ->
    {
      exitTarget = 'menu';
      leave();
    }, 'Back to the main menu (Esc)');
    b.selectTab('Week');
  }

  function propName(s:Int):String
  {
    var props:Array<Dynamic> = level?.props ?? [];
    var p = props[s];
    return p == null ? '' : Std.string(p.assetPath).split('/').pop();
  }

  function setProp(s:Int, v:String):Void
  {
    var props:Array<Dynamic> = (level.props : Array<Dynamic>).copy();
    while (props.length <= s)
      props.push(null);
    props[s] = v == '' ? null : prop(v, [100, 150, 200][s], [60, 80, 80][s]);
    level.props = props.filter(x -> x != null);
    trace('[GOLDEN EDITOR] Week Editor: ${['opponent', 'player', 'girlfriend'][s]} "$v"');
    changed();
  }

  override function onTargetChanged():Void
    inspectorDirty = true;

  function confirmDiscard(fn:Void->Void):Void
  {
    if (!dirty) fn();
    else
      openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved changes to "$levelId"?', fn));
  }

  function newWeek():Void
  {
    var n = 1;
    while (LevelRegistry.instance.hasEntry('custom-week$n'))
      n++;
    levelId = 'custom-week$n';
    level = {
      version: '1.0.0',
      name: 'CUSTOM WEEK $n',
      titleAsset: 'storymenu/titles/week1',
      props: [prop('dad', 100, 60), prop('bf', 150, 80), prop('gf', 200, 80)],
      background: '#F9CF51',
      visible: true,
      songs: ['bopeebo']
    };
    requires = '';
    resetHistory();
    inspectorDirty = true;
    refreshPreview();
    trace('[GOLDEN EDITOR] Week Editor: new week "$levelId"');
  }

  function loadWeek(id:String):Void
  {
    var path = Paths.json('levels/$id');
    try
    {
      level = haxe.Json.parse(Assets.getText(path));
    }
    catch (e:Dynamic)
    {
      notify('Could not read $path: $e', 0xFFFF5C5C);
      return;
    }
    levelId = id;
    if (level.visible == null) level.visible = true;
    clearRules();
    isLevelUnlocked(id);
    var r:Dynamic = Reflect.field(rulesCache, id);
    requires = r != null && r.requires != null ? r.requires : '';
    resetHistory();
    inspectorDirty = true;
    refreshPreview();
    trace('[GOLDEN EDITOR] Week Editor: opened "$id" (${level.songs.length} songs)');
  }

  static function prop(name:String, ox:Float, oy:Float):Dynamic
  {
    var anims:Array<Dynamic> = name == 'gf' ? [
      {name: 'danceLeft', prefix: 'idle0', frameIndices: [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]},
      {name: 'danceRight', prefix: 'idle0', frameIndices: [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]}
    ] : [{name: 'idle', prefix: 'idle0', frameRate: 24}];
    if (name == 'bf') anims.push({name: 'confirm', prefix: 'confirm0', frameRate: 24});
    return {assetPath: 'storymenu/props/$name', scale: 1.0, offsets: [ox, oy], animations: anims};
  }

  override function serialize():String
    return haxe.Json.stringify({id: levelId, level: level, requires: requires});

  override function deserialize(s:String):Void
  {
    var d:Dynamic = haxe.Json.parse(s);
    levelId = d.id;
    level = d.level;
    requires = d.requires;
    inspectorDirty = true;
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  override function save():Null<String>
  {
    var songs:Array<String> = level.songs;
    if (songs.length == 0) return 'A week needs at least one song.';
    for (s in songs)
      if (SongRegistry.instance.fetchEntry(s) == null) return 'Song "$s" does not exist.';
    var mod = EditorFiles.target();
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/levels/$levelId.json', mod), level);
    if (err != null) return err;
    // unlock rules (merged with the mod's existing file)
    var rp = EditorFiles.modPath('data/golden/weeks.json', mod);
    var rules:Dynamic = EditorFiles.exists(rp) ? (EditorFiles.loadJson(rp) ?? {}) : {};
    if (requires == '') Reflect.deleteField(rules, levelId) else Reflect.setField(rules, levelId, {requires: requires});
    err = EditorFiles.saveJson(rp, rules);
    if (err != null) return err;
    clearRules();
    EditorFiles.reloadGameContent();
    trace('[GOLDEN EDITOR] Week Editor: saved "$levelId" (registered: ${LevelRegistry.instance.hasEntry(levelId)}, unlocked: ${isLevelUnlocked(levelId)})');
    return null;
  }

  function openStory():Void
  {
    if (dirty) doSave();
    trace('[GOLDEN EDITOR] Week Editor: opening Story Mode');
    leaving = true;
    FlxG.switchState(() -> new funkin.ui.story.StoryMenuState());
  }

  override function rebuildPreview():Void
  {
    if (preview == null || level == null) return;
    preview.forEach(s -> s.destroy());
    preview.clear();
    preview.add(EditorUI.rect(0, 0, FlxG.width, FlxG.height, 0xFF000000));
    var bg = Std.string(level.background ?? '#F9CF51');
    var band = new FlxSprite(0, 56);
    var imagePath = bg.startsWith('#') ? null : Paths.image(bg);
    if (imagePath != null && Assets.exists(imagePath)) band.loadGraphic(imagePath);
    else
    {
      band.makeGraphic(FlxG.width, 400, FlxColor.WHITE);
      band.color = FlxColor.fromString(bg) ?? 0xFFF9CF51;
    }
    preview.add(band);
    var props:Array<Dynamic> = level.props ?? [];
    for (i in 0...props.length)
    {
      var pd = props[i];
      var path:String = pd.assetPath;
      if (path == null || !Assets.exists(Paths.image(path))) continue;
      var s = new FlxSprite();
      var xml = Paths.file('images/$path.xml');
      if (Assets.exists(xml))
      {
        s.frames = Paths.getSparrowAtlas(path);
        var a:Array<Dynamic> = pd.animations;
        if (a != null && a.length > 0)
        {
          s.animation.addByPrefix('preview', a[0].prefix, 24, true);
          s.animation.play('preview');
        }
      }
      else
        s.loadGraphic(Paths.image(path));
      s.scale.set(pd.scale ?? 1.0, pd.scale ?? 1.0);
      s.updateHitbox();
      var off:Array<Float> = pd.offsets ?? [0.0, 0.0];
      s.x = (FlxG.width * 0.25) * (1 + i) - 150 + off[0];
      s.y = 56 + off[1];
      preview.add(s);
    }
    var title = Std.string(level.titleAsset ?? '');
    if (title != '' && Assets.exists(Paths.image(title)))
    {
      var t = new FlxSprite().loadGraphic(Paths.image(title));
      t.x = (FlxG.width - t.width) / 2;
      t.y = 480;
      preview.add(t);
    }
    var name = new FlxText(FlxG.width - 600, 10, 590, Std.string(level.name ?? '').toUpperCase(), 32);
    name.setFormat(Paths.font('vcr.ttf'), 32, 0xFFB3B3B3, RIGHT);
    preview.add(name);
    var tracks = new FlxText(40, 500, 400, 'TRACKS\n\n' + (level.songs : Array<String>).map(s -> s.toUpperCase()).join('\n'), 32);
    tracks.setFormat(Paths.font('vcr.ttf'), 32, 0xFFE55777, CENTER);
    preview.add(tracks);
    if (requires != '')
    {
      var lock = new FlxText(0, 440, FlxG.width, 'LOCKED UNTIL "${requires.toUpperCase()}" IS BEATEN', 24);
      lock.setFormat(Paths.font('vcr.ttf'), 24, 0xFFFFC83D, CENTER);
      preview.add(lock);
    }
  }

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    weekBox.refresh();
  }

  function moveSong(i:Int, d:Int):Void
  {
    var songs:Array<String> = level.songs;
    var j = i + d;
    if (j < 0 || j >= songs.length) return;
    var t = songs[i];
    songs[i] = songs[j];
    songs[j] = t;
    changed();
    inspectorDirty = true;
  }

  override public function changed(?what:String):Void
  {
    super.changed(what);
    inspectorDirty = true;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (inspectorDirty) rebuildInspector();
  }
}
