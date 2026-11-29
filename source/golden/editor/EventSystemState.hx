package golden.editor;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import haxe.DynamicAccess;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;
import funkin.audio.FunkinSound;
import funkin.data.event.SongEventRegistry;
import funkin.data.song.SongRegistry;
import funkin.play.character.BaseCharacter;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.play.stage.Stage;
import funkin.data.stage.StageRegistry;
import golden.audio.UISound;
import golden.editor.EditorUI;
import golden.events.FxModel;
import golden.events.FxRuntime;

using StringTools;

/** FxHost for the Event System preview (the real stage + characters, scaled into the preview area). */
class PreviewFxHost implements FxHost
{
  var s:EventSystemState;

  public function new(s:EventSystemState)
    this.s = s;

  public function gameCam():FlxCamera
    return s.camWorld;

  public function hudCam():FlxCamera
    return s.camPreviewHUD;

  public function topCam():FlxCamera
    return s.camPreviewTop;

  public function addBehindCharacters(sp:FlxSprite):Void
  {
    if (s.stage != null)
    {
      sp.zIndex = 0;
      s.stage.add(sp);
      s.stage.refresh();
    }
    else
      s.add(sp);
  }

  public function addSprite(b:FlxBasic):Void
  {
    // Effects on the HUD / top cameras are screen-fixed in gameplay (scroll factor 0). The preview frames the
    // game screen by scrolling those cameras, so here they follow the camera (same place on the game screen).
    var sp = Std.downcast(b, FlxSprite);
    if (sp != null && sp.cameras != null && (sp.cameras.contains(s.camPreviewHUD) || sp.cameras.contains(s.camPreviewTop))) sp.scrollFactor.set(1, 1);
    s.add(b);
  }

  public function removeSprite(b:FlxBasic):Void
  {
    if (s.stage != null && s.stage.members != null && s.stage.members.contains(cast b)) s.stage.remove(cast b, true);
    else
      s.remove(b, true);
  }

  public function character(target:String):Null<FlxSprite>
    return s.characterFor(target);

  public function prop(name:String):Null<FlxSprite>
  {
    var o:Null<FlxSprite> = s.stage != null ? s.stage.getNamedProp(name) : null;
    return o ?? s.extrasProp(name);
  }

  public function playerStrums():Null<FlxSpriteGroup>
    return s.prevPlayerStrums;

  public function opponentStrums():Null<FlxSpriteGroup>
    return s.prevOpponentStrums;

  public function runNative(kind:String, value:Dynamic, time:Float):Void
    s.previewNative(kind, value);

  public function stepMs():Float
    return s.stepMs();
}

/**
 * Golden Engine — Event System (formerly Camera Editor): visual song editing.
 *
 * Pick a song: its chart (notes, sustains, FNF events), characters and stage load into a timeline.
 * Original tracks (notes, chart events) start LOCKED; unlock a track to edit it. Visual effects
 * (camera, zoom, shake, flashes, colour grading, overlays, text, jumpscares, note layout, sounds, Lua
 * calls) are added from the browser (click = at the playhead, or drag onto the timeline).
 *
 * Saving is non-destructive: effects go to `mods/<mod>/data/golden/events/<song>.json`; note/event
 * edits go to a copy of the chart in the mod (`data/songs/<song>/<song>-chart.json`), which the game
 * loads instead of the original. "Reset to Original" deletes those mod files. Gameplay plays the
 * effects through golden.events.GoldenFxModule and the chart through FNF itself.
 */
class EventSystemState extends GoldenEditorState
{
  // Timeline geometry (CapCut-style multitrack timeline at the bottom; its height can be dragged).
  static inline var NAME_W:Int = 200; // track header column
  static inline var HEAD:Int = 38; // timeline toolbar
  static inline var RULER:Int = 24;
  static inline var SCROLL_H:Int = 14;
  static inline var LANE_H:Int = 24; // one lane of clips (overlapping clips stack in lanes)
  static inline var COLLAPSED_H:Int = 16;
  static inline var NOTES_H:Int = 34;
  static inline var TRANSPORT_H:Int = 40; // play controls under the preview
  static inline var RAIL_W:Int = 62; // category rail of the asset browser
  static inline var RAIL_H:Int = 38;
  static inline var MIN_TL:Int = 190;
  static inline var MAX_TL:Int = 460;
  static var tlHeight:Int = 286;
  static var collapsedTracks:Map<String, Bool> = [];

  /** Kept while the bot preview runs, so the editor comes back as it was. */
  static var keep:Null<{song:String, diff:String, playhead:Float, pps:Float, scroll:Float}> = null;

  public var songId:String = 'bopeebo';
  public var difficulty:String = 'normal';
  public var fx:FxProject;
  /** Raw chart JSON (all difficulties), edited in place for notes/events. */
  var chart:Dynamic = null;
  var chartDirty:Bool = false;
  var bpm:Float = 100;
  var songLength:Float = 60000;

  public var playhead:Float = 0;
  var playing:Bool = false;
  var music:Null<FunkinSound> = null;
  var vocals:Null<funkin.audio.VoicesGroup> = null;
  /** Gameplay HUD of the preview: FNF strumlines with the song's notes, autoplay bot, health bar, score. */
  public var gameplay:Null<PreviewGameplay> = null;
  var curDiff:Null<funkin.play.song.Song.SongDifficulty> = null;
  var pps:Float = 80; // timeline pixels per second
  var scrollMs:Float = 0;
  var snap:String = 'beat';

  public var camPreviewHUD:FlxCamera;
  public var camPreviewTop:FlxCamera;
  public var stage:Null<Stage> = null;
  var chars:Map<String, BaseCharacter> = [];
  public var prevPlayerStrums:Null<FlxSpriteGroup> = null;
  public var prevOpponentStrums:Null<FlxSpriteGroup> = null;
  var runtime:FxRuntime;
  var host:PreviewFxHost;
  var lastBeat:Int = -1;
  var nextNote:Int = 0;

  var browser:TileBrowser;
  var inspector:Inspector;
  var tlGrid:FlxSprite;
  var tlBmp:BitmapData;
  var tlNames:Array<FlxText> = [];
  var tlRuler:Array<FlxText> = [];
  var tlInfo:FlxText;
  var tlDirty:Bool = true;
  var inspectorDirty:Bool = true;

  // selection
  var selFx:Null<Fx> = null;
  var selNotes:Array<Dynamic> = [];
  var selEvent:Null<Dynamic> = null;
  var drag:Null<{kind:String, startMs:Float, mx:Float, orig:Array<Float>, origDur:Float}> = null;
  var previewTop:Int = GoldenEditorState.TOP;
  var previewH:Int = 0;

  /**
   * Cutscene mode of the Event System (Timeline: Cutscene): the same timeline, saved to
   * data/golden/cutscenes/<song>.json, with its own clock; played before the song's countdown.
   */
  public var cutsceneMode(default, null):Bool = false;
  var cutLength:Float = 6000;
  var cutBefore:Bool = true;
  var clock:Float = 0;

  public function new(cutscene:Bool = false)
  {
    super(cutscene ? 'Event System (cutscene)' : 'Event System');
    cutsceneMode = cutscene;
    leftW = 304;
    rightW = 324;
  }

  /** The Event System is Golden's editing workspace: FNF black / charcoal / grey with gold accents. */
  override function editorTheme():String
    return 'studio';

  // ---- layout ------------------------------------------------------------------------------------

  function tlTop():Int
    return FlxG.height - GoldenEditorState.BOTTOM - tlHeight;

  function rowsList():Array<String>
  {
    // effect tracks in the editor's order, then the chart (notes and chart events) at the bottom
    var r = [];
    for (name in FxModel.TRACKS)
      if (!trackInfo(name).hidden) r.push(name);
    for (t in fx.tracks)
      if (!t.hidden && !r.contains(t.name) && !FxModel.LEGACY_TRACKS.contains(t.name) && t.name != 'Player notes' && t.name != 'Opponent notes'
        && t.name != 'Chart events') r.push(t.name);
    if (!cutsceneMode) for (n in ['Player notes', 'Opponent notes', 'Chart events'])
      r.push(n);
    return r;
  }

  function trackInfo(name:String):FxTrack
  {
    var t = fx.tracks.find(x -> x.name == name);
    if (t == null)
    {
      t = {name: name, locked: name == 'Player notes' || name == 'Opponent notes' || name == 'Chart events', hidden: false};
      fx.tracks.push(t);
    }
    return t;
  }

