package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.data.song.SongRegistry;
import funkin.play.character.BaseCharacter;
import funkin.util.FileUtil;
import golden.editor.EditorUI;

using StringTools;

/**
 * Golden Engine — Game Over Editor. Opens with the default setup ready to customise; optional
 * per-song setups. Saved as data/golden/gameover.json in the target mod and used by FNF's Game Over
 * screen (see golden.GoldenGameOver). Custom music goes in the mod's music folder (Import music...).
 */
class GameOverEditorState extends GoldenEditorState
{
  var cfg:Dynamic;
  var current:String = 'default';
  var browser:Browser;
  var inspector:Inspector;
  var inspectorDirty:Bool = true;
  var preview:FlxSpriteGroup;
  var previewChar:Null<BaseCharacter> = null;
  var music:Null<FunkinSound> = null;
  var assignSong:String = 'bopeebo';
  var library:Null<Array<GameOverAssets.GameOverAsset>> = null;
  var libThumbs:Map<String, openfl.display.BitmapData> = [];
  var libraryOpened:Bool = false;

  /** Put a library asset into the mod and use it in the current setup. */
  function useAsset(id:String):Void
  {
    var a = library.find(x -> x.id == id);
    if (a == null) return;
    var key = 'gameover/library/$id';
    var path = EditorFiles.modPath('images/$key.png');
    if (path == null)
    {
      notify('No mod to save into.', 0xFFFF5C5C);
      return;
    }
    if (!EditorFiles.exists(path))
    {
      var b = a.make();
      var err = EditorFiles.saveBytes(path, golden.editor.anim.RigExport.png(b));
      b.dispose();
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      EditorFiles.reloadGameContent();
    }
    var s:Dynamic = setup();
    switch (a.kind)
    {
      case 'retry': s.retryImage = key;
      case 'title': s.titleImage = key;
      case 'background': s.backgroundImage = key;
      default: s.overlayImage = key;
    }
    changed();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Game Over Editor: library ${a.kind} "$id" used in setup "$current"');
    notify('Using "${a.label}" (images/$key.png in the mod). Adjust it on the right.');
  }
  var assignSetup:String = 'default';

  public function new()
    super('Game Over Editor');

  // Psych Engine layout: floating grey boxes over a full-window preview (user direction 2026-11-30)
  override function floatingUI():Bool
    return true;

