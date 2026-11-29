package funkin.ui.debug.charting.handlers;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.dialogs.GoldenMidiImportDialog;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import funkin.util.FileUtil;
import golden.charting.MidiFile;
import haxe.ui.containers.menus.MenuItem;
import openfl.net.FileFilter;

/**
 * Golden Engine (new file): additions to the upstream Chart Editor, kept in one place so the upstream
 * ChartEditorState only needs a single call (in setupUIListeners).
 *
 * - File > Import MIDI... (Ctrl+Shift+M)
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
class GoldenChartEditorHandler
{
  public static final FILE_FILTER_MIDI:FileFilter = new FileFilter('MIDI File (.mid, .midi)', '*.mid;*.midi');

  // ---- Golden Engine Chart Editor layout (FNF editor identity: black / charcoal / grey, gold accents) ----
  // Left: song, difficulty, sections, tools, events, note types, windows. Right: the selected notes'
  // properties and the playback position. Both are Golden editor-kit panels on the chart editor's UI camera;
  // the chart grid in the middle and FNF's menubar / playbar / toolboxes are unchanged in function.

  static inline var PANEL_TOP:Int = 58;
  static inline var LEFT_W:Int = 286;
  static inline var RIGHT_W:Int = 360;

  static var sidebar:Null<golden.editor.EditorUI.Inspector> = null;
  static var noteInspector:Null<golden.editor.EditorUI.Inspector> = null;
  static var posText:Null<flixel.text.FlxText> = null;
  static var sectionText:Null<flixel.text.FlxText> = null;
  static var lastSelKey:String = '';
  static var refreshClock:Float = 0;
  static var chartState:Null<ChartEditorState> = null;

  /** Is the mouse over the Golden sidebar or inspector? (so the chart grid ignores those clicks) */
  public static function cursorOverPanels():Bool
  {
    var st = chartState;
    if (st == null || sidebar == null || !sidebar.exists) return false;
    var mx = FlxG.mouse.viewX, my = FlxG.mouse.viewY;
    return my >= PANEL_TOP && my < FlxG.height - 62 && (mx < LEFT_W + 4 || mx >= FlxG.width - RIGHT_W - 4);
  }

  static function setupLayout(state:ChartEditorState):Void
  {
    chartState = state;
    // FNF charcoal menubar with a gold edge
    if (state.menubar != null) state.menubar.styleString = 'background-color: #141414; border-bottom: 2px solid #F5C542; color: #F2F2F2;';
    golden.editor.EditorUI.useTheme('studio');
    sidebar = new golden.editor.EditorUI.Inspector(4, PANEL_TOP, LEFT_W - 4, FlxG.height - PANEL_TOP - 66);
    noteInspector = new golden.editor.EditorUI.Inspector(FlxG.width - RIGHT_W, PANEL_TOP, RIGHT_W - 4, FlxG.height - PANEL_TOP - 66);
    for (p in [sidebar, noteInspector])
    {
      p.cameras = [state.uiCamera];
      p.zIndex = 9000;
      state.add(p);
    }
    buildSidebar(state);
    buildNoteInspector(state);
    golden.editor.EditorUI.useTheme('psych');
    trace('[GOLDEN] Chart Editor: Golden layout (song / sections / tools sidebar, note inspector)');
  }

  static function snapLabel(i:Int):String
    return '1/${ChartEditorState.SNAP_QUANTS[i]}';

  static function buildSidebar(state:ChartEditorState):Void
  {
    var sb = sidebar;
    golden.editor.EditorUI.useTheme('studio');
    sb.clearRows();
    sb.addHeader('Song');
    sb.addText('Name', () -> state.currentSongName, v ->
    {
      state.currentSongName = v;
      state.saveDataDirty = true;
    });
    sb.addText('Artist', () -> state.currentSongArtist, v ->
    {
      state.currentSongArtist = v;
      state.saveDataDirty = true;
    });
    sb.addNumber('Scroll speed', () -> state.currentSongChartScrollSpeed, v ->
    {
      state.currentSongChartScrollSpeed = v;
      state.saveDataDirty = true;
    }, 0.1, 0.1, 10);
    sb.addNote('BPM ${Math.round(Conductor.instance.bpm * 100) / 100}  (time changes: Song > Metadata)');
    sb.addChoice('Difficulty', () -> state.availableDifficulties, () -> state.selectedDifficulty, v ->
    {
      if (v == state.selectedDifficulty) return;
      state.performCommand(new funkin.ui.debug.charting.commands.SwitchDifficultyCommand(state.selectedDifficulty, v, state.selectedVariation, state.selectedVariation));
      trace('[GOLDEN] Chart Editor: difficulty -> $v');
    });
    sb.addHeader('Sections');
    sectionText = sb.addNote('');
    sb.addButtons([
      {caption: '|< Start', fn: () -> state.playbarButtonPressed = 'playbarStart', tooltip: 'Go to the start'},
      {caption: 'End >|', fn: () -> state.playbarButtonPressed = 'playbarEnd', tooltip: 'Go to the end'}
    ]);
    sb.addButtons([
      {caption: '< Section', fn: () -> state.playbarButtonPressed = 'playbarBack', tooltip: 'Previous section (measure)'},
      {caption: 'Section >', fn: () -> state.playbarButtonPressed = 'playbarForward', tooltip: 'Next section (measure)'}
    ]);
    sb.addHeader('Tools');
    sb.addChoice('Snap', () -> [for (i in 0...ChartEditorState.SNAP_QUANTS.length) snapLabel(i)], () -> snapLabel(state.noteSnapQuantIndex), v ->
    {
      for (i in 0...ChartEditorState.SNAP_QUANTS.length)
        if (snapLabel(i) == v) state.noteSnapQuantIndex = i;
    });
    sb.addButtons([
      {caption: 'Select all', fn: () -> state.performCommand(new funkin.ui.debug.charting.commands.SelectAllItemsCommand(true, false)), tooltip: 'Select every note (Ctrl+A)'},
      {caption: 'Play (Space)', fn: () -> state.toggleAudioPlayback(), tooltip: 'Play / pause the song'}
    ]);
    sb.addButtons([
      {caption: 'Import MIDI...', fn: () -> browseMidi(state), tooltip: 'Make a chart from a MIDI file (Ctrl+Shift+M)'},
      {caption: 'Playtest', fn: () -> state.testSongInPlayState(), tooltip: 'Play the chart in the game (Enter)'}
    ]);
    sb.addHeader('Events');
    sb.addNote('${state.currentSongChartEventData.length} chart events. Click the event column (right of the grid) to place one.');
    sb.addButtons([
      {caption: 'Event properties', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_EVENT_DATA_LAYOUT, true), tooltip: 'Kind and values of new / selected events'}
    ]);
    sb.addHeader('Note types');
    sb.addChoice('Place as', () -> [''].concat(funkin.play.notes.notekind.NoteKindManager.listNoteKinds()), () -> state.noteKindToPlace ?? '', v ->
    {
      state.noteKindToPlace = v == '' ? null : v;
      trace('[GOLDEN] Chart Editor: new notes are "${v == '' ? 'normal' : v}"');
    });
    sb.addHeader('Windows', true);
    sb.addButtons([
      {caption: 'Metadata', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT, true)},
      {caption: 'Difficulties', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_DIFFICULTY_LAYOUT, true)}
    ]);
    sb.addButtons([
      {caption: 'Note data', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_NOTE_DATA_LAYOUT, true)},
      {caption: 'Freeplay', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_FREEPLAY_LAYOUT, true)}
    ]);
    sb.addButtons([
      {caption: 'Player preview', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_PLAYER_PREVIEW_LAYOUT, true)},
      {caption: 'Opponent preview', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_OPPONENT_PREVIEW_LAYOUT, true)}
    ]);
    golden.editor.EditorUI.useTheme('psych');
  }

  static final LANES:Array<String> = ['Left', 'Down', 'Up', 'Right'];

  /** Right panel: what is selected (notes: time, lane, side, type, sustain) and where the playhead is. */
  static function buildNoteInspector(state:ChartEditorState):Void
  {
    var ni = noteInspector;
    golden.editor.EditorUI.useTheme('studio');
    ni.clearRows();
    var sel = state.currentNoteSelection;
    if (sel.length == 0)
    {
      ni.addBanner('No note selected', 'Click a note in the grid (Shift = several)', golden.editor.FxIcons.glyph('notes', 20), 0xFF5A5A5A);
      ni.addNote('Click an empty square to place a note; drag a note to move it; drag its end (or E / Q) for a sustain.\nRight-click: note menu. Delete removes the selection.');
    }
    else
    {
      var n = sel[0];
      var player = n.getMustHitNote();
      var col = player ? 0xFF31C8FF : 0xFFFF5C8A;
      ni.addBanner(sel.length > 1 ? '${sel.length} notes' : '${LANES[n.getDirection()]} note', (player ? 'Player' : 'Opponent') + '  ·  ' + fmtMs(n.time),
        golden.editor.FxIcons.glyph('notes', 20), col);
      ni.addHeader('Note');
      ni.addNumber('Time (ms)', () -> n.time, v ->
      {
        var d = v - n.time;
        if (d != 0) state.performCommand(new funkin.ui.debug.charting.commands.MoveNotesCommand(state.currentNoteSelection.copy(), d, 0));
      }, 10);
      ni.addChoice('Lane', () -> LANES.copy(), () -> LANES[n.getDirection()], v ->
      {
        var d = LANES.indexOf(v) - n.getDirection();
        if (d != 0) state.performCommand(new funkin.ui.debug.charting.commands.MoveNotesCommand(state.currentNoteSelection.copy(), 0, d));
      });
      ni.addChoice('Side', () -> ['Player', 'Opponent'], () -> n.getMustHitNote() ? 'Player' : 'Opponent', v ->
      {
        if ((v == 'Player') != n.getMustHitNote()) state.performCommand(new funkin.ui.debug.charting.commands.FlipNotesCommand(state.currentNoteSelection.copy()));
      });
      ni.addChoice('Note type', () -> [''].concat(funkin.play.notes.notekind.NoteKindManager.listNoteKinds()), () -> n.kind ?? '', v ->
      {
        for (x in state.currentNoteSelection)
          x.kind = v == '' ? null : v;
        state.saveDataDirty = true;
        state.noteDisplayDirty = true;
        trace('[GOLDEN] Chart Editor: note type -> "$v"');
      });
      ni.addNumber('Sustain (ms)', () -> n.length, v ->
      {
        var d = Math.max(0, v) - n.length;
        if (d != 0) state.performCommand(new funkin.ui.debug.charting.commands.GoldenSustainCommand(state.currentNoteSelection.copy(), d));
      }, Conductor.instance.stepLengthMs);
      ni.addButtons([
        {caption: 'Flip side', fn: () -> state.performCommand(new funkin.ui.debug.charting.commands.FlipNotesCommand(state.currentNoteSelection.copy()))},
        {caption: 'Delete', fn: () -> state.performCommand(new funkin.ui.debug.charting.commands.RemoveNotesCommand(state.currentNoteSelection.copy()))}
      ]);
    }
    ni.addHeader('Playback');
    posText = ni.addNote('', 0xFFF2F2F2);
    golden.editor.EditorUI.useTheme('psych');
  }

  static function fmtMs(ms:Float):String
  {
    var s = Math.floor(ms / 1000);
    return '${Std.int(s / 60)}:${StringTools.lpad(Std.string(s % 60), '0', 2)}.${StringTools.lpad(Std.string(Std.int(ms % 1000)), '0', 3)}';
  }

  /** Called every frame from handleKeybinds. */
  static function updateInfo(state:ChartEditorState):Void
  {
    if (sidebar == null || !sidebar.exists) return;
    // rebuild the note inspector when the selection changes
    var sel = state.currentNoteSelection;
    var key = sel.length == 0 ? '' : '${sel.length}:${sel[0].time}:${sel[0].data}:${sel[0].length}:${sel[0].kind}';
    if (key != lastSelKey)
    {
      lastSelKey = key;
      buildNoteInspector(state);
    }
    var c = Conductor.instance;
    var ms = state.scrollPositionInMs + state.playheadPositionInMs;
    var steps = ms / c.stepLengthMs;
    var beats = steps / 4;
    var measure = Math.floor(beats / c.timeSignatureNumerator) + 1;
    var total = Math.max(1, Math.ceil(state.songLengthInMs / c.measureLengthMs));
    if (posText != null) posText.text = 'Time     ${fmtMs(ms)} / ${fmtMs(state.songLengthInMs)}\nMeasure  $measure / $total   Beat ${Math.floor(beats) % c.timeSignatureNumerator + 1}\n'
      + 'Step     ${Math.floor(steps)}\nBPM      ${Math.round(c.bpm * 100) / 100}   ${c.timeSignatureNumerator}/${c.timeSignatureDenominator}\nSnap     1/${state.noteSnapQuant}   E/Q sustain';
    if (sectionText != null) sectionText.text = 'Section (measure) $measure of $total';
    if ((refreshClock += FlxG.elapsed) > 0.3)
    {
      refreshClock = 0;
      sidebar.refresh();
    }
  }

  public static function setup(state:ChartEditorState):Void
  {
    setupLayout(state);
    var fileMenu = state.menubarItemNewChart?.parentComponent;
    if (fileMenu == null)
    {
      trace('[GOLDEN] Chart Editor: File menu not found; MIDI import menu entry not added (Ctrl+Shift+M still works).');
      return;
    }
    var item = new MenuItem();
    item.id = 'menubarItemGoldenImportMidi';
    item.text = 'Import MIDI...';
    item.shortcutText = 'Ctrl+Shift+M';
    item.onClick = _ -> browseMidi(state);
    // After "Open Recent" (or after "Open Chart..." if that is not found); never above "New Chart".
    var index = -1;
    for (anchor in [state.menubarOpenRecent, state.menubarItemOpenChart])
      if (index < 0 && anchor != null && fileMenu.getComponentIndex(anchor) >= 0) index = fileMenu.getComponentIndex(anchor) + 1;
    if (index < 0) index = fileMenu.numComponents;
    fileMenu.addComponentAt(item, index);
    setupThemeMenu(state);
  }

  /** View > Theme > Golden (the Golden Engine default theme). */
  public static function setupThemeMenu(state:ChartEditorState):Void
  {
    var themeMenu = state.menuBarItemThemeDark?.parentComponent;
    if (themeMenu == null) return;
    var golden = new haxe.ui.containers.menus.MenuOptionBox();
    golden.id = 'menuBarItemThemeGolden';
    golden.text = 'Golden';
    golden.componentGroup = 'menubarItemThemeGroup';
    golden.onChange = function(event)
    {
      if (event.target.value) state.currentTheme = ChartEditorTheme.Golden;
    };
    themeMenu.addComponent(golden);
    golden.selected = state.currentTheme == ChartEditorTheme.Golden;
  }

  /** Per-frame shortcut handling (called from ChartEditorState.handleFileKeybinds). */
  static var sustainRepeat:Float = 0;

  /**
   * Sustain keys (Golden Engine): E = extend the selected notes' sustain by one snap step (hold E to keep
   * extending), Shift+E = extend by one beat, Q = shorten by one snap step (hold to repeat; never below
   * zero). Ignored while typing, in dialogs and with Ctrl (Ctrl+Q stays "quit").
   */
  static function handleSustainKeys(state:ChartEditorState):Void
  {
    var e = FlxG.keys.pressed.E, q = FlxG.keys.pressed.Q;
    if (!e && !q)
    {
      sustainRepeat = 0;
      return;
    }
    if (FlxG.keys.pressed.CONTROL || state.isHaxeUIDialogOpen || golden.input.GoldenInput.isTyping()) return;
    var first = FlxG.keys.justPressed.E || FlxG.keys.justPressed.Q;
    if (!first)
    {
      sustainRepeat += FlxG.elapsed;
      if (sustainRepeat < 0.32) return; // initial hold delay, then repeat every 80 ms
      sustainRepeat -= 0.08;
    }
    var sel = state.currentNoteSelection;
    if (sel.length == 0)
    {
      if (first) trace('[GOLDEN] Chart Editor: select notes first (E/Q change the sustain of selected notes)');
      return;
    }
    @:privateAccess var snapMs:Float = Conductor.instance.stepLengthMs * state.noteSnapRatio;
    var delta = e ? (FlxG.keys.pressed.SHIFT ? Conductor.instance.beatLengthMs : snapMs) : -snapMs;
    var cmd = new funkin.ui.debug.charting.commands.GoldenSustainCommand(sel, delta);
    if (!cmd.shouldAddToHistory(state)) return;
    state.performCommand(cmd);
    trace('[GOLDEN] Chart Editor: sustain ${delta > 0 ? "+" : ""}${Math.round(delta)} ms on ${sel.length} note(s) -> ${Math.round(sel[0].length)} ms');
  }

  public static function handleKeybinds(state:ChartEditorState):Void
  {
    updateInfo(state);
    handleSustainKeys(state);
    if (!(FlxG.keys.pressed.CONTROL && FlxG.keys.pressed.SHIFT && FlxG.keys.justPressed.M)) return;
    if (state.isHaxeUIDialogOpen || golden.input.GoldenInput.isTyping())
    {
      trace('[GOLDEN] Chart Editor: Ctrl+Shift+M ignored (dialog open: ${state.isHaxeUIDialogOpen}, focus: ${golden.input.GoldenInput.typingReason()})');
      return;
    }
    browseMidi(state);
  }

  public static function browseMidi(state:ChartEditorState):Void
  {
    trace('[GOLDEN] Chart Editor: opening MIDI file dialog');
    FileUtil.browseForFile('Import MIDI file', [FILE_FILTER_MIDI], function(file)
    {
      importMidiBytes(state, file.bytes, file.name);
    }, function() trace('[GOLDEN] MIDI import cancelled'));
  }

  public static function importMidiBytes(state:ChartEditorState, bytes:haxe.io.Bytes, name:String):Void
  {
    var midi:MidiFile;
    try
    {
      midi = MidiFile.parse(bytes);
    }
    catch (e:Dynamic)
    {
      trace('[GOLDEN] MIDI import failed for $name: $e');
      state.error('MIDI Import Failed', Std.string(e));
      return;
    }
    var noteCount = 0;
    for (t in midi.tracks)
      noteCount += t.notes.length;
    if (noteCount == 0)
    {
      state.warning('MIDI Import', '$name contains no notes.');
      return;
    }
    trace('[GOLDEN] MIDI parsed: $name, ${midi.tracks.length} tracks, $noteCount notes');
    GoldenMidiImportDialog.open(state, midi, name);
  }
}
#end