  /**
   * Switch between the song's events and its cutscene (same song and difficulty). Cutscenes are made here;
   * there is no separate Cutscene Editor. Unsaved changes are asked about first.
   */
  function switchTimeline():Void
  {
    var go = () ->
    {
      keep = {song: songId, diff: difficulty, playhead: 0, pps: pps, scroll: 0};
      var toCut = !cutsceneMode;
      trace('[GOLDEN EDITOR] Event System: timeline -> ${toCut ? "cutscene" : "song events"} ($songId)');
      FlxG.switchState(() -> new EventSystemState(toCut));
    };
    if (dirty)
    {
      openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('You have unsaved changes.\n\nSwitch without saving?', go));
      return;
    }
    go();
  }

  override function shortcutHelp():Array<String>
    return [
      'Space play / pause   Left / Right step   Home start',
      'S split   Ctrl+D duplicate   Ctrl+C / Ctrl+V copy / paste   Delete remove   F fit preview'
    ];

  // (the keys are listed on the inspector's start page; the preview stays clear)
  override function showShortcutHelp():Bool
    return false;

  override function buildEditor():Void
  {
    if (keep != null)
    {
      songId = keep.song;
      difficulty = keep.diff;
      pps = keep.pps;
      scrollMs = keep.scroll;
    }
    leftW = 304;
    rightW = 324;
    layoutPreviewRect();
    // The world camera shows the stage scaled into the preview monitor; HUD/top cameras too.
    camWorld.bgColor = 0xFF000000;
    // All preview cameras cover the whole window: zoom and scroll put the game into the preview monitor and
    // the panels around it cover the rest. (Flixel cameras smaller than the window with a zoom below 1 do not
    // render correctly here; the old preview showed only the middle of the stage because of it.)
    camPreviewHUD = new FlxCamera(0, 0, FlxG.width, FlxG.height, 1);
    camPreviewHUD.bgColor = 0;
    camPreviewTop = new FlxCamera(0, 0, FlxG.width, FlxG.height, 1);
    camPreviewTop.bgColor = 0;
    FlxG.cameras.remove(camUI, false);
    FlxG.cameras.add(camPreviewHUD, false);
    FlxG.cameras.add(camPreviewTop, false);
    FlxG.cameras.add(camUI, false);
    applyPreviewCameras(1);

    // ---- top toolbar (song tools; transport lives under the preview, edit tools on the timeline) ----
    addTool(cutsceneMode ? 'Song Events' : 'Cutscene', switchTimeline,
      cutsceneMode ? 'Back to the song\'s events (this song)' : 'Make or edit the cutscene that plays before this song');
    addTool('Bot Preview', botPreview, 'Save, then play the real song with a bot from the playhead (F9 returns)');
    addTool('Validate', validate, 'Check missing images/sounds and conflicting effects');
    addTool('Reset to Original', resetOriginal, 'Delete this song\'s edits from the mod (asks first)');

    // ---- panels: dark cards with a little gap around the preview monitor ----
    panelBgs = [];
    panelBgs.push(ui(EditorUI.rect(0, GoldenEditorState.TOP, leftW, 10, 0xFF101010)));
    panelBgs.push(ui(EditorUI.rect(FlxG.width - rightW, GoldenEditorState.TOP, rightW, 10, 0xFF101010)));
    // the centre around the preview monitor (the preview itself is the game cameras, drawn below the UI)
    for (i in 0...4)
      centreRects.push(ui(EditorUI.rect(0, 0, 10, 10, 0xFF0B0B0B)));
    for (i in 0...4)
      frameRects.push(ui(EditorUI.rect(0, 0, 10, 10, 0xFF2A2A2A)));

    // ---- asset browser: a vertical category rail (icon + name) next to a picture-tile browser ----
    for (i in 0...TABS.length)
    {
      var tab = TABS[i];
      var chip = new CategoryChip(5, GoldenEditorState.TOP + 6 + i * (RAIL_H + 3), RAIL_W - 8, RAIL_H, tab, TAB_SHORT[i], TAB_ICONS[i], TAB_COLORS[i], () -> setTab(tab));
      tabChips.set(tab, ui(chip));
    }
    tabChips.get(tab).selectedChip = true;
    ui(EditorUI.rect(RAIL_W, GoldenEditorState.TOP, 1, FlxG.height, 0xFF232323));
    var bTop = GoldenEditorState.TOP;
    browserTop = bTop;
    browser = ui(new TileBrowser(RAIL_W + 1, bTop, leftW - RAIL_W - 1, tlTop() - bTop - 4));
    browser.look = itemLook;
    browser.onSelect = it -> addFromBrowser(it, playhead, null);
    browser.onDragOut = onBrowserDrop;
    browser.onHover = onBrowserHover;
    browser.collapse('Color grades');
    browser.collapse('Text styles');
    inspector = ui(new Inspector(FlxG.width - rightW + 4, GoldenEditorState.TOP + 4, rightW - 8, tlTop() - GoldenEditorState.TOP - 10));

    // ---- transport bar under the preview ----
    transport = new FlxSpriteGroup();
    transportBg = EditorUI.roundRect(0, 0, 10, TRANSPORT_H - 6, 10, 0xFF181818);
    transport.add(transportBg);
    ui(transport);
    tbStart = ui(new EButton(0, 0, 30, 26, '|<', () -> setPlayhead(0), 'Go to the start (Home)'));
    tbBack = ui(new EButton(0, 0, 30, 26, '<', () -> setPlayhead(playhead - stepMs()), 'One step back (Left)'));
    playButton = ui(new EButton(0, 0, 92, 28, 'PLAY', togglePlay, 'Play / pause (Space)'));
    tbFwd = ui(new EButton(0, 0, 30, 26, '>', () -> setPlayhead(playhead + stepMs()), 'One step forward (Right)'));
    tbStop = ui(new EButton(0, 0, 30, 26, '[]', stopPlayback, 'Stop and go back to the start of the playback'));
    tlTime = ui(EditorUI.text(0, 0, 220, '', 16, EditorUI.TEXT));
    tlInfo = ui(EditorUI.text(0, 0, 150, '', 11, EditorUI.MUTED));
    tbGame = ui(new EButton(0, 0, 92, 24, 'Game view', fitPreview, 'Frame the preview like the game camera (F)'));
    tbZoomOut = ui(new EButton(0, 0, 26, 24, '-', () -> previewZoomTo(camWorld.zoom / 1.2), 'Zoom the preview out (wheel)'));
    tbZoomIn = ui(new EButton(0, 0, 26, 24, '+', () -> previewZoomTo(camWorld.zoom * 1.2), 'Zoom the preview in (wheel)'));

    // ---- timeline: toolbar, splitter, bitmap (ruler, track headers, clips, scrollbars), playhead ----
    tlPanel = ui(EditorUI.rect(0, 0, FlxG.width, 10, 0xFF0F0F0F));
    splitter = ui(EditorUI.rect(0, 0, FlxG.width, 4, 0xFF2A2A2A));
    splitterGrip = ui(EditorUI.roundRect(0, 0, 44, 4, 2, 0xFF5A5A5A));
    var tools:Array<{c:String, f:Void->Void, t:String, g:String}> = [
      {c: 'Undo', f: undo, t: 'Undo (Ctrl+Z)', g: 'rotate'}, {c: 'Redo', f: redo, t: 'Redo (Ctrl+Y)', g: 'rotate'},
      {c: 'Split', f: splitSelection, t: 'Split the selected effect at the playhead (S)', g: 'glitch'},
      {c: 'Dup', f: duplicateSelection, t: 'Duplicate selection (Ctrl+D)', g: 'image'},
      {c: 'Del', f: deleteSelection, t: 'Delete selection (Delete)', g: 'event'},
      {c: '+Event', f: addChartEvent, t: 'Add an FNF chart event at the playhead (Chart events track must be unlocked)', g: 'event'}
    ];
    for (b in tools)
    {
      var w = b.c.length * 8 + 22;
      tlButtons.push({b: ui(new EButton(0, 0, w, 24, b.c, b.f, b.t)), right: false});
    }
    var right:Array<{c:String, f:Void->Void, t:String}> = [
      {c: 'Fit', f: fitTimeline, t: 'Show the whole song'}, {c: 'Zoom +', f: () -> zoomTimeline(1.4), t: 'Timeline zoom in (Ctrl + wheel)'},
      {c: 'Zoom -', f: () -> zoomTimeline(1 / 1.4), t: 'Timeline zoom out (Ctrl + wheel)'},
      {c: 'Snap: beat', f: cycleSnap, t: 'Snap to beat / step / 0.1 s / off'}
    ];
    for (b in right)
    {
      var w = b.c.length * 8 + 22;
      var eb = ui(new EButton(0, 0, w, 24, b.c, b.f, b.t));
      if (b.c.startsWith('Snap')) snapButton = eb;
      tlButtons.push({b: eb, right: true});
    }
    tlSelInfo = ui(EditorUI.text(0, 0, 360, '', 12, EditorUI.MUTED));
    tlGrid = ui(new FlxSprite(0, 0));
    for (i in 0...24)
    {
      var t = ui(EditorUI.text(0, 0, NAME_W - 66, '', 11, EditorUI.TEXT));
      t.wordWrap = false;
      tlNames.push(t);
    }
    for (i in 0...80)
    {
      var lt = ui(EditorUI.text(0, 0, 60, '', 11, 0xFF120E18));
      lt.wordWrap = false;
      lt.visible = false;
      tlClips.push(lt);
    }
    for (i in 0...40)
      tlRuler.push(ui(EditorUI.text(0, 0, 70, '', 10, EditorUI.MUTED)));
    playLine = ui(EditorUI.rect(0, 0, 2, 10, 0xFFF5C542));
    playHead = ui(new FlxSprite().makeGraphic(13, 12, 0, true));
    var hs = new openfl.display.Shape();
    hs.graphics.beginFill(0xF5C542, 1);
    hs.graphics.moveTo(0, 0);
    hs.graphics.lineTo(13, 0);
    hs.graphics.lineTo(13, 6);
    hs.graphics.lineTo(6.5, 12);
    hs.graphics.lineTo(0, 6);
    hs.graphics.endFill();
    playHead.pixels.draw(hs, null, null, null, null, true);
    playHead.dirty = true;
    gizmo = ui(new FlxSprite().makeGraphic(4, 4, 0));
    gizmo.visible = false;
    relayout();

    host = new PreviewFxHost(this);
    loadSong(songId, difficulty);
    if (keep != null)
    {
      setPlayhead(keep.playhead);
      keep = null;
      trace('[GOLDEN EDITOR] Event System restored after the bot preview');
    }
    golden.GoldenPlayOverrides.clear();
  }

  /** The stage preview can be zoomed (wheel, Ctrl +/-) and panned (right/middle drag or Space + drag). */
  override public function mouseInWorkspace():Bool
  {
    var p = FlxG.mouse.getViewPosition(camUI);
    var r = p.x >= pvX && p.x < pvX + pvW && p.y >= pvY && p.y < pvY + pvH;
    p.put();
    return r;
  }

  /** Back to the gameplay framing (stage zoom, between the player and the opponent). */
  function fitPreview():Void
  {
    if (stage == null) return;
    var bfp = stage.getBoyfriend(), dad = stage.getDad();
    if (bfp != null && dad != null)
    {
      camWorld.zoom = previewBase() * stage.camZoom;
      previewFocus((bfp.cameraFocusPoint.x + dad.cameraFocusPoint.x) / 2, (bfp.cameraFocusPoint.y + dad.cameraFocusPoint.y) / 2);
    }
    else
      previewZoomTo(previewBase() * stage.camZoom);
    trace('[GOLDEN EDITOR] Event System: preview fit to the game view');
  }

  // ---- song loading ------------------------------------------------------------------------------

  public function stepMs():Float
    return 60000 / Math.max(1, bpm) / 4;

  function beatMs():Float
    return 60000 / Math.max(1, bpm);

  function chartPath(id:String):String
    return Paths.json('songs/$id/$id-chart');

  function loadSong(id:String, diff:String):Void
  {
    stopPlayback();
    var song = SongRegistry.instance.fetchEntry(id);
    if (song == null)
    {
      notify('Song "$id" not found.', 0xFFFF5C5C);
      return;
    }
    songId = id;
    var diffs = song.listDifficulties(Constants.DEFAULT_VARIATION, null, true, true);
    if (!diffs.contains(diff)) diff = diffs.contains('normal') ? 'normal' : diffs[0];
    difficulty = diff;
    var d = song.getDifficulty(diff, Constants.DEFAULT_VARIATION);
    bpm = (d != null && d.timeChanges != null && d.timeChanges.length > 0) ? d.timeChanges[0].bpm : 100;
    // raw chart (all difficulties) so other fields are preserved exactly
    chart = null;
    try
    {
      chart = haxe.Json.parse(Assets.getText(chartPath(id)));
    }
    catch (e:Dynamic)
    {
      notify('Could not read the chart of "$id": $e', 0xFFFF5C5C);
    }
    if (chart != null && Reflect.field(chart.notes, diff) == null) Reflect.setField(chart.notes, diff, []);
    chartDirty = false;
    // effects
    var p:Null<FxProject> = null;
    if (cutsceneMode)
    {
      var cp = Paths.json('golden/cutscenes/$id');
      if (Assets.exists(cp))
      {
        try
        {
          var raw:Dynamic = haxe.Json.parse(Assets.getText(cp));
          p = FxModel.fromJson(Assets.getText(cp));
          cutLength = raw.length ?? 6000.0;
          cutBefore = raw.beforeSong != false;
        }
        catch (e:Dynamic)
          notify('Invalid cutscene file: $e', 0xFFFF5C5C);
      }
      else
      {
        cutLength = 6000;
        cutBefore = true;
      }
    }
    else
      p = golden.events.GoldenFxModule.loadProject(id);
    fx = p ?? FxModel.emptyProject(id);
    for (n in ['Player notes', 'Opponent notes', 'Chart events'])
    {
      var t = trackInfo(n);
      if (p == null) t.locked = true;
    }
    songLength = 0;
    for (n in notes())
      songLength = Math.max(songLength, n.t + (n.l ?? 0.0));
    songLength = cutsceneMode ? cutLength : Math.max(songLength + 4000, 30000);
    buildPreview(d?.characters?.player ?? 'bf', d?.characters?.opponent ?? 'dad', d?.characters?.girlfriend ?? 'gf', d?.stage ?? 'mainStage');
    curDiff = d;
    buildGameplay(d);
    // the whole song: as long as its instrumental (or its last note)
    if (!cutsceneMode)
    {
      var inst = FunkinSound.load(Paths.inst(id), 1.0, false, false, false, false, null, null, true);
      if (inst != null)
      {
        songLength = Math.max(songLength - 4000, inst.length + 500);
        music = inst;
      }
    }
    if (runtime != null) runtime.reset();
    runtime = new FxRuntime(fx, host);
    playhead = 0;
    selFx = null;
    selNotes = [];
    selEvent = null;
    resetHistory();
    rebuildBrowser();
    inspectorDirty = tlDirty = true;
    trace('[GOLDEN EDITOR] Event System: loaded "$id" ($diff): ${notes().length} notes, ${events().length} chart events, ${fx.effects.length} effects, ${Math.round(bpm)} BPM');
  }

  /** (Re)build the gameplay HUD for the loaded chart: strumlines, notes, icons, health bar colours. */
  function buildGameplay(d:Null<funkin.play.song.Song.SongDifficulty>):Void
  {
    if (gameplay != null)
    {
      remove(gameplay, true);
      gameplay.destroy();
      gameplay = null;
    }
    if (cutsceneMode) return; // a cutscene has no notes
    var style = funkin.data.notestyle.NoteStyleRegistry.instance.fetchEntry(d?.noteStyle ?? '') ?? funkin.data.notestyle.NoteStyleRegistry.instance.fetchDefault();
    var speed:Float = d?.scrollSpeed ?? 1.0;
    try
    {
      var ss:Dynamic = chart != null ? Reflect.field(chart.scrollSpeed, difficulty) : null;
      if (ss != null) speed = ss;
    }
    catch (_) {}
    gameplay = new PreviewGameplay(camPreviewHUD, style, speed);
    gameplay.setNotes(notes());
    var bf = chars.get('bf'), dad = chars.get('dad');
    var pId = d?.characters?.player ?? 'bf', oId = d?.characters?.opponent ?? 'dad';
    gameplay.setCharacters(bf != null ? @:privateAccess bf._data?.healthIcon : null, dad != null ? @:privateAccess dad._data?.healthIcon : null,
      golden.editor.CharacterEditorState.healthColor(pId, Constants.COLOR_HEALTH_BAR_GREEN), golden.editor.CharacterEditorState.healthColor(oId, Constants.COLOR_HEALTH_BAR_RED));
    // insert the HUD under the effect sprites (they are added later on the same cameras)
    insert(members.indexOf(stage) + 1, gameplay);
    prevPlayerStrums = gameplay.player;
    prevOpponentStrums = gameplay.opponent;
    gameplay.setTime(playhead);
    trace('[GOLDEN EDITOR] Event System: gameplay preview ready (${notes().length} notes, note style ${style.id}, scroll speed $speed)');
  }

  function notes():Array<Dynamic>
    return chart != null ? (Reflect.field(chart.notes, difficulty) : Array<Dynamic>) ?? [] : [];

  function events():Array<Dynamic>
    return chart != null && chart.events != null ? chart.events : [];

  function buildPreview(player:String, opponent:String, gf:String, stageId:String):Void
  {
    releaseStage();
    chars = [];
    try
    {
      stage = StageRegistry.instance.fetchEntry(stageId);
      if (stage != null)
      {
        stage.revive();
        // Build the props exactly like PlayState does.
        funkin.modding.events.ScriptEventDispatcher.callEvent(stage, new funkin.modding.events.ScriptEvent(CREATE, false));
        add(stage);
        for (pair in [[player, 'bf'], [opponent, 'dad'], [gf, 'gf']])
        {
          if (pair[0] == null || pair[0] == '') continue;
          var c = CharacterDataParser.fetchCharacter(pair[0]);
          if (c == null) continue;
          stage.addCharacter(c, pair[1] == 'bf' ? BF : (pair[1] == 'dad' ? DAD : GF));
          chars.set(pair[1], c);
        }
        stage.refresh();
        respawnExtras();
        var bfp = stage.getBoyfriend();
        var dad = stage.getDad();
        if (bfp != null && dad != null)
        {
          camWorld.zoom = previewBase() * stage.camZoom;
          previewFocus((bfp.cameraFocusPoint.x + dad.cameraFocusPoint.x) / 2, (bfp.cameraFocusPoint.y + dad.cameraFocusPoint.y) / 2);
        }
        else
          previewZoomTo(previewBase() * stage.camZoom);
      }
    }
    catch (e:Dynamic)
    {
      notify('Stage preview failed ($e); effects still preview on the cameras.', 0xFFFFB347);
      trace('[GOLDEN EDITOR] Event System preview: $e');
    }
    // the gameplay HUD (real strumlines, notes, bot, health bar, score) is built by loadSong
  }

  /** Extra characters / props of the song shown in the preview (same code as gameplay). */
  var extras:Null<golden.events.SongExtras> = null;

  function respawnExtras():Void
  {
    if (extras != null) extras.remove();
    extras = null;
    if (stage == null || cutsceneMode) return;
    extras = new golden.events.SongExtras(stage);
    extras.spawn(fx.characters ?? [], fx.props ?? []);
    extras.update(playhead);
  }

  function editExtras(fn:Void->Void):Void
  {
    fn();
    respawnExtras();
    changed();
    inspectorDirty = true;
  }

  /** Return the stage to FNF's cache the way PlayState does (DESTROY event = kill + clean up), never destroy it. */
  function releaseStage():Void
  {
    if (stage == null) return;
    if (extras != null) extras.remove();
    extras = null;
    remove(stage, true);
    try
    {
      funkin.modding.events.ScriptEventDispatcher.callEvent(stage, new funkin.modding.events.ScriptEvent(DESTROY, false));
    }
    catch (e:Dynamic)
    {
      trace('[GOLDEN EDITOR] Stage release: $e');
    }
    stage = null;
    chars = [];
  }

  public function characterFor(target:String):Null<FlxSprite>
  {
    return switch (target)
    {
      case 'player' | 'boyfriend': chars.get('bf');
      case 'opponent' | 'dad': chars.get('dad');
      case 'girlfriend': chars.get('gf');
      default: null;
    };
  }

  /** Editor version of FNF's events (the game runs the real ones). */
  public function previewNative(kind:String, v:Dynamic):Void
  {
    switch (kind)
    {
      case 'FocusCamera':
        var c:Null<BaseCharacter> = switch (Std.int(v.char)) { case 0: chars.get('bf'); case 1: chars.get('dad'); case 2: chars.get('gf'); default: null; };
        var tx:Float = c != null ? c.cameraFocusPoint.x + v.x : v.x;
        var ty:Float = c != null ? c.cameraFocusPoint.y + v.y : v.y;
        var dur = Math.max(0.01, (v.duration ?? 4.0) * stepMs() / 1000);
        var z = camWorld.zoom;
        FlxTween.tween(camWorld.scroll, {x: tx - (pvX + pvW / 2 + FlxG.width / 2 * (z - 1)) / z, y: ty - (pvY + pvH / 2 + FlxG.height / 2 * (z - 1)) / z}, dur, {ease: FlxEase.quadOut});
      case 'ZoomCamera':
        var base = previewBase();
        var stageZoom = stage != null ? stage.camZoom : 1.0;
        FlxTween.num(camWorld.zoom, base * stageZoom * (v.zoom ?? 1.0), Math.max(0.01, (v.duration ?? 4.0) * stepMs() / 1000), {ease: FlxEase.quadOut}, z -> previewZoomTo(z));
      case 'PlayAnimation':
        var c:Null<BaseCharacter> = cast characterFor(v.target);
        if (c != null) c.playAnimation(v.anim, v.force == true);
      default:
        trace('[GOLDEN EDITOR] Preview: $kind runs in gameplay (${haxe.Json.stringify(v)})');
    }
  }

  // ---- browser -----------------------------------------------------------------------------------

  static final TABS:Array<String> = ['All', 'Camera', 'Effects', 'Text & Images', 'Characters', 'Stage Objects', 'Audio & Scripts', 'Presets'];
  static final TAB_SHORT:Array<String> = ['All', 'Camera', 'Effects', 'Text', 'Characters', 'Stage', 'Audio', 'Presets'];
  static final TAB_ICONS:Array<String> = ['preset', 'focus', 'flash', 'text', 'anim', 'propMove', 'sound', 'preset'];
  static final TAB_COLORS:Array<Int> = [0xFFF5C542, 0xFF5CA8FF, 0xFFB07CFF, 0xFFF5C542, 0xFFFF6B9A, 0xFF4FD1C5, 0xFF4ADE80, 0xFFF5C542];

  var tab:String = 'All';

  function setTab(t:String):Void
  {
    tab = t;
    for (k => c in tabChips)
      c.selectedChip = k == t;
    rebuildBrowser();
    trace('[GOLDEN EDITOR] Event System: tab "$t"');
  }

  /** Icon + colour of a browser tile (the colour of the timeline track it lands on). */
  function itemLook(it:BrowserItem):{glyph:String, color:Int}
  {
    var d:Dynamic = it.data;
    var kind:String = d?.kind ?? '';
    var color = switch (kind)
    {
      case 'fx': FxIcons.trackColor(FxModel.typeInfo(d.type)?.track ?? '');
      case 'grade': 0xFFB07CFF;
      case 'textstyle': 0xFFF5C542;
      case 'addchar': 0xFFFF6B9A;
      case 'addprop': 0xFF4FD1C5;
      case 'script' | 'newlua' | 'haxe' | 'newhaxe' | 'scripteditor': 0xFF9C9CB4;
      default: 0xFFF5C542;
    }
    if (kind == 'lib')
    {
      var e = FxModel.LIBRARY[d.index];
      return {glyph: FxIcons.LIBRARY_GLYPHS.get(e.name) ?? FxIcons.forItem('fx', e.type), color: FxIcons.CATEGORY_COLORS.get(e.category) ?? 0xFFB07CFF};
    }
    return {glyph: FxIcons.forItem(kind, d?.type), color: color};
  }

  static function tabFor(folder:String):String
  {
    return switch (folder)
    {
      case 'Camera Effects' | 'Screen Effects' | 'Lighting Effects' | 'Visual Effects' | 'Transition Effects': 'Effects';
      case 'Effects/Camera movement': 'Camera';
      case 'Effects/Screen effects' | 'Effects/Lighting' | 'Effects/Visual' | 'Color grades': 'Effects';
      case 'Effects/Images & text' | 'Text styles': 'Text & Images';
      case 'Effects/Characters & gameplay' | 'Characters & stage': 'Characters';
      case 'Effects/Stage objects' | 'Stage objects': 'Stage Objects';
      case 'Effects/Audio & scripts' | 'Scripts': 'Audio & Scripts';
      default: 'Presets';
    }
  }

  function rebuildBrowser():Void
  {
    var items:Array<BrowserItem> = [];
    if (!cutsceneMode)
    {
      items.push({folder: 'Characters & stage', label: 'Add extra character', data: {kind: 'addchar'}});
      items.push({folder: 'Stage objects', label: 'Add stage prop (image)', data: {kind: 'addprop'}});
    }
    // the effects library first (Effects tab), then every single effect type
    for (i in 0...FxModel.LIBRARY.length)
    {
      var e = FxModel.LIBRARY[i];
      items.push({folder: e.category, label: e.name, data: {kind: 'lib', index: i}});
    }
    for (t in FxModel.CATALOG)
      items.push({folder: 'Effects/' + t.category, label: t.title, data: {kind: 'fx', type: t.type}});
    for (pr in FxModel.PRESETS)
      items.push({folder: 'Presets', label: pr, data: {kind: 'preset', name: pr}});
    for (g in FxModel.GRADES.keys())
      items.push({folder: 'Color grades', label: g, data: {kind: 'grade', name: g}});
    for (t in FxModel.TEXT_STYLES.keys())
      items.push({folder: 'Text styles', label: t, data: {kind: 'textstyle', name: t}});
    var mod = EditorFiles.target();
    if (mod != null)
    {
      for (f in EditorFiles.listFiles(EditorFiles.modPath('scripts/events', mod), ['lua']))
        items.push({folder: 'Scripts', label: f, data: {kind: 'script', file: f}});
      for (f in EditorFiles.listFiles(EditorFiles.modPath('scripts', mod), ['hxc']))
        items.push({folder: 'Scripts', label: 'Haxe: ' + f, data: {kind: 'haxe', file: f}});
    }
    items.push({folder: 'Scripts', label: 'New Lua event script...', data: {kind: 'newlua'}});
    items.push({folder: 'Scripts', label: 'New Haxe module for this song...', data: {kind: 'newhaxe'}});
    for (name in customPresetNames())
      items.push({folder: 'My presets', label: name, data: {kind: 'mypreset', name: name}});
    items.push({folder: 'Scripts', label: 'Open Script Editor', data: {kind: 'scripteditor'}});
    if (tab != 'All') items = items.filter(it -> tabFor(it.folder) == tab);
    browser.setItems(items);
  }

  function onBrowserDrop(it:BrowserItem):Void
  {
    var p = FlxG.mouse.getViewPosition(camUI);
    var top = tracksTop();
    if (p.y >= top && p.y < tlTop() + tlHeight - SCROLL_H && p.x > NAME_W)
    {
      var t = snapTime(xToMs(p.x));
      var row = rowAt(p.y);
      addFromBrowser(it, t, row);
    }
    else if (mouseInWorkspace())
      addFromBrowser(it, playhead, null); // dropped on the preview: at the playhead
    p.put();
  }

  function addFromBrowser(it:BrowserItem, at:Float, ?row:String):Void
  {
    var d:Dynamic = it.data;
    var added:Array<Fx> = [];
    switch (d.kind)
    {
      case 'addchar':
        selFx = null;
        selNotes = [];
        selEvent = null;
        addExtraCharacter();
        return;
      case 'addprop':
        selFx = null;
        selNotes = [];
        selEvent = null;
        inspectorDirty = true;
        notify('Type the image name under "Stage props" (right), then press Add prop.');
        return;
      case 'fx':
        var f = FxModel.create(d.type, at);
        if (f != null) added.push(f);
      case 'preset':
        added = FxModel.preset(d.name, at);
      case 'grade':
        var f = FxModel.create('color', at);
        var g:Dynamic = FxModel.GRADES.get(d.name);
        for (k in Reflect.fields(g))
          Reflect.setField(f.params, k, Reflect.field(g, k));
        f.label = d.name;
        added.push(f);
      case 'textstyle':
        var f = FxModel.create('text', at);
        var g:Dynamic = FxModel.TEXT_STYLES.get(d.name);
        for (k in Reflect.fields(g))
          Reflect.setField(f.params, k, Reflect.field(g, k));
        f.label = d.name;
        added.push(f);
      case 'script':
        var f = FxModel.create('lua', at);
        Reflect.setField(f.params, 'script', haxe.io.Path.withoutExtension(d.file));
        added.push(f);
      case 'haxe':
        openScriptEditor();
        return;
      case 'newlua':
        newLuaScript();
        return;
      case 'newhaxe':
        newHaxeModule();
        return;
      case 'mypreset':
        added = customPreset(d.name, at);
      case 'lib':
        var f = FxModel.fromLibrary(d.index, at);
        if (f != null) added.push(f);
      case 'scripteditor':
        openScriptEditor();
        return;
    }
    if (added.length == 0) return;
    // Shift+click: preview without adding.
    if (FlxG.keys.pressed.SHIFT)
    {
      previewEffects(added, it.label);
      notify('Previewing ${it.label} (Shift+click previews, click adds).');
      return;
    }
    for (f in added)
    {
      if (trackInfo(f.track).locked)
      {
        notify('Track "${f.track}" is locked: unlock it first.', 0xFFFFB347);
        return;
      }
      fx.effects.push(f);
    }
    FxModel.sortEffects(fx);
    selFx = added[0];
    selNotes = [];
    selEvent = null;
    changed();
    inspectorDirty = tlDirty = true;
    trace('[GOLDEN EDITOR] Event System: added ${added.map(f -> f.type).join("+")} at ${Math.round(at)} ms');
    notify('Added ${it.label} at ${FxModel.fmtTime(at)}');
  }

  /** Play effects once in the preview monitor without adding them (library hover, Shift+click). */
  function previewEffects(list:Array<Fx>, label:String):Void
  {
    // one preview at a time: the previous one is cleared
    for (r in previewRuntimes)
      r.reset();
    previewRuntimes = [];
    previewClock = [];
    var one = FxModel.emptyProject(songId);
    var t0 = list[0].time;
    for (f in list)
    {
      var c = FxModel.clone(f);
      c.time -= t0;
      one.effects.push(c);
    }
    var r = new FxRuntime(one, host);
    previewRuntimes.push(r);
    previewClock.set(r, 0);
    trace('[GOLDEN EDITOR] Event System: previewing $label (not added)');
  }

  /** Hovering a library tile: its description and duration, then a short live preview in the monitor. */
  function onBrowserHover(it:Null<BrowserItem>):Void
  {
    if (it == null) return;
    var d:Dynamic = it.data;
    if (d?.kind == 'lib')
    {
      var e = FxModel.LIBRARY[d.index];
      var f = FxModel.fromLibrary(d.index, 0);
      setStatus('${e.name} (${e.category}): ${e.description}  ' + (f.duration > 0 ? '${Math.round(f.duration)} ms' : 'instant') + '. Click = add at the playhead, drag = drop on the timeline.');
      previewEffects([f], e.name);
    }
    else if (d?.kind == 'fx')
    {
      var ti = FxModel.typeInfo(d.type);
      if (ti != null) setStatus('${ti.title}: ${ti.description}');
    }
  }

  function newLuaScript():Void
  {
    var mod = EditorFiles.target();
    if (mod == null) return;
    var n = 1;
    while (EditorFiles.exists(EditorFiles.modPath('scripts/events/event$n.lua', mod)))
      n++;
    var path = EditorFiles.modPath('scripts/events/event$n.lua', mod);
    var err = EditorFiles.saveText(path, '-- Golden Engine Lua event script (called by "Lua Call" effects and the Lua Script chart event).\n'
      + '-- value = the text set on the effect/event.\nfunction onEvent(name, value)\n  print("event$n: " .. tostring(value))\n  cameraFlash("FFFFFF", 0.3)\nend\n');
    if (err != null)
    {
      notify(err, 0xFFFF5C5C);
      return;
    }
    rebuildBrowser();
    notify('Created scripts/events/event$n.lua (drag it onto the timeline to call it).');
  }

  /**
   * Haxe scripting: FNF runs HScript classes (.hxc) through Polymod. This creates a module that only acts
   * in this song; it is loaded on the next content reload (Save does that) and runs in real gameplay.
   */
  function newHaxeModule():Void
  {
    var mod = EditorFiles.target();
    if (mod == null) return;
    var cls = 'Golden' + golden.modding.ModOps.modClass(songId) + 'Module';
    var path = EditorFiles.modPath('scripts/modules/$cls.hxc', mod);
    if (EditorFiles.exists(path))
    {
      notify('scripts/modules/$cls.hxc already exists (open it in the Script Editor).');
      return;
    }
    var code = 'import funkin.modding.module.Module;\nimport funkin.modding.events.ScriptEvent;\nimport funkin.play.PlayState;\n\n'
      + '/** Haxe (HScript) module created by the Golden Event System for the song "$songId". */\n'
      + 'class $cls extends Module\n{\n  public function new()\n  {\n    super("$cls");\n  }\n\n'
      + '  function inSong():Bool\n    return PlayState.instance != null && PlayState.instance.currentSong != null && PlayState.instance.currentSong.id == "$songId";\n\n'
      + '  override function onSongStart(event:ScriptEvent):Void\n  {\n    if (!inSong()) return;\n    trace("[HAXE MODULE] $cls: song started");\n  }\n\n'
      + '  override function onBeatHit(event):Void\n  {\n    if (!inSong()) return;\n    // Example: zoom on every 4th beat\n    // if (event.beat % 4 == 0) PlayState.instance.camGame.zoom += 0.03;\n  }\n}\n';
    var err = EditorFiles.saveText(path, code);
    if (err != null)
    {
      notify(err, 0xFFFF5C5C);
      return;
    }
    trace('[GOLDEN EDITOR] Event System: Haxe module scripts/modules/$cls.hxc created');
    notify('Created scripts/modules/$cls.hxc (runs in "$songId" after Save / Bot Preview). Edit it in the Script Editor.');
    rebuildBrowser();
    dirty = true;
  }

  // ---- custom presets (data/golden/fxpresets.json in the target mod) ----

  function presetsPath():Null<String>
    return EditorFiles.target() == null ? null : EditorFiles.modPath('data/golden/fxpresets.json');

  function loadPresets():Dynamic
  {
    var p = presetsPath();
    return p != null && EditorFiles.exists(p) ? (EditorFiles.loadJson(p) ?? {}) : {};
  }

  function customPresetNames():Array<String>
    return Reflect.fields(loadPresets());

  function customPreset(name:String, at:Float):Array<Fx>
  {
    var list:Array<Dynamic> = Reflect.field(loadPresets(), name) ?? [];
    return [
      for (e in list)
      {
        var f:Fx = FxModel.clone(e);
        f.time = at + (e.time ?? 0.0);
        f.label = name;
        f;
      }
    ];
  }

  /** Save the selected effect (and the others from the same preset/label) as a reusable preset. */
  function saveAsPreset(name:String):Void
  {
    if (selFx == null || name.trim() == '') return;
    var group = selFx.label != null ? fx.effects.filter(f -> f.label == selFx.label && Math.abs(f.time - selFx.time) < 4000) : [selFx];
    var t0 = Math.POSITIVE_INFINITY;
    for (f in group)
      t0 = Math.min(t0, f.time);
    var all = loadPresets();
    Reflect.setField(all, name.trim(), [
      for (f in group)
      {
        var c:Fx = FxModel.clone(f);
        c.time = f.time - t0;
        c;
      }
    ]);
    var err = EditorFiles.saveJson(presetsPath(), all);
    if (err != null)
    {
      notify(err, 0xFFFF5C5C);
      return;
    }
    trace('[GOLDEN EDITOR] Event System: preset "${name.trim()}" saved (${group.length} effects)');
    notify('Preset "${name.trim()}" saved (${group.length} effects) — see "My presets".');
    rebuildBrowser();
  }

  var presetName:String = 'My preset';

  function openScriptEditor():Void
  {
    var mod = EditorFiles.target();
    if (mod == null) return;
    if (dirty) doSave();
    FlxG.switchState(() -> new golden.studio.ScriptEditorState(mod));
  }

  // ---- document ----------------------------------------------------------------------------------

  override function serialize():String
    return FxModel.toJson(fx) + '\n#' + haxe.Json.stringify(chart) + (cutsceneMode ? '|$cutLength|$cutBefore' : '');

  override function deserialize(s:String):Void
  {
    var i = s.lastIndexOf('\n#');
    fx = FxModel.fromJson(s.substr(0, i));
    var rest = s.substr(i + 2);
    if (cutsceneMode)
    {
      var parts = rest.split('|');
      cutBefore = parts.pop() == 'true';
      cutLength = Std.parseFloat(parts.pop());
      songLength = cutLength;
      rest = parts.join('|');
    }
    chart = haxe.Json.parse(rest);
    chartDirty = true;
    respawnExtras();
    runtime.reset();
    runtime = new FxRuntime(fx, host);
    selFx = null;
    selNotes = [];
    selEvent = null;
    if (gameplay != null) gameplay.setNotes(notes()); // undo / redo of note edits
    inspectorDirty = tlDirty = true;
  }

  override function refreshPanels():Void
    inspectorDirty = tlDirty = true;

  override function save():Null<String>
  {
    var mod = EditorFiles.target();
    if (cutsceneMode)
    {
      var raw:Dynamic = haxe.Json.parse(FxModel.toJson(fx));
      raw.length = cutLength;
      raw.beforeSong = cutBefore;
      var e2 = EditorFiles.saveJson(EditorFiles.modPath('data/golden/cutscenes/$songId.json', mod), raw);
      if (e2 != null) return e2;
      EditorFiles.reloadGameContent();
      stage = null;
      return null;
    }
    var err = EditorFiles.saveText(EditorFiles.modPath('data/golden/events/$songId.json', mod), FxModel.toJson(fx));
    if (err != null) return err;
    if (chartDirty && chart != null)
    {
      err = EditorFiles.saveText(EditorFiles.modPath('data/songs/$songId/$songId-chart.json', mod), haxe.Json.stringify(chart, null, '  '));
      if (err != null) return err;
      chartDirty = false;
    }
    stopPlayback();
    // Reloading the registries destroys their cached stages: release ours first, rebuild after.
    releaseStage();
    EditorFiles.reloadGameContent();
    var song = SongRegistry.instance.fetchEntry(songId);
    var d = song?.getDifficulty(difficulty, Constants.DEFAULT_VARIATION);
    buildPreview(d?.characters?.player ?? 'bf', d?.characters?.opponent ?? 'dad', d?.characters?.girlfriend ?? 'gf', d?.stage ?? 'mainStage');
    return null;
  }

  override public function changed(?what:String):Void
  {
    super.changed(what);
    tlDirty = true;
    inspector.refresh();
    if (gameplay != null) gameplay.setNotes(notes()); // note edits show in the gameplay preview at once
  }

  function resetOriginal():Void
  {
    var mod = EditorFiles.target();
    if (mod == null) return;
    openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Reset "$songId" to the original?\nThis deletes the Event System effects and the edited chart copy from mod "$mod".', () ->
    {
      for (rel in ['data/golden/events/$songId.json', 'data/songs/$songId/$songId-chart.json'])
      {
        var p = EditorFiles.modPath(rel, mod);
        #if sys
        if (EditorFiles.exists(p)) sys.FileSystem.deleteFile(p);
        #end
      }
      EditorFiles.reloadGameContent();
      loadSong(songId, difficulty);
      notify('"$songId" reset to the original.');
    }));
  }

  function validate():Void
  {
    var problems = FxModel.conflicts(fx);
    for (f in fx.effects)
    {
      for (key in ['image', 'sound'])
      {
        var v:String = Reflect.field(f.params, key);
        if (v == null || v == '') continue;
        var path = key == 'image' ? Paths.image(v) : Paths.sound(v);
        if (!Assets.exists(path)) problems.push('Missing $key "$v" (${FxModel.typeInfo(f.type)?.title} at ${FxModel.fmtTime(f.time)})');
      }
      if (f.type == 'lua' && Reflect.field(f.params, 'script') == '') problems.push('Lua Call at ${FxModel.fmtTime(f.time)} has no script');
    }
    trace('[GOLDEN EDITOR] Event System validation: ${problems.length} problem(s)' + (problems.length > 0 ? ': ' + problems.join(' | ') : ''));
    if (problems.length == 0) notify('No problems found.', 0xFF6BE36B);
    else
      for (p in problems.slice(0, 4))
        notify(p, 0xFFFFB347);
  }

  // ---- playback ----------------------------------------------------------------------------------

  function togglePlay():Void
  {
    if (cutsceneMode)
    {
      playing = !playing;
      if (playing)
      {
        if (playhead >= songLength) playhead = 0;
        runtime.reset();
        runtime.skipTo(playhead);
        trace('[GOLDEN EDITOR] Event System (cutscene): playing "$songId" cutscene from ${Math.round(playhead)} ms');
      }
      return;
    }
    if (playing)
    {
      playing = false;
      music?.pause();
      vocals?.pause();
      notify('Paused at ${FxModel.fmtTime(playhead)}');
      return;
    }
    if (music == null)
    {
      var path = Paths.inst(songId);
      music = FunkinSound.load(path, 1.0, false, false, false, false, null, null, true);
    }
    if (music == null)
    {
      notify('No instrumental found for "$songId".', 0xFFFF5C5C);
      return;
    }
    music.time = playhead;
    music.play();
    if (vocals == null && curDiff != null)
    {
      try
        vocals = curDiff.buildVocals()
      catch (e:Dynamic)
        trace('[GOLDEN EDITOR] Event System: no vocals ($e)');
    }
    if (vocals != null)
    {
      vocals.time = playhead;
      vocals.play();
    }
    playing = true;
    runtime.reset();
    runtime.skipTo(playhead);
    resyncNoteCursor();
    trace('[GOLDEN EDITOR] Event System: playing "$songId" from ${Math.round(playhead)} ms');
  }

  /** Point the in-editor bot at the first note at/after the playhead (start of playback and seeks). */
  function resyncNoteCursor():Void
  {
    nextNote = 0;
    var ns = notes();
    while (nextNote < ns.length && ns[nextNote].t < playhead)
      nextNote++;
    lastBeat = Math.floor(playhead / beatMs());
  }

  function stopPlayback():Void
  {
    playing = false;
    if (music != null)
    {
      music.stop();
      music.destroy();
      music = null;
    }
    if (vocals != null)
    {
      vocals.stop();
      vocals.destroy();
      vocals = null;
    }
    if (runtime != null) runtime.reset();
  }

  function setPlayhead(ms:Float):Void
  {
    playhead = Math.max(0, Math.min(songLength, ms));
    if (music != null && playing)
    {
      music.time = playhead;
      if (vocals != null) vocals.time = playhead;
      // Seeking while playing: rebuild the scene for the new time, like a seek while paused. Without this a
      // backward seek kept effects that had already run (e.g. a character swap's fade left the original
      // character invisible before the swap) and a forward seek fired every skipped note at once.
      resyncNoteCursor();
    }
    runtime.reset();
    runtime.skipTo(playhead);
    if (playLine != null) followPlayhead();
    else
      tlDirty = true;
  }

  var playButton:EButton;
  var snapButton:EButton;
  var tlClips:Array<flixel.text.FlxText> = [];
  var clipLabel:Int = 0;

  var tlTime:flixel.text.FlxText;

  /** Split the selected effect (with a duration) in two at the playhead. */
  function splitSelection():Void
  {
    var f = selFx;
    if (f == null)
    {
      notify('Select an effect on the timeline first.');
      return;
    }
    if (trackInfo(f.track).locked) return lockedMsg(f.track);
    if (f.duration <= 0 || playhead <= f.time || playhead >= f.time + f.duration)
    {
      notify('Move the playhead inside the selected effect (it needs a duration).', 0xFFFFB347);
      return;
    }
    var c = FxModel.clone(f);
    c.id = FxModel.newId();
    c.time = playhead;
    c.duration = f.time + f.duration - playhead;
    f.duration = playhead - f.time;
    fx.effects.push(c);
    FxModel.sortEffects(fx);
    selFx = c;
    changed();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Event System: split ${f.type} at ${Math.round(playhead)} ms');
  }

  function zoomTimeline(k:Float):Void
  {
    pps = Math.max(10, Math.min(1200, pps * k));
    tlDirty = true;
  }

  function botPreview():Void
  {
    var mod = EditorFiles.target();
    if (mod == null)
    {
      notify('No mod to save into.', 0xFFFF5C5C);
      return;
    }
    stopPlayback();
    if (dirty || chartDirty) doSave();
    if (!EditorFiles.targetEnabled()) notify('Mod "$mod" is disabled: the preview will not include these edits.', 0xFFFFB347);
    var song = SongRegistry.instance.fetchEntry(songId);
    if (song == null) return;
    keep = {song: songId, diff: difficulty, playhead: playhead, pps: pps, scroll: scrollMs};
    var cut = cutsceneMode;
    golden.studio.GoldenStudio.editorReturn = () -> FlxG.switchState(() -> new EventSystemState(cut));
    trace('[GOLDEN EDITOR] Bot preview: "$songId" ($difficulty) from ${Math.round(playhead)} ms (bot play, practice: no scores saved)');
    leaving = true;
    funkin.ui.transition.LoadingState.loadPlayState({
      targetSong: song,
      targetDifficulty: difficulty,
      botPlayMode: true,
      practiceMode: true,
      startTimestamp: playhead
    }, true);
  }

  // ---- selection / editing -----------------------------------------------------------------------

  function duplicateSelection():Void
  {
    if (selFx != null)
    {
      if (trackInfo(selFx.track).locked) return lockedMsg(selFx.track);
      var c = FxModel.clone(selFx);
      c.time += Math.max(beatMs(), selFx.duration);
      fx.effects.push(c);
      FxModel.sortEffects(fx);
      selFx = c;
      changed();
      inspectorDirty = true;
    }
    else if (selNotes.length > 0)
    {
      if (trackInfo(noteTrack(selNotes[0])).locked) return lockedMsg(noteTrack(selNotes[0]));
      var span = beatMs();
      var copies = [for (n in selNotes) {t: n.t + span, d: n.d, l: n.l ?? 0.0, k: n.k}];
      for (c in copies)
        notes().push(c);
      sortNotes();
      selNotes = cast copies;
      chartDirty = true;
      changed();
      inspectorDirty = true;
    }
  }

  function deleteSelection():Void
  {
    if (selFx != null)
    {
      if (trackInfo(selFx.track).locked) return lockedMsg(selFx.track);
      fx.effects.remove(selFx);
      selFx = null;
      changed();
    }
    else if (selNotes.length > 0)
    {
      if (trackInfo(noteTrack(selNotes[0])).locked) return lockedMsg(noteTrack(selNotes[0]));
      for (n in selNotes)
        notes().remove(n);
      selNotes = [];
      chartDirty = true;
      changed();
    }
    else if (selEvent != null)
    {
      if (trackInfo('Chart events').locked) return lockedMsg('Chart events');
      events().remove(selEvent);
      selEvent = null;
      chartDirty = true;
      changed();
    }
    inspectorDirty = true;
  }

  function addChartEvent():Void
  {
    if (trackInfo('Chart events').locked) return lockedMsg('Chart events');
    if (chart == null) return;
    if (chart.events == null) chart.events = [];
    var e = {t: snapTime(playhead), e: 'FocusCamera', v: {char: 0}};
    (chart.events : Array<Dynamic>).push(e);
    selEvent = e;
    selFx = null;
    selNotes = [];
    chartDirty = true;
    changed();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Event System: chart event FocusCamera added at ${Math.round(e.t)} ms');
  }

  function lockedMsg(track:String):Void
  {
    UISound.play(Error);
    notify('Track "$track" is locked. Click its lock (L) to edit it.', 0xFFFFB347);
  }

  function noteTrack(n:Dynamic):String
    return Std.int(n.d) < 4 ? 'Player notes' : 'Opponent notes';

  function sortNotes():Void
    notes().sort((a, b) -> a.t < b.t ? -1 : (a.t > b.t ? 1 : 0));

  // ---- inspector ---------------------------------------------------------------------------------

  static var showAdvanced:Bool = false;

  function rebuildInspector():Void
  {
    inspectorDirty = false;
    inspector.clearRows();
    if (selFx != null)
    {
      var f = selFx;
      var ti = FxModel.typeInfo(f.type);
      inspector.addBanner(ti?.title ?? f.type, '${f.track}  ·  ${FxModel.fmtTime(f.time)}' + (f.duration > 0 ? ' - ${FxModel.fmtTime(f.time + f.duration)}' : ' (instant)'),
        FxIcons.glyph(FxIcons.forItem('fx', f.type), 20), FxIcons.trackColor(f.track));
      inspector.addNote(ti?.description ?? '');
      if (trackInfo(f.track).locked) inspector.addNote('Track "${f.track}" is locked (view only).', 0xFFFFB347);
      inspector.addHeader('Timing');
      inspector.addNumber('Start (ms)', () -> f.time, v -> editFx(() -> f.time = Math.max(0, v)), 10);
      inspector.addNote('= bar ${Math.floor(f.time / beatMs() / 4) + 1}, beat ${Math.round(f.time / beatMs() * 100) / 100}, step ${Math.round(f.time / stepMs())}');
      inspector.addNumber('Duration (ms)', () -> f.duration, v -> editFx(() -> f.duration = Math.max(0, v)), 50);
      inspector.addButtons([
        {caption: 'Start at playhead', fn: () -> editFx(() -> f.time = snapTime(playhead)), tooltip: 'Move the start keyframe to the playhead'},
        {caption: 'End at playhead', fn: () -> editFx(() -> f.duration = Math.max(0, snapTime(playhead) - f.time)), tooltip: 'Move the end keyframe to the playhead'}
      ]);
      if (ti != null && ti.params.length > 0) inspector.addHeader('Properties');
      if (ti != null) for (p in ti.params)
      {
        var name = p.name;
        switch (p.kind)
        {
          case 'number' if (p.min != null && p.max != null && p.max - p.min <= 20000):
            inspector.addSlider(name, () -> Std.parseFloat(Std.string(Reflect.field(f.params, name))), v -> editFx(() -> Reflect.setField(f.params, name, v)), p.min, p.max,
              p.step ?? 1.0);
          case 'number':
            inspector.addNumber(name, () -> Std.parseFloat(Std.string(Reflect.field(f.params, name))), v -> editFx(() -> Reflect.setField(f.params, name, v)), p.step ?? 1.0, p.min,
              p.max);
          case 'color':
            inspector.addColor(name, () -> Std.string(Reflect.field(f.params, name) ?? '#FFFFFF'), v -> editFx(() -> Reflect.setField(f.params, name, v)));
          case 'bool':
            inspector.addToggle(name, () -> Reflect.field(f.params, name) == true, v -> editFx(() -> Reflect.setField(f.params, name, v)));
          case 'choice':
            inspector.addChoice(name, () -> p.options, () -> Std.string(Reflect.field(f.params, name)), v -> editFx(() -> Reflect.setField(f.params, name, v)));
          default:
            inspector.addText(name + (p.kind == 'image' ? ' (images/...)' : (p.kind == 'sound' ? ' (sounds/...)' : '')), () -> Std.string(Reflect.field(f.params, name) ?? ''),
              v -> editFx(() -> Reflect.setField(f.params, name, v)));
        }
      }
      inspector.addButtons([
        {caption: 'Preview', fn: () -> previewOne(f), tooltip: 'Play this effect now in the preview'},
        {caption: 'Duplicate', fn: duplicateSelection}, {caption: 'Delete', fn: deleteSelection}
      ]);
      inspector.addText('Preset name', () -> presetName, v -> presetName = v);
      inspector.addButtons([{caption: 'Save as preset', fn: () -> saveAsPreset(presetName), tooltip: 'Reusable in any song (My presets)'}]);
      inspector.addToggle('Show advanced settings', () -> showAdvanced, v ->
      {
        showAdvanced = v;
        inspectorDirty = true;
      });
      if (showAdvanced)
      {
        inspector.addHeader('Advanced');
        inspector.addChoice('Easing', () -> FxModel.EASES, () -> f.ease, v -> editFx(() -> f.ease = v));
        inspector.addToggle('Enabled', () -> f.enabled != false, v -> editFx(() -> f.enabled = v));
        inspector.addNote('Track: ${f.track}. Effect id: ${f.id}');
        if (ti?.native != null && ti.native != 'golden-lua') inspector.addButtons([
          {caption: 'Convert to chart event', fn: () -> convertToChartEvent(f), tooltip: 'Move it into the chart as the FNF "${ti.native}" event'}
        ]);
      }
      return;
    }
    if (selNotes.length > 0)
    {
      var n:Dynamic = selNotes[0];
      inspector.addHeader(selNotes.length > 1 ? '${selNotes.length} notes' : 'Note');
      if (trackInfo(noteTrack(n)).locked) inspector.addNote('Notes are locked (original chart). Unlock the track to edit.', 0xFFFFB347);
      inspector.addNumber('Time (ms)', () -> n.t, v -> editNotes(() ->
      {
        var dt = v - n.t;
        for (x in selNotes)
          x.t = Math.max(0, x.t + dt);
      }), 10);
      inspector.addChoice('Lane', () -> ['0 P-left', '1 P-down', '2 P-up', '3 P-right', '4 O-left', '5 O-down', '6 O-up', '7 O-right'],
        () -> ['0 P-left', '1 P-down', '2 P-up', '3 P-right', '4 O-left', '5 O-down', '6 O-up', '7 O-right'][Std.int(n.d) % 8], v -> editNotes(() -> n.d = Std.parseInt(v.split(' ')[0])));
      inspector.addNumber('Sustain (ms)', () -> n.l ?? 0.0, v -> editNotes(() -> n.l = Math.max(0, v)), stepMs());
      inspector.addText('Kind', () -> n.k ?? '', v -> editNotes(() -> n.k = v == '' ? null : v));
      inspector.addButtons([{caption: 'Duplicate', fn: duplicateSelection}, {caption: 'Delete', fn: deleteSelection}]);
      return;
    }
    if (selEvent != null)
    {
      var e:Dynamic = selEvent;
      inspector.addHeader('Chart event');
      if (trackInfo('Chart events').locked) inspector.addNote('Chart events are locked. Unlock the track to edit.', 0xFFFFB347);
      inspector.addChoice('Kind', () -> SongEventRegistry.listEventIds(), () -> e.e, v -> editEvent(() -> e.e = v));
      inspector.addNumber('Time (ms)', () -> e.t, v -> editEvent(() -> e.t = Math.max(0, v)), 10);
      inspector.addText('Value (JSON)', () -> haxe.Json.stringify(e.v), v -> editEvent(() ->
      {
        try
          e.v = haxe.Json.parse(v)
        catch (err:Dynamic)
          notify('Invalid JSON: $err', 0xFFFF5C5C);
      }));
      inspector.addButtons([{caption: 'Delete', fn: deleteSelection}]);
      return;
    }
    // Song panel
    if (!cutsceneMode)
    {
      inspector.addHeader('Keyboard');
      inspector.addNote([for (l in shortcutHelp()) l].concat(['Click a character / stage object in the preview and drag it to move it', 'Drag the bar above the timeline to resize it']).join('\n'));
      inspector.addHeader('How to');
      inspector.addNote('1. Pick a tab on the left (Camera, Screen FX, Text...).\n2. Click an effect to add it at the red playhead, or drag it onto the timeline.\n3. Click it on the timeline to change it here.\n4. Space plays the preview; Bot Preview plays the real game.');
    }
    inspector.addHeader('Song');
    inspector.addChoice('Song', () -> SongRegistry.instance.listEntryIds(), () -> songId, v -> confirmThen(() -> loadSong(v, difficulty)));
    inspector.addChoice('Difficulty', () ->
    {
      var s = SongRegistry.instance.fetchEntry(songId);
      return s != null ? s.listDifficulties(Constants.DEFAULT_VARIATION, null, true, true) : [difficulty];
    }, () -> difficulty, v -> confirmThen(() -> loadSong(songId, v)));
    if (cutsceneMode)
    {
      inspector.addNumber('Cutscene length (ms)', () -> cutLength, v ->
      {
        cutLength = Math.max(500, v);
        songLength = cutLength;
        changed();
      }, 500, 500, 600000);
      inspector.addToggle('Play before the song', () -> cutBefore, v ->
      {
        cutBefore = v;
        changed();
      });
      inspector.addNote('Plays before the countdown (Enter skips). Stage and characters are the song\'s.');
    }
    inspector.addNote('${notes().length} notes, ${events().length} chart events, ${fx.effects.length} effects. ${Math.round(bpm)} BPM.');
    inspector.addNote('Characters: ' + [for (k => c in chars) '$k=${c.characterId}'].join(', '));
    if (!cutsceneMode) inspectExtras();
    inspector.addHeader('Tracks', true);
    inspector.addNote('Original notes and chart events start locked. Click a lock in the timeline (or here) to edit them.');
    for (name in ['Player notes', 'Opponent notes', 'Chart events'].concat(FxModel.TRACKS))
    {
      var t = trackInfo(name);
      inspector.addToggle('$name locked', () -> t.locked, v ->
      {
        t.locked = v;
        tlDirty = true;
        trace('[GOLDEN EDITOR] Event System: track "$name" ${v ? "locked" : "unlocked"}');
      });
    }
    inspector.addHeader('Saved into', true);
    inspector.addNote('Effects: mods/<mod>/data/golden/events/$songId.json\nChart edits: mods/<mod>/data/songs/$songId/$songId-chart.json (the original is untouched).');
  }

  var newExtraChar:String = 'pico';

  var swapSide:String = 'opponent';

  public function extrasProp(name:String):Null<FlxSprite>
    return extras?.propByName(name);

  /**
   * Change a character mid-song: the New character appears where the old one stands from the playhead on
   * (singing with the same side) and the old one fades out at that moment.
   */
  function swapCharacter():Void
  {
    if (fx.characters == null) fx.characters = [];
    var key = swapSide == 'player' ? 'bf' : (swapSide == 'opponent' ? 'dad' : 'gf');
    var old = chars.get(key);
    if (old == null)
    {
      notify('No $swapSide character on this stage.', 0xFFFF5C5C);
      return;
    }
    var cl:Array<Dynamic> = fx.characters;
    var at = Math.round(playhead) + 0.0;
    cl.push({
      id: newExtraChar,
      x: Math.round(old.x + old.width / 2) + 0.0,
      y: Math.round(old.y + old.height) + 0.0,
      scale: 1.0,
      flipX: false,
      layer: 'front',
      sings: swapSide == 'girlfriend' ? 'none' : (swapSide == 'player' ? 'player' : 'opponent'),
      start: at,
      end: -1.0
    });
    var fade = FxModel.create('charMove', at);
    Reflect.setField(fade.params, 'target', swapSide);
    Reflect.setField(fade.params, 'alpha', 0.0);
    fade.duration = 0;
    fx.effects.push(fade);
    FxModel.sortEffects(fx);
    respawnExtras();
    changed();
    inspectorDirty = true;
    trace('[GOLDEN EDITOR] Event System: $swapSide swapped to "$newExtraChar" at ${Math.round(at)} ms');
    notify('From ${FxModel.fmtTime(at)} the $swapSide is "$newExtraChar" (the original fades out).');
  }

  function addExtraCharacter():Void
  {
    if (fx.characters == null) fx.characters = [];
    var cl:Array<Dynamic> = fx.characters;
    editExtras(() ->
    {
      // Default spot: between the opponent and the player.
      var bfp = stage?.getBoyfriend(), dad = stage?.getDad();
      var x = (bfp != null && dad != null) ? (bfp.x + bfp.width / 2 + dad.x + dad.width / 2) / 2 : 600;
      var y = bfp != null ? bfp.y + bfp.height : 800;
      cl.push({id: newExtraChar, x: Math.round(x) + 0.0, y: Math.round(y) + 0.0, scale: 1.0, flipX: false, layer: 'behind', sings: 'none', start: 0.0, end: -1.0});
      trace('[GOLDEN EDITOR] Event System: extra character "$newExtraChar" added');
    });
  }
  var newPropImage:String = '';

  /** Song panel: extra characters and stage props (saved with the effects, spawned by the game). */
  function inspectExtras():Void
  {
    if (fx.characters == null) fx.characters = [];
    if (fx.props == null) fx.props = [];
    var cl:Array<Dynamic> = fx.characters;
    var pl:Array<Dynamic> = fx.props;
    inspector.addHeader('Extra characters');
    inspector.addNote('Added to the stage in game. X/Y = feet position on the stage. Shown from Start to End (ms, -1 = to the end).');
    for (i in 0...cl.length)
    {
      var d:Dynamic = cl[i];
      var n = i + 1;
      inspector.addChoice('#$n Character', () -> CharacterDataParser.listCharacterIds(), () -> d.id, v -> editExtras(() -> d.id = v));
      inspector.addNumber('#$n X', () -> d.x ?? 0.0, v -> editExtras(() -> d.x = v), 10);
      inspector.addNumber('#$n Y', () -> d.y ?? 0.0, v -> editExtras(() -> d.y = v), 10);
      inspector.addNumber('#$n Scale', () -> d.scale ?? 1.0, v -> editExtras(() -> d.scale = v), 0.05, 0.05, 10);
      inspector.addToggle('#$n Flip', () -> d.flipX == true, v -> editExtras(() -> d.flipX = v));
      inspector.addChoice('#$n Layer', () -> ['behind', 'front'], () -> d.layer ?? 'behind', v -> editExtras(() -> d.layer = v));
      inspector.addChoice('#$n Sings with', () -> ['none', 'player', 'opponent'], () -> d.sings ?? 'none', v -> editExtras(() -> d.sings = v));
      inspector.addNumber('#$n Start (ms)', () -> d.start ?? 0.0, v -> editExtras(() -> d.start = Math.max(0, v)), 100);
      inspector.addNumber('#$n End (ms)', () -> d.end ?? -1.0, v -> editExtras(() -> d.end = v), 100, -1);
      inspector.addButtons([
        {caption: 'Remove #$n', fn: () -> editExtras(() -> cl.remove(d))}]);
    }
    inspector.addChoice('New character', () -> CharacterDataParser.listCharacterIds(), () -> newExtraChar, v -> newExtraChar = v);
    inspector.addButtons([
      {
        caption: 'Add character',
        fn: addExtraCharacter
      }
    ]);
    inspector.addChoice('Swap who', () -> ['player', 'opponent', 'girlfriend'], () -> swapSide, v -> swapSide = v);
    inspector.addButtons([{caption: 'Swap at playhead', fn: swapCharacter, tooltip: 'From the playhead on, the chosen character (New character) replaces this one: same spot, sings with the same side'}]);
    inspector.addHeader('Stage props');
    inspector.addNote('Images from the mod\'s images/ folder (key without .png), placed on the stage.');
    for (i in 0...pl.length)
    {
      var d:Dynamic = pl[i];
      var n = i + 1;
      inspector.addText('#$n Image', () -> d.image ?? '', v -> editExtras(() -> d.image = v));
      inspector.addNumber('#$n X', () -> d.x ?? 0.0, v -> editExtras(() -> d.x = v), 10);
      inspector.addNumber('#$n Y', () -> d.y ?? 0.0, v -> editExtras(() -> d.y = v), 10);
      inspector.addNumber('#$n Scale', () -> d.scale ?? 1.0, v -> editExtras(() -> d.scale = v), 0.05, 0.05, 20);
      inspector.addNumber('#$n Angle', () -> d.angle ?? 0.0, v -> editExtras(() -> d.angle = v), 5);
      inspector.addNumber('#$n Alpha', () -> d.alpha ?? 1.0, v -> editExtras(() -> d.alpha = v), 0.1, 0, 1);
      inspector.addNumber('#$n Scroll', () -> d.scroll ?? 1.0, v -> editExtras(() -> d.scroll = v), 0.1, 0, 3);
      inspector.addChoice('#$n Layer', () -> ['behind', 'front'], () -> d.layer ?? 'behind', v -> editExtras(() -> d.layer = v));
      inspector.addNumber('#$n Start (ms)', () -> d.start ?? 0.0, v -> editExtras(() -> d.start = Math.max(0, v)), 100);
      inspector.addNumber('#$n End (ms)', () -> d.end ?? -1.0, v -> editExtras(() -> d.end = v), 100, -1);
      inspector.addButtons([{caption: 'Remove prop #$n', fn: () -> editExtras(() -> pl.remove(d))}]);
    }
    inspector.addText('New prop image', () -> newPropImage, v -> newPropImage = v);
    inspector.addButtons([
      {
        caption: 'Add prop',
        fn: () ->
        {
          if (newPropImage == '' || !Assets.exists(Paths.image(newPropImage)))
          {
            notify('Image "$newPropImage" not found (images/$newPropImage.png in an enabled mod or the game).', 0xFFFF5C5C);
            return;
          }
          editExtras(() ->
          {
            var bfp = stage?.getBoyfriend();
            pl.push({image: newPropImage, x: (bfp != null ? Math.round(bfp.x) : 400) + 0.0, y: (bfp != null ? Math.round(bfp.y) : 300) + 0.0, scale: 1.0, angle: 0.0, alpha: 1.0, scroll: 1.0, layer: 'behind', start: 0.0, end: -1.0});
            trace('[GOLDEN EDITOR] Event System: prop "$newPropImage" added');
          });
        }
      }
    ]);
  }

  function confirmThen(fn:Void->Void):Void
  {
    if (!dirty && !chartDirty)
    {
      fn();
      return;
    }
    openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved edits to "$songId"?', fn));
  }

  function editFx(fn:Void->Void):Void
  {
    if (selFx != null && trackInfo(selFx.track).locked) return lockedMsg(selFx.track);
    fn();
    FxModel.sortEffects(fx);
    changed();
  }

  function editNotes(fn:Void->Void):Void
  {
    if (selNotes.length > 0 && trackInfo(noteTrack(selNotes[0])).locked) return lockedMsg(noteTrack(selNotes[0]));
    fn();
    sortNotes();
    chartDirty = true;
    changed();
  }

  function editEvent(fn:Void->Void):Void
  {
    if (trackInfo('Chart events').locked) return lockedMsg('Chart events');
    fn();
    chartDirty = true;
    changed();
  }

  function previewOne(f:Fx):Void
  {
    var one = FxModel.emptyProject(songId);
    var c = FxModel.clone(f);
    c.time = 0;
    one.effects.push(c);
    var r = new FxRuntime(one, host);
    previewRuntimes.push(r);
    r.update(0, 0);
  }

  var previewRuntimes:Array<FxRuntime> = [];
  var previewClock:Map<FxRuntime, Float> = [];

  function convertToChartEvent(f:Fx):Void
  {
    if (trackInfo('Chart events').locked) return lockedMsg('Chart events');
    var ti = FxModel.typeInfo(f.type);
    if (chart == null || ti?.native == null) return;
    var value:Dynamic = null;
    // Reuse the runtime's translation by capturing what it would send.
    var capture = new CaptureHost(host);
    var one = FxModel.emptyProject(songId);
    var c = FxModel.clone(f);
    one.effects.push(c);
    new FxRuntime(one, capture).update(c.time, 0);
    if (capture.kind == null) return;
    if (chart.events == null) chart.events = [];
    (chart.events : Array<Dynamic>).push({t: f.time, e: capture.kind, v: capture.value});
    fx.effects.remove(f);
    selFx = null;
    chartDirty = true;
    changed();
    inspectorDirty = true;
    notify('Converted to FNF chart event "${capture.kind}" at ${FxModel.fmtTime(f.time)}.');
  }

  // ---- timeline ----------------------------------------------------------------------------------

  // ---- layout (resizable timeline) -----------------------------------------------------------------

  var panelBgs:Array<FlxSprite> = [];
  var centreRects:Array<FlxSprite> = [];
  var frameRects:Array<FlxSprite> = [];
  var browserTop:Int = 0;
  var transport:FlxSpriteGroup;
  var transportBg:FlxSprite;
  var tbStart:EButton;
  var tbBack:EButton;
  var tbFwd:EButton;
  var tbStop:EButton;
  var tbGame:EButton;
  var tbZoomOut:EButton;
  var tbZoomIn:EButton;
  var tlPanel:FlxSprite;
  var splitter:FlxSprite;
  var splitterGrip:FlxSprite;
  var tlButtons:Array<{b:EButton, right:Bool}> = [];
  var tlSelInfo:FlxText;
  var playLine:FlxSprite;
  var playHead:FlxSprite;
  var gizmo:FlxSprite;
  var tabChips:Map<String, CategoryChip> = [];
  /** Preview monitor rectangle (screen pixels). */
  var pvX:Float = 0;
  var pvY:Float = 0;
  var pvW:Float = 0;
  var pvH:Float = 0;

  /** Zoom that shows the whole 1280x720 game in the preview monitor. */
  function previewBase():Float
    return pvW / FlxG.width;

  function layoutPreviewRect():Void
  {
    var areaW:Float = FlxG.width - leftW - rightW - 20;
    var areaH = tlTop() - GoldenEditorState.TOP - TRANSPORT_H - 16;
    var w = areaW, h = w * 9 / 16;
    if (h > areaH)
    {
      h = areaH;
      w = h * 16 / 9;
    }
    pvW = Math.round(w);
    pvH = Math.round(h);
    pvX = Math.round(leftW + (FlxG.width - leftW - rightW - pvW) / 2);
    pvY = GoldenEditorState.TOP + 8 + Math.round((areaH - pvH) / 2);
  }

  /** Put the preview cameras on the monitor; `zoomScale` keeps the user's zoom relative to the fit. */
  function applyPreviewCameras(zoomScale:Float):Void
  {
    var centre = monitorWorldCentre();
    var s = previewBase();
    camWorld.zoom = camWorld.zoom * zoomScale;
    previewFocus(centre.x, centre.y);
    // HUD / top: the 1280x720 game screen fills the monitor exactly
    for (c in [camPreviewHUD, camPreviewTop])
    {
      c.zoom = s;
      c.scroll.set((FlxG.width / 2 * (1 - s) - pvX) / s, (FlxG.height / 2 * (1 - s) - pvY) / s);
    }
  }

  /** Scroll the stage camera so that world point (cx, cy) is in the middle of the preview monitor. */
  public function previewFocus(cx:Float, cy:Float):Void
  {
    var z = camWorld.zoom;
    camWorld.scroll.set(cx - (pvX + pvW / 2 + FlxG.width / 2 * (z - 1)) / z, cy - (pvY + pvH / 2 + FlxG.height / 2 * (z - 1)) / z);
  }

  /** World point in the middle of the preview monitor. */
  function monitorWorldCentre():{x:Float, y:Float}
  {
    var z = camWorld.zoom;
    return {x: camWorld.scroll.x + (pvX + pvW / 2 + FlxG.width / 2 * (z - 1)) / z, y: camWorld.scroll.y + (pvY + pvH / 2 + FlxG.height / 2 * (z - 1)) / z};
  }

  /** Zoom the stage camera around the middle of the monitor. */
  public function previewZoomTo(z:Float):Void
  {
    var c = monitorWorldCentre();
    camWorld.zoom = Math.max(0.05, Math.min(8, z));
    previewFocus(c.x, c.y);
  }

  /** Place every panel for the current timeline height (also after dragging the splitter). */
  function relayout():Void
  {
    var oldBase = pvW > 0 ? previewBase() : 0.0;
    layoutPreviewRect();
    if (oldBase > 0) applyPreviewCameras(previewBase() / oldBase);
    else
    {
      applyPreviewCameras(1);
      previewZoomTo(previewBase());
    }
    var top = tlTop();
    var panelH = top - GoldenEditorState.TOP;
    for (s in panelBgs)
    {
      s.setGraphicSize(Std.int(s == panelBgs[0] ? leftW : rightW), Std.int(panelH));
      s.updateHitbox();
    }
    // centre background around the monitor (top, bottom, left, right) and a thin monitor frame
    var cx0 = leftW, cx1 = FlxG.width - rightW, cy0 = GoldenEditorState.TOP, cy1 = top;
    var boxes = [
      [cx0, cy0, cx1 - cx0, pvY - cy0], [cx0, pvY + pvH, cx1 - cx0, cy1 - pvY - pvH],
      [cx0, pvY, pvX - cx0, pvH], [pvX + pvW, pvY, cx1 - pvX - pvW, pvH]
    ];
    for (i in 0...4)
      place(centreRects[i], boxes[i][0], boxes[i][1], boxes[i][2], boxes[i][3]);
    var fr = [[pvX - 2, pvY - 2, pvW + 4, 2], [pvX - 2, pvY + pvH, pvW + 4, 2], [pvX - 2, pvY, 2, pvH], [pvX + pvW, pvY, 2, pvH]];
    for (i in 0...4)
      place(frameRects[i], fr[i][0], fr[i][1], fr[i][2], fr[i][3]);
    browser.setHeight(top - browserTop - 4);
    inspector.setHeight(Std.int(top - GoldenEditorState.TOP - 10));
    for (c in tabChips)
      c.visible = c.y + RAIL_H < top - 2;
    // transport bar under the monitor
    var ty = pvY + pvH + 10;
    var tx = leftW + 10, tw = FlxG.width - leftW - rightW - 20;
    transportBg.setGraphicSize(tw, TRANSPORT_H - 6);
    transportBg.updateHitbox();
    transportBg.setPosition(tx, ty);
    var cx = tx + tw / 2;
    tbStart.setPosition(cx - 116, ty + 3);
    tbBack.setPosition(cx - 82, ty + 3);
    playButton.setPosition(cx - 46, ty + 2);
    tbFwd.setPosition(cx + 52, ty + 3);
    tbStop.setPosition(cx + 86, ty + 3);
    tlTime.setPosition(tx + 12, ty + 8);
    tlInfo.setPosition(tx + 12, ty + 26);
    tlInfo.visible = cx - 116 - (tx + 12) > 150;
    tbZoomIn.setPosition(tx + tw - 32, ty + 4);
    tbZoomOut.setPosition(tx + tw - 62, ty + 4);
    tbGame.setPosition(tx + tw - 160, ty + 4);
    for (b in [tbStart, tbBack, playButton, tbFwd, tbStop, tbZoomIn, tbZoomOut, tbGame])
      b.relog();
    // timeline
    tlPanel.setGraphicSize(FlxG.width, tlHeight);
    tlPanel.updateHitbox();
    tlPanel.setPosition(0, top);
    splitter.setPosition(0, top - 2);
    splitterGrip.setPosition(FlxG.width / 2 - 22, top - 2);
    var lx = 8.0, rx = FlxG.width - 8.0;
    for (e in tlButtons)
    {
      if (e.right)
      {
        rx -= e.b.bw;
        e.b.setPosition(rx, top + 7);
        rx -= 4;
      }
      else
      {
        e.b.setPosition(lx, top + 7);
        lx += e.b.bw + 4;
      }
      e.b.relog();
    }
    tlSelInfo.setPosition(lx + 12, top + 12);
    tlSelInfo.fieldWidth = rx - lx - 24;
    if (tlBmp != null) tlBmp.dispose();
    tlBmp = new BitmapData(FlxG.width, tlHeight - HEAD, true, 0);
    tlGrid.loadGraphic(tlBmp);
    tlGrid.setPosition(0, top + HEAD);
    tlDirty = true;
    EditorUI.mapLog('timeline:splitter', 0, top - 3, FlxG.width, 6);
  }

  static function place(s:FlxSprite, x:Float, y:Float, w:Float, h:Float):Void
  {
    s.visible = w >= 1 && h >= 1;
    if (!s.visible) return;
    s.setGraphicSize(Std.int(w), Std.int(h));
    s.updateHitbox();
    s.setPosition(x, y);
  }

  // ---- timeline geometry -------------------------------------------------------------------------

  /** Rows of the timeline, top to bottom, with their height and (effect tracks) the lane of each effect. */
  var rowGeo:Array<{name:String, y:Float, h:Float, lanes:Int}> = [];
  var laneOf:Map<String, Int> = [];
  var vScroll:Float = 0;
  var contentRowsH:Float = 0;

  inline function tracksTop():Float
    return tlTop() + HEAD + RULER;

  inline function tracksH():Float
    return tlHeight - HEAD - RULER - SCROLL_H;

  function computeRows():Void
  {
    rowGeo = [];
    laneOf = [];
    var y = 0.0;
    var minMs = 70 / pps * 1000; // markers / short clips keep room for their label
    for (name in rowsList())
    {
      var folded = collapsedTracks.get(name) == true;
      var lanes = 1;
      if (name != 'Player notes' && name != 'Opponent notes' && name != 'Chart events')
      {
        var ends:Array<Float> = [];
        for (f in fx.effects)
        {
          if (f.track != name) continue;
          var s = f.time, e = f.time + Math.max(f.duration, minMs);
          var l = 0;
          while (l < ends.length && ends[l] > s + 0.5)
            l++;
          if (l == ends.length) ends.push(e);
          else
            ends[l] = e;
          laneOf.set(f.id, l);
        }
        lanes = Std.int(Math.max(1, ends.length));
      }
      var h = folded ? COLLAPSED_H : (name == 'Player notes' || name == 'Opponent notes' ? NOTES_H : lanes * LANE_H + 4);
      rowGeo.push({name: name, y: y, h: h, lanes: lanes});
      y += h + 2;
    }
    contentRowsH = y;
    vScroll = Math.max(0, Math.min(Math.max(0, contentRowsH - tracksH()), vScroll));
  }

  function rowAt(viewY:Float):Null<String>
  {
    var r = rowGeoAt(viewY);
    return r?.name;
  }

  function rowGeoAt(viewY:Float):Null<{name:String, y:Float, h:Float, lanes:Int}>
  {
    var ry = viewY - tracksTop() + vScroll;
    for (r in rowGeo)
      if (ry >= r.y && ry < r.y + r.h + 2) return r;
    return null;
  }

  function fitTimeline():Void
  {
    pps = Math.max(10, Math.min(1200, (FlxG.width - NAME_W - 30) / Math.max(1, songLength / 1000)));
    scrollMs = 0;
    tlDirty = true;
  }

  function cycleSnap():Void
  {
    snap = switch (snap)
    {
      case 'beat': 'step';
      case 'step': 'time';
      case 'time': 'off';
      default: 'beat';
    }
    notify('Snap: ${snapName()}');
    tlDirty = true;
  }

  function snapName():String
    return snap == 'time' ? '0.1s' : snap;

  function snapTime(ms:Float):Float
  {
    var s = snap == 'beat' ? beatMs() : (snap == 'step' ? stepMs() : (snap == 'time' ? 100.0 : 0.0));
    return s <= 0 ? Math.max(0, ms) : Math.max(0, Math.round(ms / s) * s);
  }

  inline function xToMs(x:Float):Float
    return scrollMs + (x - NAME_W) / pps * 1000;

  inline function msToX(ms:Float):Float
    return NAME_W + (ms - scrollMs) / 1000 * pps;

  // ---- timeline drawing --------------------------------------------------------------------------

  var tlShape:openfl.display.Shape = new openfl.display.Shape();

  static inline function rgb(c:Int):Int
    return c & 0xFFFFFF;

  function drawGlyph(name:String, size:Int, x:Float, y:Float, color:Int):Void
  {
    var g = FxIcons.glyphBitmap(name, size);
    var m = new openfl.geom.Matrix();
    m.translate(Std.int(x), Std.int(y));
    var ct = new openfl.geom.ColorTransform(((color >> 16) & 0xFF) / 255, ((color >> 8) & 0xFF) / 255, (color & 0xFF) / 255, 1);
    tlBmp.draw(g, m, ct, null, null, true);
  }

  function redrawTimeline():Void
  {
    tlDirty = false;
    computeRows();
    var b = tlBmp;
    var w = FlxG.width;
    var bh = b.height;
    b.fillRect(b.rect, 0xFF0F0F0F);
    clipLabel = 0;
    var gr = tlShape.graphics;
    gr.clear();
    // ruler: bars (numbered) and beats
    b.fillRect(new Rectangle(NAME_W, 0, w - NAME_W, RULER), 0xFF181818);
    var bm = beatMs();
    var labels = 0;
    for (t in tlRuler)
      t.text = '';
    var beat = Math.floor(scrollMs / bm);
    var barPx = pps * bm * 4 / 1000;
    var labelEvery = barPx > 70 ? 1 : (barPx > 30 ? 2 : (barPx > 14 ? 4 : 8));
    var rowsTop = RULER;
    var rowsBottom = bh - SCROLL_H;
    while (true)
    {
      var x = msToX(beat * bm);
      if (x > w) break;
      if (x >= NAME_W)
      {
        var bar = beat % 4 == 0;
        b.fillRect(new Rectangle(x, bar ? 6 : 15, 1, bar ? RULER - 6 : RULER - 15), bar ? 0xFF6A6A6A : 0xFF383838);
        b.fillRect(new Rectangle(x, rowsTop, 1, rowsBottom - rowsTop), bar ? 0xFF232323 : 0xFF191919);
        var barNo = Std.int(beat / 4);
        if (bar && barNo % labelEvery == 0 && labels < tlRuler.length)
        {
          tlRuler[labels].text = '${barNo + 1}   ${FxModel.fmtTime(beat * bm).split(".")[0]}';
          tlRuler[labels].setPosition(x + 3, tlTop() + HEAD + 2);
          labels++;
        }
      }
      beat++;
    }
    // rows
    for (t in tlNames)
    {
      t.text = '';
      t.visible = false;
    }
    var nameIdx = 0;
    for (r in rowGeo)
    {
      var y = rowsTop + r.y - vScroll;
      if (y + r.h < rowsTop || y > rowsBottom) continue;
      var info = trackInfo(r.name);
      var col = FxIcons.trackColor(r.name);
      var folded = collapsedTracks.get(r.name) == true;
      // header
      var hy = Math.max(rowsTop, y), hh = Math.min(y + r.h, rowsBottom) - hy;
      if (hh <= 0) continue;
      b.fillRect(new Rectangle(0, hy, NAME_W - 2, hh), 0xFF191919);
      b.fillRect(new Rectangle(0, hy, 4, hh), 0xFF000000 | rgb(col));
      // lane background
      b.fillRect(new Rectangle(NAME_W, hy, w - NAME_W, hh), info.locked ? 0xFF1B1616 : 0xFF141414);
      if (info.locked)
      {
        var sx = NAME_W - ((scrollMs / 1000 * pps) % 12);
        while (sx < w)
        {
          b.fillRect(new Rectangle(sx, hy, 2, hh), 0x22FF7A5C);
          sx += 12;
        }
      }
      if (y >= rowsTop && y + 16 <= rowsBottom)
      {
        // arrow, icon, name, lock
        // fold arrow: pointing down when open, right when folded
        gr.beginFill(0xA0A0A0, 1);
        if (folded)
        {
          gr.moveTo(10, y + 3);
          gr.lineTo(15, y + 7);
          gr.lineTo(10, y + 11);
        }
        else
        {
          gr.moveTo(9, y + 7);
          gr.lineTo(17, y + 7);
          gr.lineTo(13, y + 12);
        }
        gr.endFill();
        drawGlyph(FxIcons.TRACK_ICONS.get(r.name) ?? 'event', folded ? 10 : 14, 22, y + (folded ? 2 : 4), col);
        if (nameIdx < tlNames.length)
        {
          var nt = tlNames[nameIdx++];
          nt.text = r.name;
          nt.size = folded ? 10 : 11;
          nt.color = info.locked ? 0xFFA0A0A0 : 0xFFF4EEDD;
          nt.setPosition(42, tlTop() + HEAD + y + (folded ? 0 : 3));
          nt.visible = true;
        }
        // lock button (right of the header)
        var lx = NAME_W - 22, ly = y + (folded ? 1 : 4);
        b.fillRect(new Rectangle(lx, ly + 5, 12, 8), info.locked ? 0xFFFF7A5C : 0xFF4ADE80);
        b.fillRect(new Rectangle(lx + 2, ly, 2, 6), info.locked ? 0xFFFF7A5C : 0xFF4ADE80);
        b.fillRect(new Rectangle(lx + 8, ly + (info.locked ? 0 : 2), 2, info.locked ? 6 : 3), info.locked ? 0xFFFF7A5C : 0xFF4ADE80);
        b.fillRect(new Rectangle(lx + 2, ly, 8, 2), info.locked ? 0xFFFF7A5C : 0xFF4ADE80);
      }
      // contents
      if (r.name == 'Player notes' || r.name == 'Opponent notes')
      {
        var pl = r.name == 'Player notes';
        var cols = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];
        var laneH = folded ? 3 : 7;
        for (n in notes())
        {
          var d = Std.int(n.d);
          if ((d < 4) != pl) continue;
          var x = msToX(n.t);
          if (x < NAME_W - 4 || x > w) continue;
          var sel = selNotes.contains(n);
          var lane = d % 4;
          var ny = y + 3 + lane * laneH;
          if (ny < rowsTop || ny > rowsBottom - laneH) continue;
          var sus:Float = n.l ?? 0.0;
          if (sus > 0) b.fillRect(new Rectangle(x, ny + laneH / 2 - 1, Math.max(1, sus / 1000 * pps), 2), (cols[lane] & 0xFFFFFF) | 0x99000000);
          b.fillRect(new Rectangle(x - 2, ny, 5, laneH - 1), sel ? 0xFFFFFFFF : cols[lane]);
        }
      }
      else if (r.name == 'Chart events')
      {
        for (e in events())
        {
          var x = msToX(e.t);
          if (x < NAME_W - 4 || x > w) continue;
          var cy = y + r.h / 2;
          gr.beginFill(e == selEvent ? 0xFFFFFF : rgb(col), 1);
          var s = folded ? 4 : 7;
          gr.moveTo(x, cy - s);
          gr.lineTo(x + s, cy);
          gr.lineTo(x, cy + s);
          gr.lineTo(x - s, cy);
          gr.endFill();
        }
      }
      else
      {
        for (f in fx.effects)
        {
          if (f.track != r.name) continue;
          var x0 = msToX(f.time), x1 = msToX(f.time + Math.max(f.duration, 0));
          var zero = f.duration <= 0;
          if (x1 + (zero ? 80 : 0) < NAME_W || x0 > w) continue;
          var lane = folded ? 0 : (laneOf.get(f.id) ?? 0);
          var by = y + 2 + lane * LANE_H;
          var bhh = folded ? COLLAPSED_H - 4 : LANE_H - 3;
          if (by < rowsTop - 1 || by + bhh > rowsBottom + 1) continue;
          var sel = f == selFx;
          var c = f.enabled == false ? 0x4A4458 : rgb(col);
          var title = FxModel.typeInfo(f.type)?.title ?? f.type;
          if (zero)
          {
            // instant effect: a diamond marker with its name next to it
            var cy = by + bhh / 2, s = bhh / 2;
            if (sel)
            {
              gr.beginFill(0xF5C542, 1);
              gr.moveTo(x0, cy - s - 2);
              gr.lineTo(x0 + s + 2, cy);
              gr.lineTo(x0, cy + s + 2);
              gr.lineTo(x0 - s - 2, cy);
              gr.endFill();
            }
            gr.beginFill(c, 1);
            gr.moveTo(x0, cy - s);
            gr.lineTo(x0 + s, cy);
            gr.lineTo(x0, cy + s);
            gr.lineTo(x0 - s, cy);
            gr.endFill();
            if (!folded && clipLabel < tlClips.length && x0 + 8 > NAME_W)
            {
              var lt = tlClips[clipLabel++];
              lt.text = title;
              lt.color = 0xFFDDDDDD;
              lt.setPosition(x0 + s + 3, tlTop() + HEAD + by + 3);
              lt.fieldWidth = 140;
              lt.wordWrap = false;
              lt.visible = true;
            }
            continue;
          }
          var cx0 = Math.max(NAME_W, x0), cw = Math.max(4, x1 - cx0);
          if (sel)
          {
            gr.beginFill(0xF5C542, 1);
            gr.drawRoundRect(cx0 - 2, by - 2, cw + 4, bhh + 4, 10, 10);
            gr.endFill();
          }
          gr.beginFill(c, sel ? 1 : 0.88);
          gr.drawRoundRect(cx0, by, cw, bhh, 8, 8);
          gr.endFill();
          if (!folded)
          {
            gr.beginFill(0xFFFFFF, 0.16);
            gr.drawRoundRect(cx0 + 1, by + 1, cw - 2, 5, 6, 6);
            gr.endFill();
            // resize grip at the end
            if (cw > 16)
            {
              gr.beginFill(0x000000, 0.35);
              gr.drawRect(cx0 + cw - 6, by + 5, 1, bhh - 10);
              gr.drawRect(cx0 + cw - 4, by + 5, 1, bhh - 10);
              gr.endFill();
            }
          }
          if (!folded && cw > 24)
          {
            iconQueue.push({name: FxIcons.forItem('fx', f.type), x: cx0 + 4, y: by + 3});
            if (cw > 44 && clipLabel < tlClips.length)
            {
              var lt = tlClips[clipLabel++];
              lt.text = f.label != null && f.label != '' ? f.label : title;
              lt.color = 0xFF120E18;
              lt.setPosition(cx0 + 21, tlTop() + HEAD + by + 3);
              lt.fieldWidth = cw - 28;
              lt.wordWrap = false;
              lt.visible = true;
            }
          }
        }
      }
      if (y >= rowsTop && y + r.h <= rowsBottom + 2)
      {
        EditorUI.mapLog('track:${r.name}', NAME_W, tlTop() + HEAD + y, w - NAME_W, r.h);
        EditorUI.mapLog('lock:${r.name}', NAME_W - 22, tlTop() + HEAD + y + (folded ? 1 : 4), 12, 13);
        EditorUI.mapLog('collapse:${r.name}', 4, tlTop() + HEAD + y, 30, Math.min(r.h, 16));
      }
    }
    b.draw(tlShape, null, null, null, null, true);
    for (q in iconQueue)
      drawGlyph(q.name, 13, q.x, q.y, 0x120E18);
    iconQueue = [];
    // header column edge + ruler corner
    b.fillRect(new Rectangle(NAME_W - 2, 0, 2, bh), 0xFF252525);
    b.fillRect(new Rectangle(0, 0, NAME_W - 2, RULER), 0xFF181818);
    // scrollbars: horizontal (song) and vertical (tracks)
    var sbY = bh - SCROLL_H + 2;
    b.fillRect(new Rectangle(NAME_W, sbY, w - NAME_W - 4, SCROLL_H - 4), 0xFF181818);
    var visMs = (w - NAME_W) / pps * 1000;
    var total = Math.max(songLength, scrollMs + visMs);
    var tx0 = NAME_W + (scrollMs / total) * (w - NAME_W - 4);
    var tw = Math.max(24, visMs / total * (w - NAME_W - 4));
    b.fillRect(new Rectangle(tx0, sbY, tw, SCROLL_H - 4), 0xFF4A4A4A);
    hThumb = {x: tx0, w: tw};
    if (contentRowsH > tracksH())
    {
      var vh = tracksH();
      var th = Math.max(20, vh * vh / contentRowsH);
      var ty = RULER + (vScroll / (contentRowsH - vh)) * (vh - th);
      b.fillRect(new Rectangle(w - 6, RULER, 4, vh), 0xFF181818);
      b.fillRect(new Rectangle(w - 6, ty, 4, th), 0xFF4A4A4A);
    }
    for (i in clipLabel...tlClips.length)
      tlClips[i].visible = false;
    tlGrid.dirty = true;
    tlInfo.text = 'bar ${Math.floor(playhead / beatMs() / 4) + 1}  beat ${Math.floor(playhead / beatMs()) % 4 + 1}   ${Math.round(bpm)} BPM';
    if (snapButton.caption != 'Snap: ${snapName()}') snapButton.setCaption('Snap: ${snapName()}');
    tlSelInfo.text = selectionSummary();
    EditorUI.mapLog('timeline:ruler', NAME_W, tlTop() + HEAD, w - NAME_W, RULER);
    placePlayhead();
  }

  var iconQueue:Array<{name:String, x:Float, y:Float}> = [];
  var hThumb:{x:Float, w:Float} = {x: 0, w: 0};

  function selectionSummary():String
  {
    if (selFx != null)
      return '${FxModel.typeInfo(selFx.type)?.title ?? selFx.type}  ${FxModel.fmtTime(selFx.time)}' + (selFx.duration > 0 ? ' - ${FxModel.fmtTime(selFx.time + selFx.duration)}' : '') + '  (${selFx.track})';
    if (selNotes.length > 0) return '${selNotes.length} note${selNotes.length > 1 ? "s" : ""} selected';
    if (selEvent != null) return 'Chart event ${selEvent.e} at ${FxModel.fmtTime(selEvent.t)}';
    return '${fx.effects.length} effects   drag clips to move, drag their end to resize';
  }

  /** The playhead is its own sprite, so playback does not redraw the whole timeline every frame. */
  function placePlayhead():Void
  {
    var px = msToX(playhead);
    var vis = px >= NAME_W && px < FlxG.width;
    playLine.visible = playHead.visible = vis;
    if (!vis) return;
    var top = tlTop() + HEAD;
    playLine.setGraphicSize(2, Std.int(tlHeight - HEAD - SCROLL_H));
    playLine.updateHitbox();
    playLine.setPosition(px - 1, top);
    playHead.setPosition(px - 6.5, top + 2);
    tlTime.text = '${FxModel.fmtTime(playhead)}  /  ${FxModel.fmtTime(songLength)}';
  }

  // ---- timeline mouse ----------------------------------------------------------------------------

  var splitDrag:Null<{y0:Float, h0:Int}> = null;
  var hScrollDrag:Null<{x0:Float, s0:Float}> = null;

  function timelineMouse():Void
  {
    var p = FlxG.mouse.getViewPosition(camUI);
    var top = tlTop() + HEAD;
    var tlBottom = tlTop() + tlHeight;
    // splitter: drag the top edge of the timeline to resize it
    var onSplit = Math.abs(p.y - tlTop()) <= 4;
    splitterGrip.color = onSplit || splitDrag != null ? 0xFFF5C542 : 0xFF5A5A5A;
    if (FlxG.mouse.justPressed && onSplit)
    {
      splitDrag = {y0: p.y, h0: tlHeight};
      p.put();
      return;
    }
    if (splitDrag != null)
    {
      if (FlxG.mouse.pressed)
      {
        var nh = Std.int(Math.max(MIN_TL, Math.min(MAX_TL, splitDrag.h0 - (p.y - splitDrag.y0))));
        if (nh != tlHeight)
        {
          tlHeight = nh;
          relayout();
        }
      }
      else
      {
        splitDrag = null;
        trace('[GOLDEN EDITOR] Event System: timeline height $tlHeight');
      }
      p.put();
      return;
    }
    var inTl = p.y >= top && p.y < tlBottom;
    // horizontal scrollbar
    var sbTop = tlBottom - SCROLL_H;
    if (FlxG.mouse.justPressed && inTl && p.y >= sbTop && p.x >= NAME_W)
    {
      if (p.x >= hThumb.x && p.x <= hThumb.x + hThumb.w) hScrollDrag = {x0: p.x, s0: scrollMs};
      else
        scrollMs = Math.max(0, scrollMs + (p.x < hThumb.x ? -1 : 1) * (FlxG.width - NAME_W) / pps * 800);
      tlDirty = true;
      p.put();
      return;
    }
    if (hScrollDrag != null)
    {
      if (FlxG.mouse.pressed)
      {
        var visMs = (FlxG.width - NAME_W) / pps * 1000;
        var total = Math.max(songLength, scrollMs + visMs);
        scrollMs = Math.max(0, hScrollDrag.s0 + (p.x - hScrollDrag.x0) / (FlxG.width - NAME_W - 4) * total);
        tlDirty = true;
      }
      else
        hScrollDrag = null;
      p.put();
      return;
    }
    if (inTl && FlxG.mouse.wheel != 0)
    {
      if (FlxG.keys.pressed.CONTROL)
      {
        // zoom around the time under the mouse
        var at = xToMs(Math.max(NAME_W, p.x));
        zoomTimeline(FlxG.mouse.wheel > 0 ? 1.2 : 1 / 1.2);
        scrollMs = Math.max(0, at - (Math.max(NAME_W, p.x) - NAME_W) / pps * 1000);
      }
      else if (FlxG.keys.pressed.SHIFT || p.x < NAME_W) vScroll = Math.max(0, vScroll - FlxG.mouse.wheel * 24);
      else
        scrollMs = Math.max(0, scrollMs - FlxG.mouse.wheel * 120000 / pps);
      tlDirty = true;
    }
    if (FlxG.mouse.justPressed && inTl && p.y < sbTop)
    {
      var ms = xToMs(p.x);
      trace('[GOLDEN EDITOR] Event System: timeline click at ${Std.int(p.x)},${Std.int(p.y)} (${rowAt(p.y) ?? "ruler"}, ${Math.round(ms)} ms)');
      if (p.y < top + RULER && p.x >= NAME_W)
      {
        setPlayhead(snap == 'off' ? ms : snapTime(ms));
        drag = {kind: 'scrub', startMs: ms, mx: p.x, orig: [], origDur: 0};
      }
      else
      {
        var row = rowAt(p.y);
        if (row != null && p.x >= NAME_W - 26 && p.x < NAME_W - 4)
        {
          var t = trackInfo(row);
          t.locked = !t.locked;
          UISound.play(Toggle);
          trace('[GOLDEN EDITOR] Event System: track "$row" ${t.locked ? "locked" : "unlocked"}');
          notify('Track "$row" ${t.locked ? "locked" : "unlocked"}');
          tlDirty = inspectorDirty = true;
        }
        else if (row != null && p.x < NAME_W - 26)
        {
          collapsedTracks.set(row, collapsedTracks.get(row) != true);
          UISound.play(Scroll);
          trace('[GOLDEN EDITOR] Event System: track "$row" ${collapsedTracks.get(row) ? "collapsed" : "expanded"}');
          tlDirty = true;
        }
        else if (row != null && p.x >= NAME_W)
          pickAt(row, ms, p.x, p.y);
      }
    }
    if (drag != null && FlxG.mouse.pressed)
    {
      var dms = (p.x - drag.mx) / pps * 1000;
      switch (drag.kind)
      {
        case 'scrub':
          setPlayhead(Math.max(0, xToMs(p.x)));
        case 'fx' if (selFx != null):
          selFx.time = snapTime(drag.orig[0] + dms);
          tlDirty = true;
        case 'fxResize' if (selFx != null):
          selFx.duration = Math.max(0, snapTime(drag.orig[0] + drag.origDur + dms) - drag.orig[0]);
          tlDirty = true;
        case 'notes':
          for (i in 0...selNotes.length)
            selNotes[i].t = Math.max(0, snap == 'off' ? drag.orig[i] + dms : drag.orig[i] + Math.round(dms / stepMs()) * stepMs());
          tlDirty = true;
        case 'event' if (selEvent != null):
          selEvent.t = snapTime(drag.orig[0] + dms);
          tlDirty = true;
        default:
      }
      // dragging near the edges scrolls the timeline
      if (drag.kind != 'scrub' && p.x > FlxG.width - 30) scrollMs += 2000 / pps * 10;
      if (drag.kind != 'scrub' && p.x < NAME_W + 10 && scrollMs > 0) scrollMs = Math.max(0, scrollMs - 2000 / pps * 10);
    }
    if (drag != null && FlxG.mouse.justReleased)
    {
      var k = drag.kind;
      var movedPx = Math.abs(p.x - drag.mx);
      drag = null;
      if (k != 'scrub' && movedPx > 2)
      {
        if (k == 'notes')
        {
          sortNotes();
          chartDirty = true;
        }
        if (k == 'event') chartDirty = true;
        FxModel.sortEffects(fx);
        trace('[GOLDEN EDITOR] Event System: $k moved/resized');
        changed();
        inspectorDirty = true;
      }
    }
    p.put();
  }

  function pickAt(row:String, ms:Float, px:Float, py:Float):Void
  {
    var tol = 6 / pps * 1000;
    var locked = trackInfo(row).locked;
    selFx = null;
    selEvent = null;
    if (!FlxG.keys.pressed.SHIFT) selNotes = [];
    if (row == 'Player notes' || row == 'Opponent notes')
    {
      var best:Dynamic = null, bd = tol;
      for (n in notes())
      {
        if ((Std.int(n.d) < 4) != (row == 'Player notes')) continue;
        var d = Math.abs(n.t - ms);
        if (d <= bd)
        {
          bd = d;
          best = n;
        }
      }
      if (best != null)
      {
        if (!selNotes.contains(best)) selNotes.push(best);
        if (!locked) drag = {kind: 'notes', startMs: ms, mx: px, orig: [for (n in selNotes) n.t], origDur: 0};
      }
    }
    else if (row == 'Chart events')
    {
      for (e in events())
        if (Math.abs(e.t - ms) <= tol)
        {
          selEvent = e;
          if (!locked) drag = {kind: 'event', startMs: ms, mx: px, orig: [e.t], origDur: 0};
          break;
        }
    }
    else
    {
      // the lane under the mouse (expanded tracks stack overlapping clips)
      var g = rowGeoAt(py);
      var folded = collapsedTracks.get(row) == true;
      var lane = g == null || folded ? -1 : Std.int((py - tracksTop() + vScroll - g.y - 2) / LANE_H);
      var i = fx.effects.length - 1;
      var labelMs = 70 / pps * 1000;
      while (i >= 0)
      {
        var f = fx.effects[i--];
        if (f.track != row) continue;
        if (lane >= 0 && (laneOf.get(f.id) ?? 0) != lane) continue;
        var end = f.time + Math.max(f.duration, f.duration <= 0 ? labelMs : tol);
        if (ms >= f.time - tol && ms <= end)
        {
          selFx = f;
          var nearEnd = f.duration > 0 && Math.abs(ms - (f.time + f.duration)) <= tol;
          if (!locked) drag = {kind: nearEnd ? 'fxResize' : 'fx', startMs: ms, mx: px, orig: [f.time], origDur: f.duration};
          break;
        }
      }
    }
    if (locked && (selFx != null || selNotes.length > 0 || selEvent != null)) setStatus('Track "$row" is locked: selected for viewing only');
    inspectorDirty = tlDirty = true;
  }

  // ---- preview: select and move things visually -------------------------------------------------

  /** What is selected in the preview: a character, a stage object, an extra prop, or the selected text/image effect. */
  var pvSel:Null<{kind:String, key:String}> = null;
  var pvDrag:Null<{mx:Float, my:Float, ox:Float, oy:Float, moved:Bool}> = null;

  /** Screen position of a point on a camera (any preview camera). */
  static function camToScreen(cam:FlxCamera, wx:Float, wy:Float):{x:Float, y:Float}
    return {x: (wx - cam.scroll.x - cam.viewMarginX) * cam.zoom + cam.x, y: (wy - cam.scroll.y - cam.viewMarginY) * cam.zoom + cam.y};

  /** Screen rectangle of the current preview selection (for the gold selection frame). */
  function pvSelRect():Null<{x:Float, y:Float, w:Float, h:Float}>
  {
    if (pvSel == null) return null;
    switch (pvSel.kind)
    {
      case 'overlay':
        if (selFx == null || selFx.id != pvSel.key) return null;
        var pr:Dynamic = selFx.params;
        var w:Float, h:Float;
        if (selFx.type == 'text')
        {
          var sz:Float = pr.size ?? 64.0;
          var lines = Std.string(pr.text ?? '').split('\n');
          var longest = 0;
          for (l in lines)
            longest = Std.int(Math.max(longest, l.length));
          w = Math.max(40, longest * sz * 0.62);
          h = lines.length * sz * 1.15;
        }
        else
        {
          var sc:Float = pr.scale ?? 1.0;
          w = 300 * sc;
          h = 200 * sc;
        }
        var cam = camPreviewHUD;
        var a = camToScreen(cam, (pr.x ?? 640.0) - w / 2, (pr.y ?? 360.0) - h / 2);
        return {x: a.x, y: a.y, w: w * cam.zoom, h: h * cam.zoom};
      default:
        var s = pvSprite(pvSel);
        if (s == null) return null;
        var a = camToScreen(camWorld, s.x, s.y);
        return {x: a.x, y: a.y, w: s.width * camWorld.zoom, h: s.height * camWorld.zoom};
    }
  }

  function pvSprite(sel:{kind:String, key:String}):Null<FlxSprite>
  {
    return switch (sel.kind)
    {
      case 'char': chars.get(sel.key);
      case 'prop': stage?.getNamedProp(sel.key);
      case 'extra': extrasProp(sel.key);
      default: null;
    }
  }

  /** What is under the mouse in the preview: overlay of the selected effect first, then characters, props. */
  function pvPick():Null<{kind:String, key:String}>
  {
    if (selFx != null && (selFx.type == 'text' || selFx.type == 'image' || selFx.type == 'jumpscare'))
    {
      var old = pvSel;
      pvSel = {kind: 'overlay', key: selFx.id};
      var r = pvSelRect();
      pvSel = old;
      var m = FlxG.mouse.getViewPosition(camUI);
      var hit = r != null && m.x >= r.x && m.x <= r.x + r.w && m.y >= r.y && m.y <= r.y + r.h;
      m.put();
      if (hit) return {kind: 'overlay', key: selFx.id};
    }
    var wp = FlxG.mouse.getWorldPosition(camWorld);
    var found:Null<{kind:String, key:String}> = null;
    for (k in ['bf', 'dad', 'gf'])
    {
      var c = chars.get(k);
      if (c != null && c.visible && c.alpha > 0.05 && c.overlapsPoint(wp, true, camWorld)) found = {kind: 'char', key: k};
    }
    if (found == null && extras != null)
      for (pr in extras.props)
        if (pr.s != null && pr.s.visible && pr.s.overlapsPoint(wp, true, camWorld)) found = {kind: 'extra', key: Std.string(pr.data.image)};
    if (found == null && stage != null)
    {
      // topmost named stage object under the mouse
      var best:Null<String> = null;
      for (name => s in @:privateAccess stage.namedProps)
        if (s != null && s.visible && s.alpha > 0.05 && s.overlapsPoint(wp, true, camWorld)) best = name;
      if (best != null) found = {kind: 'prop', key: best};
    }
    wp.put();
    return found;
  }

  static function targetFor(charKey:String):String
    return charKey == 'bf' ? 'player' : (charKey == 'dad' ? 'opponent' : 'girlfriend');

  /** Left-drag in the preview: select a character / stage object / the selected text or image and move it. */
  function previewMouse():Void
  {
    if (FlxG.mouse.justPressed && mouseInWorkspace() && !FlxG.keys.pressed.SPACE)
    {
      var hit = pvPick();
      pvSel = hit;
      if (hit != null)
      {
        var ox = 0.0, oy = 0.0;
        if (hit.kind == 'overlay')
        {
          ox = selFx.params.x ?? 640.0;
          oy = selFx.params.y ?? 360.0;
        }
        else
        {
          var s = pvSprite(hit);
          if (s != null)
          {
            ox = s.x;
            oy = s.y;
          }
        }
        var m = FlxG.mouse.getViewPosition(camUI);
        pvDrag = {mx: m.x, my: m.y, ox: ox, oy: oy, moved: false};
        m.put();
        trace('[GOLDEN EDITOR] Event System: preview selected ${hit.kind} "${hit.key}"');
        setStatus(switch (hit.kind)
        {
          case 'overlay': 'Drag to move the ${selFx.type} on screen';
          case 'char': 'Drag to move ${hit.key} (adds a Character Move at the playhead)';
          case 'prop': 'Drag to move the stage object "${hit.key}" (adds a Stage Object Move at the playhead)';
          default: 'Drag to move the extra prop "${hit.key}"';
        });
      }
    }
    if (pvDrag != null && pvSel != null && FlxG.mouse.pressed)
    {
      var m = FlxG.mouse.getViewPosition(camUI);
      var dxs = m.x - pvDrag.mx, dys = m.y - pvDrag.my;
      m.put();
      if (Math.abs(dxs) + Math.abs(dys) > 3) pvDrag.moved = true;
      if (pvDrag.moved)
      {
        if (pvSel.kind == 'overlay')
        {
          var z = camPreviewHUD.zoom;
          Reflect.setField(selFx.params, 'x', Math.round(pvDrag.ox + dxs / z));
          Reflect.setField(selFx.params, 'y', Math.round(pvDrag.oy + dys / z));
          runtime.reset();
          runtime.skipTo(playhead);
        }
        else
        {
          var s = pvSprite(pvSel);
          if (s != null) s.setPosition(pvDrag.ox + dxs / camWorld.zoom, pvDrag.oy + dys / camWorld.zoom);
        }
      }
    }
    if (pvDrag != null && FlxG.mouse.justReleased)
    {
      var d = pvDrag;
      pvDrag = null;
      if (d.moved && pvSel != null) finishPreviewMove(d);
    }
    // gold selection frame
    var r = pvSelRect();
    gizmo.visible = r != null;
    if (r != null)
    {
      var w = Std.int(Math.max(4, r.w)), h = Std.int(Math.max(4, r.h));
      if (gizmo.frameWidth != w + 4 || gizmo.frameHeight != h + 4)
      {
        gizmo.makeGraphic(w + 4, h + 4, 0, true);
        var gb = gizmo.pixels;
        var c = 0xFFF5C542;
        gb.fillRect(new Rectangle(0, 0, w + 4, 2), c);
        gb.fillRect(new Rectangle(0, h + 2, w + 4, 2), c);
        gb.fillRect(new Rectangle(0, 0, 2, h + 4), c);
        gb.fillRect(new Rectangle(w + 2, 0, 2, h + 4), c);
        for (pt in [[0, 0], [w - 4, 0], [0, h - 4], [w - 4, h - 4]])
          gb.fillRect(new Rectangle(pt[0], pt[1], 8, 8), c);
        gizmo.dirty = true;
      }
      gizmo.setPosition(r.x - 2, r.y - 2);
      // keep the frame inside the preview monitor
      gizmo.visible = r.x + r.w > pvX && r.x < pvX + pvW && r.y + r.h > pvY && r.y < pvY + pvH;
    }
  }

  /** A finished preview drag becomes real data: effect parameters, a move effect, or an extra prop position. */
  function finishPreviewMove(d:{mx:Float, my:Float, ox:Float, oy:Float, moved:Bool}):Void
  {
    switch (pvSel.kind)
    {
      case 'overlay':
        changed();
        inspectorDirty = true;
        trace('[GOLDEN EDITOR] Event System: ${selFx.type} moved to ${selFx.params.x}, ${selFx.params.y}');
      case 'char' | 'prop':
        var s = pvSprite(pvSel);
        if (s == null) return;
        var dx = Math.round(s.x - d.ox), dy = Math.round(s.y - d.oy);
        s.setPosition(d.ox, d.oy); // the effect moves it from now on
        var type = pvSel.kind == 'char' ? 'charMove' : 'propMove';
        var track = pvSel.kind == 'char' ? 'Character Movement' : 'Stage Objects';
        if (trackInfo(track).locked)
        {
          lockedMsg(track);
          return;
        }
        // reuse the selected move effect of the same thing, else add one at the playhead
        var f = selFx;
        var same = f != null && f.type == type && (type == 'charMove' ? f.params.target == targetFor(pvSel.key) : f.params.object == pvSel.key);
        if (!same)
        {
          f = FxModel.create(type, snapTime(playhead));
          f.duration = 500;
          if (type == 'charMove') Reflect.setField(f.params, 'target', targetFor(pvSel.key));
          else
            Reflect.setField(f.params, 'object', pvSel.key);
          fx.effects.push(f);
          FxModel.sortEffects(fx);
        }
        Reflect.setField(f.params, 'moveX', (same ? (f.params.moveX ?? 0.0) : 0.0) + dx);
        Reflect.setField(f.params, 'moveY', (same ? (f.params.moveY ?? 0.0) : 0.0) + dy);
        selFx = f;
        runtime.reset();
        runtime.skipTo(playhead);
        changed();
        inspectorDirty = tlDirty = true;
        trace('[GOLDEN EDITOR] Event System: ${pvSel.key} moved by $dx, $dy (${type} at ${Math.round(f.time)} ms)');
      case 'extra':
        var s = pvSprite(pvSel);
        if (s == null) return;
        var dx = s.x - d.ox, dy = s.y - d.oy;
        var pl:Array<Dynamic> = fx.props ?? [];
        for (pd in pl)
          if (pd.image == pvSel.key)
          {
            var key = pvSel.key;
            editExtras(() ->
            {
              pd.x = Math.round((pd.x ?? 0.0) + dx) + 0.0;
              pd.y = Math.round((pd.y ?? 0.0) + dy) + 0.0;
            });
            trace('[GOLDEN EDITOR] Event System: prop "$key" moved to ${pd.x}, ${pd.y}');
            break;
          }
    }
  }

  /** Clipboard for effect clips (Ctrl+C / Ctrl+V; pasted at the playhead, keeps its settings). */
  static var clipboard:Null<Fx> = null;

  function copySelection():Void
  {
    if (selFx == null)
    {
      notify('Select an effect on the timeline to copy it.');
      return;
    }
    clipboard = FxModel.clone(selFx);
    trace('[GOLDEN EDITOR] Event System: copied ${selFx.type}');
    notify('Copied ${FxModel.typeInfo(selFx.type)?.title ?? selFx.type} (Ctrl+V pastes at the playhead)');
  }

  function pasteAtPlayhead():Void
  {
    if (clipboard == null)
    {
      notify('Nothing copied yet (Ctrl+C copies the selected effect).');
      return;
    }
    if (trackInfo(clipboard.track).locked) return lockedMsg(clipboard.track);
    var c = FxModel.clone(clipboard);
    c.id = FxModel.newId();
    c.time = snapTime(playhead);
    fx.effects.push(c);
    FxModel.sortEffects(fx);
    selFx = c;
    selNotes = [];
    selEvent = null;
    changed();
    inspectorDirty = tlDirty = true;
    trace('[GOLDEN EDITOR] Event System: pasted ${c.type} at ${Math.round(c.time)} ms');
  }

  override function editorKeys():Void
  {
    var ctrl = FlxG.keys.pressed.CONTROL;
    if (FlxG.keys.justPressed.SPACE) togglePlay();
    if (ctrl && FlxG.keys.justPressed.D) duplicateSelection();
    if (ctrl && FlxG.keys.justPressed.C) copySelection();
    if (ctrl && FlxG.keys.justPressed.V) pasteAtPlayhead();
    if (FlxG.keys.justPressed.DELETE) deleteSelection();
    if (!ctrl && FlxG.keys.justPressed.LEFT) setPlayhead(playhead - stepMs());
    if (!ctrl && FlxG.keys.justPressed.RIGHT) setPlayhead(playhead + stepMs());
    if (FlxG.keys.justPressed.HOME) setPlayhead(0);
    if (!ctrl && FlxG.keys.justPressed.S) splitSelection();
    if (!ctrl && FlxG.keys.justPressed.F) fitPreview();
    if (selNotes.length > 0 && (FlxG.keys.justPressed.UP || FlxG.keys.justPressed.DOWN))
    {
      var dir = FlxG.keys.justPressed.UP ? -1 : 1;
      editNotes(() -> for (n in selNotes) n.d = (Std.int(n.d) - Std.int(n.d) % 4) + ((Std.int(n.d) % 4 + dir + 4) % 4));
    }
  }

  /** During playback only the playhead moves; the timeline redraws when it pages to the next screen. */
  function followPlayhead():Void
  {
    var px = msToX(playhead);
    if (px > FlxG.width - 40 || px < NAME_W)
    {
      scrollMs = Math.max(0, playhead - 1000);
      tlDirty = true;
    }
    placePlayhead();
    tlInfo.text = 'bar ${Math.floor(playhead / beatMs() / 4) + 1}  beat ${Math.floor(playhead / beatMs()) % 4 + 1}   ${Math.round(bpm)} BPM';
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;
    if (playButton != null && playButton.caption != (playing ? 'PAUSE' : 'PLAY')) playButton.setCaption(playing ? 'PAUSE' : 'PLAY');
    if (subState == null && armed)
    {
      timelineMouse();
      previewMouse();
    }
    if (playing && cutsceneMode)
    {
      playhead += elapsed * 1000;
      runtime.update(playhead, elapsed);
      followPlayhead();
      if (playhead >= songLength) playing = false;
    }
    else if (playing && music != null)
    {
      playhead = music.time;
      if (vocals != null && Math.abs(vocals.time - music.time) > 40) vocals.time = music.time; // keep the voices in sync
      runtime.update(playhead, elapsed);
      // characters: dance on beats, sing on notes (a quick in-editor bot)
      var beat = Math.floor(playhead / beatMs());
      if (beat != lastBeat)
      {
        lastBeat = beat;
        for (c in chars)
          if (!c.isSinging() || c.characterType == GF) c.dance();
        if (extras != null) extras.beat();
      }
      var ns = notes();
      while (nextNote < ns.length && ns[nextNote].t <= playhead)
      {
        var n = ns[nextNote++];
        var c = Std.int(n.d) < 4 ? chars.get('bf') : chars.get('dad');
        if (c != null) c.playSingAnimation(funkin.play.notes.NoteDirection.fromInt(Std.int(n.d) % 4), false);
        if (extras != null) extras.sing(Std.int(n.d) < 4, Std.int(n.d) % 4);
      }
      followPlayhead();
      if (playhead >= songLength) stopPlayback();
    }
    else if (runtime != null) runtime.update(playhead, elapsed);
    if (extras != null) extras.update(playhead);
    if (gameplay != null) gameplay.setTime(playhead);
    for (r in previewRuntimes)
    {
      var t = (previewClock.get(r) ?? 1.0) + elapsed * 1000;
      previewClock.set(r, t);
      r.update(t, elapsed);
    }
    if (inspectorDirty) rebuildInspector();
    if (tlDirty) redrawTimeline();
    var c = FxModel.conflicts(fx);
    if (c.length > 0 && statusMsg == '') setStatus('Warning: ' + c[0]);
  }

  override function destroy():Void
  {
    stopPlayback();
    for (r in previewRuntimes)
      r.reset();
    releaseStage();
    super.destroy();
  }
}