  override function buildEditor():Void
  {
    preview = new FlxSpriteGroup();
    add(preview);
    var path = EditorFiles.modPath('data/golden/gameover.json');
    cfg = path != null && EditorFiles.exists(path) ? EditorFiles.loadJson(path) : null;
    if (cfg == null) cfg = golden.GoldenGameOver.defaultConfig();
    if (cfg.setups == null) cfg.setups = {};
    if (cfg.songs == null) cfg.songs = {};
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM, 44));
    browser.onSelect = it ->
    {
      if (it.data.asset != null)
      {
        useAsset(it.data.asset);
        return;
      }
      current = it.data.name;
      inspectorDirty = true;
      refreshPreview();
      trace('[GOLDEN EDITOR] Game Over Editor: setup "$current" selected');
    };
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('New Setup', newSetup, 'Add another Game Over setup');
    addTool('Play Death', () -> playPreview(false), 'Preview the death animation and music');
    addTool('Retry', () -> playPreview(true), 'Preview the retry (confirm) animation and end music');
    camWorld.zoom = floatingUI() ? 0.5 : 0.6;
    centerWorkspaceOn(FlxG.width / 2, FlxG.height / 2);
    rebuildBrowser();
    resetHistory();
    trace('[GOLDEN EDITOR] Game Over Editor: default setup loaded');
  }

  function setup():Dynamic
    return current == 'default' ? Reflect.field(cfg, 'default') : Reflect.field(cfg.setups, current);

  function setupNames():Array<String>
    return ['default'].concat(Reflect.fields(cfg.setups));

  function rebuildBrowser():Void
  {
    var items:Array<BrowserItem> = [];
    for (n in setupNames())
      items.push({folder: 'Setups', label: n == 'default' ? 'Default (all songs)' : n, data: {name: n}});
    for (song in Reflect.fields(cfg.songs))
      items.push({folder: 'Song assignments', label: '$song -> ${Reflect.field(cfg.songs, song)}', data: {name: Reflect.field(cfg.songs, song)}});
    if (library == null)
    {
      library = GameOverAssets.all();
      var t0 = haxe.Timer.stamp();
      for (a in library)
      {
        var b = a.make();
        libThumbs.set(a.id, GameOverAssets.thumb(b, 44));
        b.dispose();
      }
      trace('[GOLDEN EDITOR] Game Over Editor: asset library ready (${library.length} assets, ${Math.round((haxe.Timer.stamp() - t0) * 1000)} ms)');
    }
    var folderOf = ['retry' => 'Library: retry buttons', 'title' => 'Library: titles', 'background' => 'Library: backgrounds', 'overlay' => 'Library: overlays'];
    for (a in library)
      items.push({folder: folderOf.get(a.kind), label: a.label, thumb: libThumbs.get(a.id), data: {asset: a.id}});
    browser.setItems(items);
    for (f in folderOf)
      if (!libraryOpened) browser.collapse(f);
    libraryOpened = true;
  }

  function newSetup():Void
  {
    var n = 1;
    while (Reflect.field(cfg.setups, 'setup$n') != null)
      n++;
    var s = golden.GoldenGameOver.defaultSetup();
    Reflect.setField(cfg.setups, 'setup$n', s);
    current = 'setup$n';
    changed();
    rebuildBrowser();
    inspectorDirty = true;
    notify('Setup "setup$n" created. Turn on "Per-song setups" and assign it to songs.');
  }

  override function serialize():String
    return haxe.Json.stringify(cfg) + '\n#' + current;

  override function deserialize(s:String):Void
  {
    var i = s.lastIndexOf('\n#');
    cfg = haxe.Json.parse(s.substr(0, i));
    current = s.substr(i + 2);
    if (setup() == null) current = 'default';
    rebuildBrowser();
    inspectorDirty = true;
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  override function save():Null<String>
  {
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/golden/gameover.json'), cfg);
    if (err == null) EditorFiles.reloadGameContent();
    return err;
  }

  override function rebuildPreview():Void
  {
    if (preview == null) return;
    var s:Dynamic = setup();
    if (s == null) return;
    preview.forEach(x -> if (x != previewChar) x.destroy());
    preview.clear();
    var bg = EditorUI.rect(-200, -200, FlxG.width + 400, FlxG.height + 400, FlxColor.fromString(s.background ?? '#000000') ?? FlxColor.BLACK);
    preview.add(bg);
    var img:String = s.backgroundImage ?? '';
    if (img != '' && Assets.exists(Paths.image(img)))
    {
      var spr = new FlxSprite().loadGraphic(Paths.image(img));
      spr.setGraphicSize(FlxG.width, FlxG.height);
      spr.updateHitbox();
      spr.alpha = s.backgroundAlpha ?? 1.0;
      preview.add(spr);
    }
    var charId:String = (s.character ?? '') == '' ? 'bf' : s.character;
    if (previewChar == null || previewChar.characterId != charId)
    {
      if (previewChar != null) previewChar.destroy();
      previewChar = CharacterDataParser.fetchCharacter(charId);
      if (previewChar == null) notify('Character "$charId" not found.', 0xFFFF5C5C);
    }
    if (previewChar != null)
    {
      previewChar.x = FlxG.width / 2 - previewChar.width / 2;
      previewChar.y = FlxG.height - previewChar.height - 60;
      preview.add(previewChar);
      if (previewChar.hasAnimation('deathLoop')) previewChar.playAnimation('deathLoop', true);
    }
    for (sp in golden.GoldenGameOver.extraSprites(s))
      preview.add(sp);
    var text:String = s.text ?? '';
    if (text != '')
    {
      var t = new FlxText(0, FlxG.height - 140, FlxG.width, text, 40);
      t.setFormat(Paths.font('vcr.ttf'), 40, FlxColor.fromString(s.textColor ?? '#FFFFFF') ?? FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
      preview.add(t);
    }
    var z:Float = s.cameraZoom ?? 1.0;
    camWorld.zoom = (floatingUI() ? 0.5 : 0.6) * (z > 0 ? z : 1);
  }

  function playPreview(retry:Bool):Void
  {
    var s:Dynamic = setup();
    if (previewChar != null)
    {
      var a = retry ? 'deathConfirm' : 'firstDeath';
      if (previewChar.hasAnimation(a)) previewChar.playAnimation(a, true);
      else
        notify('"${previewChar.characterId}" has no "$a" animation.', 0xFFFFB347);
    }
    music?.stop();
    var key:String = retry ? (s.musicEnd ?? '') : (s.music ?? '');
    var path = key != '' ? Paths.music(key) : Paths.music(retry ? 'gameplay/gameover/gameOverEnd' : 'gameplay/gameover/gameOver');
    if (!Assets.exists(path))
    {
      notify('Music not found: $path', 0xFFFF5C5C);
      return;
    }
    music = FunkinSound.load(path, 0.8, !retry, false, false, false, null, null, true);
    music?.play();
    trace('[GOLDEN EDITOR] Game Over preview: ${retry ? "retry" : "death"} ($path)');
  }

  /** Copy your own PNG into images/gameover/custom/ and use it for a picture slot. */
  function importPicture(field:String):Void
  {
    #if sys
    var s:Dynamic = setup();
    FileUtil.browseForFile('Game Over picture (PNG)', [FileUtil.FILE_FILTER_PNG], file ->
    {
      var name = EditorFiles.safeId(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(file.fullPath)));
      var key = 'gameover/custom/$name';
      var err = EditorFiles.saveBytes(EditorFiles.modPath('images/$key.png'), sys.io.File.getBytes(file.fullPath));
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      EditorFiles.reloadGameContent();
      Reflect.setField(s, field, key);
      changed();
      inspectorDirty = true;
      trace('[GOLDEN EDITOR] Game Over Editor: imported $field images/$key.png');
    }, () -> {});
    #end
  }

  function importMusic():Void
  {
    #if sys
    var s:Dynamic = setup();
    FileUtil.browseForFile('Game Over music (.ogg)', [FileUtil.FILE_FILTER_OGG], file ->
    {
      var name = EditorFiles.safeId(haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(file.fullPath)));
      var dest = EditorFiles.modPath('music/$name.ogg');
      var err = EditorFiles.saveBytes(dest, sys.io.File.getBytes(file.fullPath));
      if (err != null)
      {
        notify(err, 0xFFFF5C5C);
        return;
      }
      s.music = name;
      changed();
      inspectorDirty = true;
      notify('Music imported as music/$name.ogg (reload happens on Save).');
    }, () -> {});
    #end
  }

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    var s:Dynamic = setup();
    if (s == null) return;
    inspector.addHeader('Setup: $current');
    if (current != 'default')
    {
      inspector.addText('Setup name', () -> current, v ->
      {
        var n = EditorFiles.safeId(v);
        if (n == current || n == 'default' || Reflect.field(cfg.setups, n) != null) return;
        Reflect.setField(cfg.setups, n, s);
        Reflect.deleteField(cfg.setups, current);
        for (song in Reflect.fields(cfg.songs))
          if (Reflect.field(cfg.songs, song) == current) Reflect.setField(cfg.songs, song, n);
        current = n;
        changed();
        rebuildBrowser();
        inspectorDirty = true;
      });
    }
    function asset(label:String, field:String, note:String)
    {
      inspector.addText(label, () -> Std.string(Reflect.field(s, field) ?? ''), v ->
      {
        Reflect.setField(s, field, v.trim());
        changed();
      });
      inspector.addButtons([{caption: 'Remove $label', fn: () ->
        {
          Reflect.setField(s, field, field == 'background' ? '#000000' : '');
          changed();
          inspector.refresh();
          notify('$label removed (FNF default used).');
        }, tooltip: note}]);
    }
    asset('Character', 'character', 'Empty = the player character');
    asset('Music', 'music', 'music/<key>.ogg; empty = FNF game over music');
    inspector.addButtons([{caption: 'Import music...', fn: importMusic}]);
    asset('Retry music', 'musicEnd', 'Played when retrying');
    asset('Death sound', 'sound', 'sounds/<key>.ogg; empty = FNF sound');
    asset('Background', 'background', 'Colour #RRGGBB');
    asset('Background image', 'backgroundImage', 'images/<key>.png');
    inspector.addNumber('Image opacity', () -> s.backgroundAlpha ?? 1.0, v ->
    {
      s.backgroundAlpha = v;
      changed();
    }, 0.05, 0, 1);
    inspector.addNumber('Camera zoom', () -> s.cameraZoom ?? 1.0, v ->
    {
      s.cameraZoom = v;
      changed();
    }, 0.05, 0.2, 4);
    inspector.addHeader('Pictures (from the library on the left, or your own images/...)');
    inspector.addButtons([
      {caption: 'Import retry...', fn: () -> importPicture('retryImage'), tooltip: 'Use your own PNG as the retry button'},
      {caption: 'Import title...', fn: () -> importPicture('titleImage')},
      {caption: 'Import overlay...', fn: () -> importPicture('overlayImage')}
    ]);
    inspector.addButtons([{caption: 'Import background picture...', fn: () -> importPicture('backgroundImage')}]);
    asset('Retry button', 'retryImage', 'images/<key>.png; it pulses on the Game Over screen');
    inspector.addNumber('Retry X', () -> s.retryX ?? 640.0, v -> edit(() -> s.retryX = v), 10);
    inspector.addNumber('Retry Y', () -> s.retryY ?? 600.0, v -> edit(() -> s.retryY = v), 10);
    inspector.addNumber('Retry size', () -> s.retryScale ?? 1.0, v -> edit(() -> s.retryScale = v), 0.05, 0.1, 5);
    asset('Title', 'titleImage', 'Big picture at the top (GAME OVER...)');
    inspector.addNumber('Title Y', () -> s.titleY ?? 110.0, v -> edit(() -> s.titleY = v), 10);
    inspector.addNumber('Title size', () -> s.titleScale ?? 1.0, v -> edit(() -> s.titleScale = v), 0.05, 0.1, 5);
    asset('Overlay', 'overlayImage', 'Full-screen picture on top (vignette, scanlines...)');
    inspector.addNumber('Overlay opacity', () -> s.overlayAlpha ?? 1.0, v -> edit(() -> s.overlayAlpha = v), 0.05, 0, 1);
    asset('Text', 'text', 'Shown at the bottom');
    inspector.addText('Text colour', () -> s.textColor ?? '#FFFFFF', v ->
    {
      s.textColor = v;
      changed();
    });
    if (current != 'default') inspector.addButtons([{caption: 'Delete setup', fn: () -> openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Delete setup "$current"?', () ->
      {
        Reflect.deleteField(cfg.setups, current);
        for (song in Reflect.fields(cfg.songs))
          if (Reflect.field(cfg.songs, song) == current) Reflect.deleteField(cfg.songs, song);
        current = 'default';
        changed();
        rebuildBrowser();
        inspectorDirty = true;
      }))}]);
    inspector.addHeader('Songs');
    inspector.addToggle('Per-song setups', () -> cfg.perSong == true, v ->
    {
      cfg.perSong = v;
      changed();
    });
    inspector.addNote(cfg.perSong == true ? 'Songs listed below use their setup; others use Default.' : 'Off: every song uses Default.');
    inspector.addChoice('Song', () -> SongRegistry.instance.listEntryIds(), () -> assignSong, v -> assignSong = v);
    inspector.addChoice('Setup', setupNames, () -> assignSetup, v -> assignSetup = v);
    inspector.addButtons([{caption: 'Assign', fn: () ->
      {
        Reflect.setField(cfg.songs, assignSong, assignSetup);
        changed();
        rebuildBrowser();
        notify('$assignSong uses "$assignSetup".');
        trace('[GOLDEN EDITOR] Game Over Editor: $assignSong -> $assignSetup');
      }}, {caption: 'Unassign', fn: () ->
      {
        Reflect.deleteField(cfg.songs, assignSong);
        changed();
        rebuildBrowser();
      }}]);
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
    if (inspectorDirty) rebuildInspector();
  }

  override function destroy():Void
  {
    music?.stop();
    super.destroy();
    // the browser draws its own copies, so the library thumbnails are only ours to free
    for (b in libThumbs)
      b.dispose();
    libThumbs.clear();
  }
}
