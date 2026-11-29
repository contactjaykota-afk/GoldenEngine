package funkin.ui.debug.charting.handlers;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.dialogs.GoldenChartGenerateDialog;
import funkin.ui.debug.charting.dialogs.GoldenMidiImportDialog;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import flixel.FlxSprite;
import funkin.util.FileUtil;
import golden.charting.MidiFile;
import golden.editor.EditorUI;
import golden.editor.EditorUI.EButton;
import golden.editor.EditorUI.Inspector;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.containers.menus.MenuSeparator;
import openfl.net.FileFilter;

/**
 * Golden Engine (new file): additions to the upstream Chart Editor, kept in one place so the upstream
 * ChartEditorState only needs a single call (in setupUIListeners).
 *
 * Layout (Codename Engine-style, grid first):
 * - Top: FNF's menubar in purple (GoldenHaxeUITheme) with File, Edit, Chart, View, Song, Note, Audio, Test, Window,
 *   Help, and Snap / Playback controls on the right. Under it a purple band: song name and difficulty (left), the
 *   character icons above their lane groups, and time / step / beat / measure / BPM / time signature (right).
 * - Middle: the chart grid (bigger squares), checkerboard over dark FNF artwork.
 * - Left: a compact translucent drawer with tabs (Song / Chart / Events) that collapses to a thin tab.
 * - Right: a note card that only appears while notes are selected.
 * - Chart > Generate from MIDI (the Golden Charter), Regenerate, raw MIDI import; sustain keys E / Q.
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
class GoldenChartEditorHandler
{
  public static final FILE_FILTER_MIDI:FileFilter = new FileFilter('MIDI File (.mid, .midi)', '*.mid;*.midi');

  static final PANEL_TOP:Int = ChartEditorState.MENU_BAR_HEIGHT + ChartEditorState.GOLDEN_ICON_BAND + 4;
  static inline var PANEL_BOTTOM_GAP:Int = 62; // above the playbar
  static inline var DRAWER_W:Int = 236;
  static inline var CARD_W:Int = 248;
  static inline var TAB_H:Int = 22;

  static var drawer:Null<Inspector> = null;
  static var noteCard:Null<Inspector> = null;
  static var tabButtons:Array<EButton> = [];
  static var collapseButton:Null<EButton> = null;
  static var expandButton:Null<EButton> = null;
  static var drawerOpen:Bool = true;
  static var currentTab:String = 'Song';

  static var posText:Null<flixel.text.FlxText> = null;
  static var sectionText:Null<flixel.text.FlxText> = null;
  static var eventsText:Null<flixel.text.FlxText> = null;
  static var bpmText:Null<flixel.text.FlxText> = null;
  static var songTitleText:Null<flixel.text.FlxText> = null;
  static var songSubText:Null<flixel.text.FlxText> = null;
  static var snapLabelUI:Null<haxe.ui.components.Label> = null;
  static var speedSlider:Null<haxe.ui.components.HorizontalSlider> = null;
  static var speedLabelUI:Null<haxe.ui.components.Label> = null;

  static var lastSelKey:String = '-';
  static var refreshClock:Float = 0;
  static var chartState:Null<ChartEditorState> = null;

  static function bpmLabel():String
    return 'BPM ${Math.round(Conductor.instance.bpm * 100) / 100}   (changes: Song > Metadata)';

  static function eventsLabel(state:ChartEditorState):String
    return '${state.currentSongChartEventData.length} chart events. Click the event column (right of the grid) to place one; '
      + 'right-click an event for its menu.';

  static function panelHeight():Int
    return FlxG.height - PANEL_TOP - PANEL_BOTTOM_GAP;

  /** Is the mouse over the drawer / note card? (so the chart grid ignores those clicks) */
  public static function cursorOverPanels():Bool
  {
    var st = chartState;
    if (st == null) return false;
    var mx = FlxG.mouse.viewX, my = FlxG.mouse.viewY;
    if (my < PANEL_TOP || my >= PANEL_TOP + panelHeight()) return false;
    if (drawerOpen && drawer != null && drawer.exists && mx < DRAWER_W + 4) return true;
    if (!drawerOpen && mx < 26 && my < PANEL_TOP + 90) return true;
    if (noteCard != null && noteCard.exists && mx >= FlxG.width - CARD_W - 4 && my < PANEL_TOP + noteCard.ph + 4) return true;
    return false;
  }

  // ---------------------------------------------------------------- layout

  static function setupLayout(state:ChartEditorState):Void
  {
    chartState = state;
    lastSelKey = '-';
    // (the menubar is purple through GoldenHaxeUITheme's #menubar rule; no inline style)
    buildHeaderBand(state);
    EditorUI.useTheme('codename');
    tabButtons = [];
    var tabs = ['Song', 'Chart', 'Events'];
    var tw = Std.int((DRAWER_W - 4 - 26) / tabs.length);
    for (i in 0...tabs.length)
    {
      var name = tabs[i];
      var b = new EButton(4 + i * tw, PANEL_TOP, tw - 2, TAB_H, name, () -> showTab(state, name), '$name panel');
      tabButtons.push(b);
      addUI(state, b);
    }
    collapseButton = new EButton(4 + tabs.length * tw, PANEL_TOP, 24, TAB_H, '<', () -> setDrawer(state, false), 'Hide the panel (more room for the grid)');
    addUI(state, collapseButton);
    expandButton = new EButton(0, PANEL_TOP, 22, 86, '>', () -> setDrawer(state, true), 'Show the Song / Chart / Events panel');
    addUI(state, expandButton);
    drawer = new Inspector(4, PANEL_TOP + TAB_H + 2, DRAWER_W - 4, panelHeight() - TAB_H - 2);
    addUI(state, drawer);
    noteCard = new Inspector(FlxG.width - CARD_W, PANEL_TOP, CARD_W - 4, 230);
    addUI(state, noteCard);
    EditorUI.useTheme('psych');
    showTab(state, currentTab);
    setDrawer(state, drawerOpen);
    buildNoteCard(state);
    trace('[GOLDEN] Chart Editor: Golden layout (purple toolbar + icon band, grid ${ChartEditorState.GRID_SIZE} px, tabbed drawer, note card)');
  }

  static function addUI(state:ChartEditorState, s:flixel.FlxBasic):Void
  {
    s.cameras = [state.uiCamera];
    s.zIndex = 9000;
    state.add(s);
  }

  static function setDrawer(state:ChartEditorState, open:Bool):Void
  {
    drawerOpen = open;
    if (drawer != null) drawer.exists = open;
    for (b in tabButtons)
      b.exists = open;
    if (collapseButton != null) collapseButton.exists = open;
    if (expandButton != null) expandButton.exists = !open;
    trace('[GOLDEN] Chart Editor: panel ${open ? "shown (" + currentTab + ")" : "hidden"}');
  }

  static function showTab(state:ChartEditorState, name:String):Void
  {
    currentTab = name;
    for (b in tabButtons)
      b.toggled = b.caption == name;
    if (!drawerOpen) setDrawer(state, true);
    switch (name)
    {
      case 'Chart':
        buildChartTab(state);
      case 'Events':
        buildEventsTab(state);
      default:
        buildSongTab(state);
    }
  }

  /**
   * Purple band under the menubar: song name / difficulty (left), playback position (right). The character
   * icons (ChartEditorState.handleHealthIcons) sit in it above their lane groups.
   */
  static function buildHeaderBand(state:ChartEditorState):Void
  {
    var top = ChartEditorState.MENU_BAR_HEIGHT;
    var h = ChartEditorState.GOLDEN_ICON_BAND;
    var band = new FlxSprite(0, top);
    band.pixels = flixel.util.FlxGradient.createGradientBitmapData(FlxG.width, h, [0xFF3B2163, 0xFF1E1430], 1, 90);
    band.scrollFactor.set();
    band.zIndex = 28; // over the grid / notes scrolling up, under the icons (30) and the playhead
    state.add(band);
    var edge = new FlxSprite(0, top + h - 1).makeGraphic(FlxG.width, 1, 0x80F5C542);
    edge.scrollFactor.set();
    edge.zIndex = 28;
    state.add(edge);

    songTitleText = EditorUI.text(12, top + 6, 400, '', 20, 0xFFFFFFFF);
    songSubText = EditorUI.text(12, top + 31, 400, '', 14, 0xFFF5C542);
    posText = EditorUI.text(FlxG.width - 432, top + 8, 420, '', 14, 0xFFF4F0FA);
    posText.alignment = RIGHT;
    for (t in [songTitleText, songSubText, posText])
    {
      t.setBorderStyle(OUTLINE, 0xFF120A1C, 1);
      t.scrollFactor.set();
      t.zIndex = 31;
      state.add(t);
    }
  }

  static function quantStep(state:ChartEditorState, d:Int):Void
  {
    var n = ChartEditorState.SNAP_QUANTS.length;
    state.noteSnapQuantIndex = (state.noteSnapQuantIndex + d + n) % n;
    trace('[GOLDEN] Chart Editor: snap -> 1/${state.noteSnapQuant}');
  }

  static function toolbarLabel(text:String):haxe.ui.components.Label
  {
    var l = new haxe.ui.components.Label();
    l.text = text;
    l.verticalAlign = 'center';
    return l;
  }

  static function toolbarButton(text:String, tip:String, fn:Void->Void):haxe.ui.components.Button
  {
    var b = new haxe.ui.components.Button();
    b.text = text;
    b.tooltip = tip;
    b.height = 22;
    b.verticalAlign = 'center';
    b.allowFocus = false; // keep Space / shortcuts working after a click (the editor ignores keys while HaxeUI has focus)
    b.onClick = _ -> fn();
    return b;
  }

  /** Snap and Playback controls on the right of the menubar (in place of upstream's "PROTOTYPE" note). */
  static function buildToolbarControls(state:ChartEditorState):Void
  {
    var bar = state.menubar;
    if (bar == null) return;
    bar.paddingLeft = 6; // upstream leaves 256 px empty on the left; the menus need the room now
    for (c in bar.childComponents.copy())
      if (Std.isOfType(c, haxe.ui.components.Label) && StringTools.startsWith(c.text ?? '', 'PROTOTYPE')) c.hidden = true;

    var box = new haxe.ui.containers.HBox();
    box.id = 'goldenToolbarControls';
    box.verticalAlign = 'center';
    box.paddingLeft = 16;

    box.addComponent(toolbarLabel('Snap'));
    box.addComponent(toolbarButton('<', 'Coarser snap', () -> quantStep(state, -1)));
    snapLabelUI = toolbarLabel('1/16');
    snapLabelUI.styleNames = 'goldenSnapCurrent';
    snapLabelUI.width = 46;
    snapLabelUI.textAlign = 'center';
    box.addComponent(snapLabelUI);
    box.addComponent(toolbarButton('>', 'Finer snap', () -> quantStep(state, 1)));

    var gap = toolbarLabel('');
    gap.width = 12;
    box.addComponent(gap);
    box.addComponent(toolbarLabel('Speed'));
    var slider = new haxe.ui.components.HorizontalSlider();
    slider.id = 'goldenPlaybackSpeed';
    slider.min = 0;
    slider.max = 100;
    slider.width = 96;
    slider.verticalAlign = 'center';
    slider.allowFocus = false;
    slider.tooltip = 'Playback speed (same as Audio > Playback Speed)';
    slider.pos = state.menubarItemPlaybackSpeed?.pos ?? 50;
    slider.onChange = _ ->
    {
      var spd = state.menubarItemPlaybackSpeed;
      if (spd != null && spd.pos != slider.pos) spd.pos = slider.pos;
    };
    speedSlider = slider;
    box.addComponent(slider);
    speedLabelUI = toolbarLabel('1x');
    speedLabelUI.width = 40;
    box.addComponent(speedLabelUI);
    bar.addComponent(box);
  }

  // ---------------------------------------------------------------- menus (Chart / Song / Note)

  static function item(menu:Menu, text:String, ?shortcut:String, fn:Void->Void, ?id:String):MenuItem
  {
    var it = new MenuItem();
    it.text = text;
    if (shortcut != null) it.shortcutText = shortcut;
    if (id != null) it.id = id;
    it.onClick = _ -> fn();
    menu.addComponent(it);
    return it;
  }

  /** Add a top-level menu and move its menubar button to sit before `beforeText` (e.g. "View"). */
  static function addMenu(state:ChartEditorState, text:String, beforeText:String, fill:Menu->Void):Void
  {
    var bar = state.menubar;
    var menu = new Menu();
    menu.text = text;
    menu.id = 'goldenMenu$text';
    menu.width = 270; // upstream menus are 160 px; these items are longer
    fill(menu);
    bar.addComponent(menu);
    var kids = bar.childComponents;
    var button:Null<haxe.ui.core.Component> = null, target = -1;
    for (i in 0...kids.length)
    {
      var c = kids[i];
      if (!Std.isOfType(c, haxe.ui.components.Button)) continue;
      if (c.text == beforeText && target < 0) target = i;
      if (c.text == text) button = c;
    }
    if (button != null && target >= 0) bar.setComponentIndex(button, target);
  }

  static function setupMenus(state:ChartEditorState):Void
  {
    if (state.menubar == null) return;
    addMenu(state, 'Chart', 'View', m ->
    {
      item(m, 'Generate from MIDI...', 'Ctrl+Shift+M', () -> browseMidi(state, false), 'menubarItemGoldenGenerateMidi');
      item(m, 'Regenerate (new patterns)', 'Ctrl+Shift+R', () -> GoldenCharterHandler.regenerate(state), 'menubarItemGoldenRegenerate');
      item(m, 'Generator settings...', null, () -> reopenGenerator(state));
      m.addComponent(new MenuSeparator());
      item(m, 'Finer snap', null, () -> quantStep(state, 1));
      item(m, 'Coarser snap', null, () -> quantStep(state, -1));
      item(m, 'Select all notes', 'Ctrl+A', () -> state.performCommand(new funkin.ui.debug.charting.commands.SelectAllItemsCommand(true, false)));
      item(m, 'Previous section', null, () -> state.playbarButtonPressed = 'playbarBack');
      item(m, 'Next section', null, () -> state.playbarButtonPressed = 'playbarForward');
      m.addComponent(new MenuSeparator());
      item(m, 'Chart panel', null, () -> showTab(state, 'Chart'));
      item(m, 'Events panel', null, () -> showTab(state, 'Events'));
      item(m, 'Event properties...', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_EVENT_DATA_LAYOUT, true));
      item(m, 'Playtest', 'Enter', () -> state.testSongInPlayState());
    });
    addMenu(state, 'Song', 'Audio', m ->
    {
      item(m, 'Song panel', null, () -> showTab(state, 'Song'));
      item(m, 'Metadata (BPM, characters, stage)...', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT, true));
      item(m, 'Difficulties...', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_DIFFICULTY_LAYOUT, true));
      item(m, 'Freeplay...', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_FREEPLAY_LAYOUT, true));
      m.addComponent(new MenuSeparator());
      item(m, 'Player character preview', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_PLAYER_PREVIEW_LAYOUT, true));
      item(m, 'Opponent character preview', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_OPPONENT_PREVIEW_LAYOUT, true));
    });
    addMenu(state, 'Note', 'Audio', m ->
    {
      item(m, 'Longer sustain (selected)', 'E', () -> sustainBy(state, 1));
      item(m, 'Shorter sustain (selected)', 'Q', () -> sustainBy(state, -1));
      item(m, 'Flip side (selected)', null, () -> if (state.currentNoteSelection.length > 0)
        state.performCommand(new funkin.ui.debug.charting.commands.FlipNotesCommand(state.currentNoteSelection.copy())));
      item(m, 'Delete selected', 'Delete', () -> if (state.currentNoteSelection.length > 0)
        state.performCommand(new funkin.ui.debug.charting.commands.RemoveNotesCommand(state.currentNoteSelection.copy())));
      m.addComponent(new MenuSeparator());
      item(m, 'Note type to place...', null, () -> showTab(state, 'Chart'));
      item(m, 'Note data window...', null, () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_NOTE_DATA_LAYOUT, true));
    });
  }

  static function sustainBy(state:ChartEditorState, dir:Int):Void
  {
    var sel = state.currentNoteSelection;
    if (sel.length == 0) return;
    @:privateAccess var snapMs:Float = Conductor.instance.stepLengthMs * state.noteSnapRatio;
    var cmd = new funkin.ui.debug.charting.commands.GoldenSustainCommand(sel, dir * snapMs);
    if (cmd.shouldAddToHistory(state)) state.performCommand(cmd);
  }

  // ---------------------------------------------------------------- drawer tabs

  static function buildSongTab(state:ChartEditorState):Void
  {
    var sb = drawer;
    if (sb == null) return;
    EditorUI.useTheme('codename');
    sb.clearRows();
    sectionText = null;
    eventsText = null;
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
    bpmText = sb.addNote(bpmLabel()); // (kept up to date in updateInfo)
    sb.addChoice('Difficulty', () -> state.availableDifficulties, () -> state.selectedDifficulty, v ->
    {
      if (v == state.selectedDifficulty) return;
      state.performCommand(new funkin.ui.debug.charting.commands.SwitchDifficultyCommand(state.selectedDifficulty, v, state.selectedVariation,
        state.selectedVariation));
      trace('[GOLDEN] Chart Editor: difficulty -> $v');
    });
    sb.addHeader('Song windows');
    sb.addButtons([
      {caption: 'Metadata', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT, true), tooltip: 'BPM, characters, stage'},
      {caption: 'Difficulties', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_DIFFICULTY_LAYOUT, true)}
    ]);
    sb.addButtons([
      {caption: 'Freeplay', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_FREEPLAY_LAYOUT, true)},
      {caption: 'Playtest', fn: () -> state.testSongInPlayState(), tooltip: 'Play the chart in the game (Enter)'}
    ]);
    sb.addHeader('Characters');
    sb.addNote('Click a character icon above the lanes to change it.');
    sb.addButtons([
      {caption: 'Player', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_PLAYER_PREVIEW_LAYOUT, true), tooltip: 'Player preview'},
      {caption: 'Opponent', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_OPPONENT_PREVIEW_LAYOUT, true), tooltip: 'Opponent preview'}
    ]);
    EditorUI.useTheme('psych');
  }

  static function snapLabel(i:Int):String
    return '1/${ChartEditorState.SNAP_QUANTS[i]}';

  static function buildChartTab(state:ChartEditorState):Void
  {
    var sb = drawer;
    if (sb == null) return;
    EditorUI.useTheme('codename');
    sb.clearRows();
    bpmText = null;
    eventsText = null;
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
    sb.addChoice('Place as', () -> [''].concat(funkin.play.notes.notekind.NoteKindManager.listNoteKinds()), () -> state.noteKindToPlace ?? '', v ->
    {
      state.noteKindToPlace = v == '' ? null : v;
      trace('[GOLDEN] Chart Editor: new notes are "${v == '' ? 'normal' : v}"');
    });
    sb.addButtons([
      {caption: 'Select all', fn: () -> state.performCommand(new funkin.ui.debug.charting.commands.SelectAllItemsCommand(true, false)), tooltip: 'Ctrl+A'},
      {caption: 'Play (Space)', fn: () -> state.toggleAudioPlayback(), tooltip: 'Play / pause the song'}
    ]);
    sb.addHeader('MIDI');
    sb.addNote('Generate FNF charts (Easy - Expert) from a MIDI: rhythm, phrases and patterns, not a note dump.');
    sb.addButtons([
      {caption: 'Generate...', fn: () -> browseMidi(state, false), tooltip: 'Chart > Generate from MIDI (Ctrl+Shift+M)'},
      {caption: 'Regenerate', fn: () -> GoldenCharterHandler.regenerate(state), tooltip: 'Same MIDI and settings, new patterns (Ctrl+Shift+R)'}
    ]);
    sb.addButtons([
      {caption: 'Raw MIDI import...', fn: () -> browseMidi(state, true), tooltip: 'Every MIDI note becomes a chart note (old import)'}
    ]);
    EditorUI.useTheme('psych');
  }

  static function buildEventsTab(state:ChartEditorState):Void
  {
    var sb = drawer;
    if (sb == null) return;
    EditorUI.useTheme('codename');
    sb.clearRows();
    bpmText = null;
    sectionText = null;
    sb.addHeader('Events');
    eventsText = sb.addNote(eventsLabel(state));
    sb.addButtons([
      {caption: 'Event properties', fn: () -> state.setToolboxState(ChartEditorState.CHART_EDITOR_TOOLBOX_EVENT_DATA_LAYOUT, true), tooltip: 'Kind and values of new / selected events'}
    ]);
    sb.addNote('Camera focus events can be generated with Chart > Generate from MIDI.');
    EditorUI.useTheme('psych');
  }

  // ---------------------------------------------------------------- note card

  static final LANES:Array<String> = ['Left', 'Down', 'Up', 'Right'];

  /** Right card: the selected notes (time, lane, side, type, sustain). Hidden while nothing is selected. */
  static function buildNoteCard(state:ChartEditorState):Void
  {
    var ni = noteCard;
    if (ni == null) return;
    var sel = state.currentNoteSelection;
    ni.exists = sel.length > 0;
    if (sel.length == 0) return;
    EditorUI.useTheme('codename');
    ni.clearRows();
    var n = sel[0];
    var player = n.getMustHitNote();
    var col = player ? 0xFF31C8FF : 0xFFFF5C8A;
    ni.addBanner(sel.length > 1 ? '${sel.length} notes' : '${LANES[n.getDirection()]} note', (player ? 'Player' : 'Opponent') + '  ' + fmtMs(n.time),
      golden.editor.FxIcons.glyph('notes', 20), col);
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
    ni.addChoice('Type', () -> [''].concat(funkin.play.notes.notekind.NoteKindManager.listNoteKinds()), () -> n.kind ?? '', v ->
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
    EditorUI.useTheme('psych');
  }

  static function fmtMs(ms:Float):String
  {
    var s = Math.floor(ms / 1000);
    return '${Std.int(s / 60)}:${StringTools.lpad(Std.string(s % 60), '0', 2)}.${StringTools.lpad(Std.string(Std.int(ms % 1000)), '0', 3)}';
  }

  /** Called every frame from handleKeybinds. */
  static function updateInfo(state:ChartEditorState):Void
  {
    if (drawer == null) return;
    // rebuild the note card when the selection changes
    var sel = state.currentNoteSelection;
    var key = sel.length == 0 ? '' : '${sel.length}:${sel[0].time}:${sel[0].data}:${sel[0].length}:${sel[0].kind}';
    if (key != lastSelKey)
    {
      lastSelKey = key;
      buildNoteCard(state);
    }
    var c = Conductor.instance;
    var ms = state.scrollPositionInMs + state.playheadPositionInMs;
    var steps = ms / c.stepLengthMs;
    var beats = steps / 4;
    var measure = Math.floor(beats / c.timeSignatureNumerator) + 1;
    var total = Math.max(1, Math.ceil(state.songLengthInMs / c.measureLengthMs));
    if (posText != null) posText.text = '${fmtMs(ms)} / ${fmtMs(state.songLengthInMs)}\n'
      + 'Step ${Math.floor(steps)}  Beat ${Math.floor(beats) % c.timeSignatureNumerator + 1}  Measure $measure/$total  ${Math.round(c.bpm * 100) / 100} BPM  ${c.timeSignatureNumerator}/${c.timeSignatureDenominator}';
    if (songTitleText != null) songTitleText.text = state.currentSongName;
    if (songSubText != null) songSubText.text = state.selectedDifficulty.toUpperCase()
      + (state.selectedVariation == Constants.DEFAULT_VARIATION ? '' : '  (${state.selectedVariation})')
      + ((state.currentSongArtist ?? '') != '' ? '  -  ${state.currentSongArtist}' : '');
    if (snapLabelUI != null) snapLabelUI.text = '1/${state.noteSnapQuant}';
    var spd = state.menubarItemPlaybackSpeed;
    if (speedSlider != null && spd != null)
    {
      if (speedSlider.pos != spd.pos) speedSlider.pos = spd.pos;
      var pitch = Math.max(0.05, Math.min(2.0, Math.round(spd.pos * 2.0 / 100 / 0.05) * 0.05));
      if (speedLabelUI != null) speedLabelUI.text = '${Math.round(pitch * 100) / 100}x';
    }
    if (sectionText != null) sectionText.text = 'Section (measure) $measure of $total';
    if (eventsText != null) eventsText.text = eventsLabel(state);
    if (bpmText != null) bpmText.text = bpmLabel();
    if ((refreshClock += FlxG.elapsed) > 0.3)
    {
      refreshClock = 0;
      if (drawer.exists) drawer.refresh();
    }
  }

  public static function setup(state:ChartEditorState):Void
  {
    setupLayout(state);
    var fileMenu = state.menubarItemNewChart?.parentComponent;
    if (fileMenu == null)
    {
      trace('[GOLDEN] Chart Editor: File menu not found; MIDI menu entries not added (Ctrl+Shift+M still works).');
    }
    else
    {
      // File > Import MIDI (raw notes) keeps its place (after "Open Recent"); generation is in the Chart menu.
      var raw = new MenuItem();
      raw.id = 'menubarItemGoldenImportMidi';
      raw.text = 'Import MIDI (raw notes)...';
      raw.onClick = _ -> browseMidi(state, true);
      var index = -1;
      for (anchor in [state.menubarOpenRecent, state.menubarItemOpenChart])
        if (index < 0 && anchor != null && fileMenu.getComponentIndex(anchor) >= 0) index = fileMenu.getComponentIndex(anchor) + 1;
      if (index < 0) index = fileMenu.numComponents;
      fileMenu.addComponentAt(raw, index);
      var gen = new MenuItem();
      gen.id = 'menubarItemGoldenGenerateMidiFile';
      gen.text = 'Generate Chart from MIDI...';
      gen.shortcutText = 'Ctrl+Shift+M';
      gen.onClick = _ -> browseMidi(state, false);
      fileMenu.addComponentAt(gen, index + 1);
    }
    setupMenus(state);
    buildToolbarControls(state);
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
    if (!(FlxG.keys.pressed.CONTROL && FlxG.keys.pressed.SHIFT)) return;
    var gen = FlxG.keys.justPressed.M, regen = FlxG.keys.justPressed.R;
    if (!gen && !regen) return;
    if (state.isHaxeUIDialogOpen || golden.input.GoldenInput.isTyping())
    {
      trace('[GOLDEN] Chart Editor: Ctrl+Shift+${gen ? "M" : "R"} ignored (dialog open: ${state.isHaxeUIDialogOpen}, focus: ${golden.input.GoldenInput.typingReason()})');
      return;
    }
    if (gen) browseMidi(state, false);
    else
      GoldenCharterHandler.regenerate(state);
  }

  static function reopenGenerator(state:ChartEditorState):Void
  {
    var midi = GoldenCharterHandler.lastMidi;
    if (midi == null) browseMidi(state, false);
    else
      GoldenChartGenerateDialog.open(state, midi, GoldenCharterHandler.lastName, GoldenCharterHandler.lastSettings);
  }

  /** Pick a MIDI file; `raw` = the old note-for-note import, otherwise the Golden Charter. */
  public static function browseMidi(state:ChartEditorState, raw:Bool = true):Void
  {
    trace('[GOLDEN] Chart Editor: opening MIDI file dialog (${raw ? "raw import" : "generate"})');
    FileUtil.browseForFile('Import MIDI file', [FILE_FILTER_MIDI], function(file)
    {
      importMidiBytes(state, file.bytes, file.name, raw);
    }, function() trace('[GOLDEN] MIDI import cancelled'));
  }

  public static function importMidiBytes(state:ChartEditorState, bytes:haxe.io.Bytes, name:String, raw:Bool = true):Void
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
    if (raw) GoldenMidiImportDialog.open(state, midi, name);
    else
      GoldenChartGenerateDialog.open(state, midi, name);
  }
}
#end