/** Captures the native event an effect would send (for "Convert to chart event"). */
class CaptureHost implements FxHost
{
  var inner:FxHost;

  public var kind:Null<String> = null;
  public var value:Dynamic = null;

  public function new(inner:FxHost)
    this.inner = inner;

  public function gameCam():FlxCamera
    return null;

  public function hudCam():FlxCamera
    return null;

  public function topCam():FlxCamera
    return null;

  public function addBehindCharacters(s:FlxSprite):Void {}

  public function addSprite(s:FlxBasic):Void {}

  public function removeSprite(s:FlxBasic):Void {}

  public function character(target:String):Null<FlxSprite>
    return null;

  public function prop(name:String):Null<FlxSprite>
    return null;

  public function playerStrums():Null<FlxSpriteGroup>
    return null;

  public function opponentStrums():Null<FlxSpriteGroup>
    return null;

  public function runNative(kind:String, value:Dynamic, time:Float):Void
  {
    this.kind = kind;
    this.value = value;
  }

  public function stepMs():Float
    return inner.stepMs();
}

/** Browser category tile (icon + short name), gold when selected. Logged as `button:<category>`. */
class CategoryChip extends FlxSpriteGroup
{
  public var selectedChip(default, set):Bool = false;

  var bg:FlxSprite;
  var icon:FlxSprite;
  var label:FlxText;
  var tint:Int;
  var cw:Int;
  var ch:Int;
  var onClick:Void->Void;
  var hovered:Bool = false;
  var tip:String;

