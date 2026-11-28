package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.data.freeplay.album.AlbumRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageRegistry;
import golden.editor.EditorUI;

using StringTools;

/**
 * Golden Engine — Song Editor: how a song shows up in Freeplay and what it plays with. Edits the song's FNF
 * metadata (`data/songs/<id>/<id>-metadata.json`): name, artist, charter, album, difficulties and their
 * star ratings, Freeplay preview clip, characters, stage and note style. Saving writes a copy into the
 * target mod (the original stays untouched); Freeplay and gameplay read it like any song.
 * New songs (notes, audio) are made in the Chart Editor.
 */
class SongEditorState extends GoldenEditorState
{
  var songId:String = 'bopeebo';
  var meta:Dynamic;
  var browser:Browser;
  var inspector:Inspector;
  var inspectorDirty:Bool = true;
  var preview:FlxSpriteGroup;
  var newDiff:String = '';

  public function new()
    super('Song Editor');

  override function buildEditor():Void
  {
    preview = new FlxSpriteGroup();
    add(preview);
    browser = ui(new Browser(0, GoldenEditorState.TOP, leftW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    browser.onSelect = it -> confirmDiscard(() -> loadSong(it.data.id));
    inspector = ui(new Inspector(FlxG.width - rightW, GoldenEditorState.TOP, rightW, FlxG.height - GoldenEditorState.TOP - GoldenEditorState.BOTTOM));
    addTool('Open Freeplay', () ->
    {
      if (dirty) doSave();
      leaving = true;
      FlxG.switchState(() -> new funkin.ui.freeplay.FreeplayState());
    }, 'Save and open Freeplay');
    addTool('New song (Chart Editor)', () ->
    {
      leaving = true;
      FlxG.switchState(() -> new funkin.ui.debug.charting.ChartEditorState());
    }, 'New songs (audio + notes) are made in the Chart Editor');
    camWorld.zoom = (FlxG.width - leftW - rightW) / FlxG.width;
    centerWorkspaceOn(FlxG.width / 2, FlxG.height / 2);
    var items:Array<BrowserItem> = [];
    var ids = SongRegistry.instance.listEntryIds();
    ids.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    for (id in ids)
      items.push({folder: 'Songs', label: id, data: {id: id}});
    browser.setItems(items);
    loadSong('bopeebo');
  }

  function confirmDiscard(fn:Void->Void):Void
  {
    if (!dirty) fn();
    else
      openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved changes to "$songId"?', fn));
  }

  function loadSong(id:String):Void
  {
    var path = Paths.json('songs/$id/$id-metadata');
    if (!Assets.exists(path))
    {
      notify('No metadata for "$id".', 0xFFFF5C5C);
      return;
    }
    try
      meta = haxe.Json.parse(Assets.getText(path))
    catch (e:Dynamic)
    {
      notify('Could not read $path: $e', 0xFFFF5C5C);
      return;
    }
    songId = id;
    if (meta.playData == null) meta.playData = {};
    var pd:Dynamic = meta.playData;
    if (pd.difficulties == null) pd.difficulties = ['easy', 'normal', 'hard'];
    if (pd.ratings == null) pd.ratings = {};
    if (pd.characters == null) pd.characters = {player: 'bf', girlfriend: 'gf', opponent: 'dad'};
    resetHistory();
    inspectorDirty = true;
    refreshPreview();
    trace('[GOLDEN EDITOR] Song Editor: opened "$id" (${meta.songName}, album ${pd.album ?? "none"})');
  }

  override function serialize():String
    return haxe.Json.stringify({id: songId, m: meta});

  override function deserialize(s:String):Void
  {
    var o:Dynamic = haxe.Json.parse(s);
    songId = o.id;
    meta = o.m;
    inspectorDirty = true;
  }

  override function refreshPanels():Void
    inspectorDirty = true;

  override function save():Null<String>
  {
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/songs/$songId/$songId-metadata.json'), meta);
    if (err != null) return err;
    EditorFiles.reloadGameContent();
    trace('[GOLDEN EDITOR] Song Editor: saved "$songId" metadata (${meta.songName} by ${meta.artist})');
    return null;
  }

  /** Freeplay-style preview: album art, song name in FNF lettering, artist, difficulties with stars. */
  override function rebuildPreview():Void
  {
    if (preview == null || meta == null) return;
    preview.forEach(s -> s.destroy());
    preview.clear();
    var pd:Dynamic = meta.playData;
    var bg = EditorUI.rect(0, 0, FlxG.width, FlxG.height, 0xFF2A1F4A);
    preview.add(bg);
    var albumId:String = pd.album ?? '';
    if (albumId != '')
    {
      try
      {
        var album = AlbumRegistry.instance.fetchEntry(albumId);
        var key = album?.getAlbumArtAssetKey();
        if (key != null && Assets.exists(Paths.image(key)))
        {
          var art = new FlxSprite(FlxG.width - 560, 150).loadGraphic(Paths.image(key));
          art.setGraphicSize(420, 0);
          art.updateHitbox();
          art.angle = 8;
          art.antialiasing = true;
          preview.add(art);
        }
      }
      catch (e:Dynamic) {}
    }
    var name = new funkin.ui.AtlasText(80, 180, Std.string(meta.songName ?? songId).toUpperCase(), funkin.ui.AtlasText.AtlasFont.BOLD);
    preview.add(name);
    var by = new FlxText(84, 270, 600, 'by ${meta.artist ?? "?"}', 28);
    by.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
    preview.add(by);
    var y = 340.0;
    for (d in (pd.difficulties : Array<Dynamic>))
    {
      var r:Dynamic = Reflect.field(pd.ratings, d);
      var stars = r == null ? 0 : Std.int(Std.parseFloat(Std.string(r)));
      var t = new FlxText(84, y, 600, '${Std.string(d).toUpperCase()}   ' + [for (i in 0...Std.int(Math.min(stars, 20))) '*'].join(''), 26);
      t.setFormat(Paths.font('vcr.ttf'), 26, 0xFFFFC83D, LEFT, OUTLINE, FlxColor.BLACK);
      preview.add(t);
      y += 36;
    }
  }

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    var pd:Dynamic = meta.playData;
    inspector.addHeader('Song: $songId');
    inspector.addText('Song name', () -> meta.songName ?? '', v -> edit(() -> meta.songName = v));
    inspector.addText('Artist', () -> meta.artist ?? '', v -> edit(() -> meta.artist = v));
    inspector.addText('Charter', () -> meta.charter ?? '', v -> edit(() -> meta.charter = v));
    inspector.addHeader('Freeplay');
    inspector.addChoice('Album', () -> ['(none)'].concat(AlbumRegistry.instance.listEntryIds()), () -> pd.album ?? '(none)', v -> edit(() -> pd.album = v == '(none)' ? null : v));
    var diffs:Array<Dynamic> = pd.difficulties;
    for (d in diffs)
    {
      var dn = Std.string(d);
      inspector.addNumber('$dn stars', () -> Reflect.field(pd.ratings, dn) == null ? 0.0 : Std.parseFloat(Std.string(Reflect.field(pd.ratings, dn))),
        v -> edit(() -> Reflect.setField(pd.ratings, dn, Std.int(Math.max(0, v)))), 1, 0, 20);
    }
    inspector.addText('Difficulties', () -> diffs.join(', '), v -> edit(() ->
    {
      var list = [for (x in v.split(',')) if (x.trim() != '') x.trim().toLowerCase()];
      if (list.length > 0) pd.difficulties = list;
    }));
    inspector.addNote('A difficulty needs notes in the chart (Chart Editor) to be playable.');
    inspector.addNumber('Preview start (ms)', () -> pd.previewStart ?? 0.0, v -> edit(() -> pd.previewStart = Math.max(0, v)), 500);
    inspector.addNumber('Preview end (ms)', () -> pd.previewEnd ?? 15000.0, v -> edit(() -> pd.previewEnd = Math.max(0, v)), 500);
    inspector.addHeader('Plays with');
    var ch:Dynamic = pd.characters;
    var charIds = () -> CharacterDataParser.listCharacterIds();
    inspector.addChoice('Player', charIds, () -> ch.player ?? 'bf', v -> edit(() -> ch.player = v));
    inspector.addChoice('Opponent', charIds, () -> ch.opponent ?? 'dad', v -> edit(() -> ch.opponent = v));
    inspector.addChoice('Girlfriend', charIds, () -> ch.girlfriend ?? 'gf', v -> edit(() -> ch.girlfriend = v));
    inspector.addChoice('Stage', () -> StageRegistry.instance.listEntryIds(), () -> pd.stage ?? 'mainStage', v -> edit(() -> pd.stage = v));
    inspector.addChoice('Note style', () -> NoteStyleRegistry.instance.listEntryIds(), () -> pd.noteStyle ?? 'funkin', v -> edit(() -> pd.noteStyle = v));
    inspector.addHeader('Saved into', true);
    inspector.addNote('mods/<mod>/data/songs/$songId/$songId-metadata.json (a copy; the original stays). Songs are added to Story Mode in the Week Editor.');
  }

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
    inspector.refresh();
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (inspectorDirty) rebuildInspector();
  }
}