  public function new(x:Float, y:Float, w:Int, h:Int, name:String, short:String, glyph:String, color:Int, onClick:Void->Void)
  {
    super(x, y);
    this.tint = color;
    this.onClick = onClick;
    cw = w;
    ch = h;
    tip = 'Show ' + (name == 'All' ? 'everything' : name);
    bg = EditorUI.roundRect(0, 0, w, h, 8, 0xFF1E1E1E);
    add(bg);
    icon = new FlxSprite(Std.int((w - 16) / 2), 3).loadGraphic(FxIcons.glyph(glyph, 16));
    icon.color = color;
    add(icon);
    label = EditorUI.text(0, 21, w, short, 9, 0xFFD0D0D0);
    label.alignment = CENTER;
    add(label);
    scrollFactor.set();
    EditorUI.mapLog('button:$name', x, y, w, h);
  }

  function set_selectedChip(v:Bool):Bool
  {
    selectedChip = v;
    refresh();
    return v;
  }

  function refresh():Void
  {
    if (bg == null) return;
    bg.color = selectedChip ? 0xFF4B3A12 : (hovered ? 0xFF2C2C2C : 0xFF1E1E1E);
    label.color = selectedChip ? 0xFFF5C542 : 0xFFD0D0D0;
    icon.color = selectedChip ? 0xFFF5C542 : tint;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    var over = EditorUI.mouseOver(camera, x, y, cw, ch);
    if (over != hovered)
    {
      hovered = over;
      refresh();
      if (over) EditorTooltip.show(tip);
      else
        EditorTooltip.hide(tip);
    }
    if (over && FlxG.mouse.justReleased)
    {
      UISound.play(Click);
      onClick();
    }
  }
}
