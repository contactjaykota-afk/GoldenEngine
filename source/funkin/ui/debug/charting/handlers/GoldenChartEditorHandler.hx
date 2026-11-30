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
  static var drawerOpen:Bool = false; // Codename look: the grid gets the room; the menus and the ">" tab open the panel
  static var currentTab:String = 'Song';

  static var posText:Null<flixel.text.FlxText> = null;
  static var sectionText:Null<flixel.text.FlxText> = null;
  static var eventsText:Null<flixel.text.FlxText> = null;
  static var bpmText:Null<flixel.text.FlxText> = null;
  static var songTitleText:Null<flixel.text.FlxText> = null;
  static var songSubText:Null<flixel.text.FlxText> = null;
  static var snapLabelUI:Null<haxe.ui.components.Label> = null;
  static var playButtonUI:Null<haxe.ui.components.Button> = null;
  static var speedSlider:Null<haxe.ui.components.HorizontalSlider> = null;
  static var speedLabelUI:Null<haxe.ui.components.Label> = null;

  /** Esc pressed in the editor (not in a dialog / text field): the chart test starts when it is released. */
  public static var escArmed:Bool = false;

  static var pastShade:Null<FlxSprite> = null;
  static var sideFade:Null<FlxSprite> = null;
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
    if (noteCard != null && noteCard.exists && mx >= noteCard.x - 4 && mx < noteCard.x + CARD_W && my < PANEL_TOP + noteCard.ph + 4) return true;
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
    noteCard = new Inspector(FlxG.width - CARD_W - 62, PANEL_TOP, CARD_W - 4, 230);
    addUI(state, noteCard);
    EditorUI.useTheme('psych');
    var startOpen = drawerOpen; // showTab opens the drawer; keep it closed by default (Codename look)
    showTab(state, currentTab);
    setDrawer(state, startOpen);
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
    // Codename look: purple at the top fading to a dark purple, slightly see-through so the grid shows under it.
    band.pixels = flixel.util.FlxGradient.createGradientBitmapData(FlxG.width, h, [0xF0412A62, 0xF0261A38, 0xF01A1226], 1, 90);
    band.scrollFactor.set();
    band.zIndex = 28; // over the grid / notes scrolling up, under the icons (30) and the playhead
    state.add(band);
    var edge = new FlxSprite(0, top + h - 1).makeGraphic(FlxG.width, 1, 0x70FFFFFF);
    edge.scrollFactor.set();
    edge.zIndex = 28;
    state.add(edge);

    // Codename look: a soft grey fade into the grid from the left (behind the measure numbers).
    sideFade = new FlxSprite();
    sideFade.pixels = flixel.util.FlxGradient.createGradientBitmapData(96, 8, [0x00303030, 0xC0353535], 1, 0);
    sideFade.origin.set(0, 0);
    sideFade.zIndex = 9; // under the grid (10)
    state.add(sideFade);

    // Lane labels (the upstream "select all notes on this side" buttons) sit under the icons, like Codename's.
    for (b in [state.buttonSelectOpponent, state.buttonSelectPlayer, state.buttonSelectEvent])
      if (b != null) b.styleNames = 'goldenLaneLabel';
    if (state.buttonSelectDummy != null) state.buttonSelectDummy.hidden = true; // empty filler beside the lanes

    // Codename look: the part of the grid above the playhead (already played) is darker.
    pastShade = new FlxSprite().makeGraphic(1, 1, 0xFF000000);
    pastShade.origin.set(0, 0);
    pastShade.alpha = 0.45;
    pastShade.zIndex = 11; // over the grid (10), under measure ticks (20) and notes (24+)
    state.add(pastShade);

    songTitleText = EditorUI.text(12, top + 6, 400, '', 20, 0xFFFFFFFF);
    songSubText = EditorUI.text(12, top + 31, 400, '', 14, 0xFFF5C542);
    posText = EditorUI.text(FlxG.width - 432, top + 6, 420, '', 14, 0xFFF4F0FA);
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

  // ---------------------------------------------------------------- grid zoom

  /** Zoom levels (step height = GRID_SIZE * level). Notes and lane widths keep their size; time is stretched. */
  public static final ZOOM_LEVELS:Array<Float> = [0.5, 0.625, 0.75, 0.875, 1.0, 1.25, 1.5, 1.75, 2.0];

  static var zoomLabelUI:Null<haxe.ui.components.Label> = null;

  /** Grid square size (px) for a zoom level; 100 % = ChartEditorState.BASE_GRID_SIZE (40 px, the Codename scale). */
  public static function zoomStepHeight(level:Float):Int
  {
    var lo = ZOOM_LEVELS[0], hi = ZOOM_LEVELS[ZOOM_LEVELS.length - 1];
    return Std.int(Math.round(ChartEditorState.BASE_GRID_SIZE * Math.max(lo, Math.min(hi, level))));
  }

  static function zoomIndex():Int
  {
    var best = 0;
    for (i in 0...ZOOM_LEVELS.length)
      if (Math.abs(ZOOM_LEVELS[i] - golden.GoldenSettings.chartZoom) < Math.abs(ZOOM_LEVELS[best] - golden.GoldenSettings.chartZoom)) best = i;
    return best;
  }

  static function zoomText():String
    return '${Math.round(ChartEditorState.GRID_SIZE / ChartEditorState.BASE_GRID_SIZE * 100)}%';

  /** Z / X, Ctrl+wheel, Ctrl+= / Ctrl+-, View > Zoom, toolbar - / +. */
  public static function zoomBy(state:ChartEditorState, dir:Int):Void
  {
    var i = Std.int(Math.max(0, Math.min(ZOOM_LEVELS.length - 1, zoomIndex() + dir)));
    setZoom(state, ZOOM_LEVELS[i]);
  }

  /**
   * Zoom the chart workspace: the grid squares, beat / measure lines, notes, sustains, events, selection,
   * playhead, measure ticks, lane labels and waveforms all scale together (GRID_SIZE = STEP_HEIGHT = 40 px
   * x level). The menubar, band, panels and text keep their size. The song position at the top of the grid
   * and at the playhead stays the same.
   */
  @:access(funkin.ui.debug.charting.components.ChartEditorMeasureTicks)
  @:access(funkin.ui.debug.charting.components.ChartEditorEventSprite)
  public static function setZoom(state:ChartEditorState, level:Float):Void
  {
    var size = zoomStepHeight(level);
    golden.GoldenSettings.chartZoom = size / ChartEditorState.BASE_GRID_SIZE;
    if (size == ChartEditorState.GRID_SIZE && size == ChartEditorState.STEP_HEIGHT) return;
    var oldSize = ChartEditorState.STEP_HEIGHT;
    var scrollSteps = state.scrollPositionInSteps;
    var playheadSteps = state.playheadPositionInSteps;
    // The scroll ease target is in pixels too: rescale it, or the view eases back to the old pixel position.
    var easeSteps:Null<Float> = state.currentScrollEase == null ? null : state.currentScrollEase / oldSize;

    ChartEditorState.GRID_SIZE = size;
    ChartEditorState.STEP_HEIGHT = size;
    ChartEditorThemeHandler.updateTheme(state); // grid bitmap, measure ticks + dividers, selection square bitmaps

    var gx = ChartEditorState.GRID_X_POS;
    var grid = state.gridTiledSprite;
    if (grid != null)
    {
      grid.width = state.gridBitmap?.width ?? size * ChartEditorThemeHandler.TOTAL_COLUMN_COUNT;
      grid.x = gx;
      grid.height = state.songLengthInPixels;
    }
    var ticks = state.measureTicks;
    if (ticks != null)
    {
      ticks.measureTicksSprite.width = size;
      ticks.x = gx - size;
      ticks.setHeight(state.songLengthInPixels);
    }

    // Playhead: the line spans the ticks column + all lanes; the handle sits on the ticks column.
    var ph = state.gridPlayhead;
    if (ph != null)
    {
      ph.x = gx;
      var members = ph.members;
      if (members.length > 0 && members[0] != null)
      {
        members[0].setGraphicSize(size * ChartEditorThemeHandler.TOTAL_COLUMN_COUNT + size, ChartEditorState.PLAYHEAD_HEIGHT);
        members[0].updateHitbox();
        members[0].x = gx - size;
      }
      if (members.length > 1 && members[1] != null)
      {
        members[1].setGraphicSize(size, members[1].frameHeight);
        members[1].updateHitbox();
        members[1].x = gx - size;
      }
    }

    // Lane labels (select buttons) follow the lanes.
    var s4 = size * ChartEditorState.STRUMLINE_SIZE;
    if (state.buttonSelectOpponent != null)
    {
      state.buttonSelectOpponent.x = gx;
      state.buttonSelectOpponent.width = s4;
    }
    if (state.buttonSelectPlayer != null)
    {
      state.buttonSelectPlayer.x = gx + s4;
      state.buttonSelectPlayer.width = s4;
    }
    if (state.buttonSelectEvent != null)
    {
      state.buttonSelectEvent.x = gx + s4 * 2;
      state.buttonSelectEvent.width = size;
    }

    // Notes, sustains and events resize from GRID_SIZE; positions follow on the next display pass.
    for (n in state.renderedNotes.members)
      if (n != null && n.exists && n.noteData != null) n.playNoteAnimation();
    for (h in state.renderedHoldNotes.members)
      if (h != null && h.exists && h.noteData != null) h.updateHoldNoteGraphic();
    for (e in state.renderedEvents.members)
      if (e != null && e.exists && e.eventData != null) e.refresh();
    if (state.gridGhostNote != null && state.gridGhostNote.noteData != null) state.gridGhostNote.playNoteAnimation();
    if (state.gridGhostHoldNote != null) state.gridGhostHoldNote.updateHoldNoteGraphic();
    if (state.gridGhostEvent != null) state.gridGhostEvent.refresh();

    for (w in state.audioWaveforms.members)
      if (w != null)
      {
        w.height = size * 16;
        w.width = size * 2;
      }
    state.waveformsDirty = true;

    // Same steps, new pixels. Reset the playhead first so the scroll setter does not clamp it with stale values.
    @:bypassAccessor state.playheadPositionInPixels = 0;
    @:bypassAccessor state.scrollPositionInPixels = -1;
    state.scrollPositionInPixels = scrollSteps * size;
    state.playheadPositionInPixels = playheadSteps * size;
    if (easeSteps != null) state.currentScrollEase = easeSteps * size;

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.notePreviewViewportBoundsDirty = true;
    if (zoomLabelUI != null) zoomLabelUI.text = zoomText();
    golden.GoldenSettings.save();
    trace('[GOLDEN] Chart Editor: zoom ${zoomText()} (grid $size px)');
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

  /**
   * The user wants a full-window grid: upstream's bottom strip (play / seek buttons, time, beat, step,
   * difficulty, BPM, snap, remaining time) and the timeline slider above it leave the layout. Their jobs moved:
   * play / pause = toolbar button + Space; start / end / sections / difficulty = Chart menu + Home / End / A / D;
   * time / step / beat / measure / BPM / time signature = band; snap = toolbar; seeking = minimap (right edge),
   * playhead handle, wheel, keys. ChartEditorState.PLAYBAR_HEIGHT is 0, so the grid area reaches the bottom.
   */
  static function removeBottomBar(state:ChartEditorState):Void
  {
    var bar = state.root?.findComponent('playbar', haxe.ui.core.Component);
    if (bar != null)
    {
      bar.hidden = true; // `hidden` takes it out of the layout (the spacer above now fills the window)
      bar.includeInLayout = false;
    }
    else
      trace('[GOLDEN] Chart Editor: playbar not found (bottom bar not removed)');
    if (state.playbarHeadLayout != null)
    {
      state.playbarHeadLayout.hidden = true;
      state.playbarHeadLayout.visible = false;
    }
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

    playButtonUI = toolbarButton('>', 'Play / pause (Space)', () -> state.toggleAudioPlayback());
    box.addComponent(playButtonUI);
    var gapPlay = toolbarLabel('');
    gapPlay.width = 10;
    box.addComponent(gapPlay);
    box.addComponent(toolbarLabel('Snap'));
    box.addComponent(toolbarButton('<', 'Coarser snap', () -> quantStep(state, -1)));
    snapLabelUI = toolbarLabel('1/16');
    snapLabelUI.styleNames = 'goldenSnapCurrent';
    snapLabelUI.width = 46;
    snapLabelUI.textAlign = 'center';
    box.addComponent(snapLabelUI);
    box.addComponent(toolbarButton('>', 'Finer snap', () -> quantStep(state, 1)));

    var gap0 = toolbarLabel('');
    gap0.width = 12;
    box.addComponent(gap0);
    box.addComponent(toolbarLabel('Zoom'));
    box.addComponent(toolbarButton('-', 'Zoom out (Z, Ctrl+wheel down, Ctrl+-)', () -> zoomBy(state, -1)));
    zoomLabelUI = toolbarLabel(zoomText());
    zoomLabelUI.styleNames = 'goldenSnapCurrent';
    zoomLabelUI.width = 44;
    zoomLabelUI.textAlign = 'center';
    box.addComponent(zoomLabelUI);
    box.addComponent(toolbarButton('+', 'Zoom in (X, Ctrl+wheel up, Ctrl+=)', () -> zoomBy(state, 1)));

    var gap = toolbarLabel('');
    gap.width = 12;
    box.addComponent(gap);
    box.addComponent(toolbarLabel('Speed'));
    var slider = new haxe.ui.components.HorizontalSlider();
    slider.id = 'goldenPlaybackSpeed';
    slider.min = 0;
    slider.max = 100;
    slider.width = 80;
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
      item(m, 'Play / pause', 'Space', () -> state.toggleAudioPlayback(), 'menubarItemGoldenPlay');
      item(m, 'Go to start', 'Home', () -> state.playbarButtonPressed = 'playbarStart');
      item(m, 'Go to end', 'End', () -> state.playbarButtonPressed = 'playbarEnd');
      item(m, 'Previous section', 'A', () -> state.playbarButtonPressed = 'playbarBack');
      item(m, 'Next section', 'D', () -> state.playbarButtonPressed = 'playbarForward');
      item(m, 'Next difficulty', null, () -> state.incrementDifficulty(1));
      item(m, 'Previous difficulty', null, () -> state.incrementDifficulty(-1));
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
    // View > Zoom in / out / reset (grid zoom).
    // (the menu item's direct parent is a container inside the Menu, so walk up; else find the "View" menu by text)
    var viewMenu:Null<haxe.ui.core.Component> = state.menubarItemViewWaveforms?.parentComponent;
    while (viewMenu != null && !Std.isOfType(viewMenu, Menu))
      viewMenu = viewMenu.parentComponent;
    if (viewMenu == null)
      for (c in state.menubar.findComponents(null, Menu))
        if (c.text == 'View') viewMenu = c;
    if (viewMenu != null)
    {
      var m:Menu = cast viewMenu;
      m.addComponent(new MenuSeparator());
      item(m, 'Zoom in', 'X', () -> zoomBy(state, 1), 'menubarItemGoldenZoomIn');
      item(m, 'Zoom out', 'Z', () -> zoomBy(state, -1), 'menubarItemGoldenZoomOut');
      item(m, 'Reset zoom (100%)', 'Ctrl+0', () -> setZoom(state, 1.0), 'menubarItemGoldenZoomReset');
      if ((m.width ?? 0) < 260) m.width = 260;
    }
    else
      trace('[GOLDEN] Chart Editor: View menu not found; zoom only via toolbar / Ctrl+wheel.');

    // Help > Charting Controls (the Psych-style key list).
    for (c in state.menubar.findComponents(null, Menu))
      if (c.text == 'Help')
      {
        var help:Menu = cast c;
        help.addComponentAt(new MenuSeparator(), 0);
        var it = new MenuItem();
        it.id = 'menubarItemGoldenControls';
        it.text = 'Charting Controls';
        it.onClick = _ -> showControls(state);
        help.addComponentAt(it, 0);
        break;
      }
  }

  public static final CONTROLS:Array<Array<String>> = [
    ['W/S or Mouse Wheel', 'Scroll through the song with the conductor strumline'],
    ['A/D', 'Previous / next section'],
    ['Left/Right', 'Change beat snap'],
    ['Up/Down', 'Move the strumline by one snap'],
    ['Shift', 'Scroll 4x faster'],
    ['Ctrl + Left click', 'Select a note'],
    ['Z/X', 'Zoom out / in (also Ctrl+wheel)'],
    ['Escape', 'Test your chart (from the strumline)'],
    ['Enter', 'Play your chart (from the start)'],
    ['Q/E', 'Shorter / longer sustain'],
    ['Space', 'Stop or resume the song'],
    ['Ctrl+Q', 'Exit the Chart Editor']
  ];

  static function showControls(state:ChartEditorState):Void
  {
    var d = new haxe.ui.containers.dialogs.Dialog();
    d.title = 'Charting Controls';
    d.width = 520;
    d.destroyOnClose = true;
    d.closable = true;
    var box = new haxe.ui.containers.VBox();
    box.percentWidth = 100;
    for (row in CONTROLS)
    {
      var h = new haxe.ui.containers.HBox();
      var k = new haxe.ui.components.Label();
      k.text = row[0];
      k.width = 170;
      k.styleNames = 'goldenControlKey';
      var v = new haxe.ui.components.Label();
      v.text = row[1];
      h.addComponent(k);
      h.addComponent(v);
      box.addComponent(h);
    }
    d.addComponent(box);
    state.isHaxeUIDialogOpen = true;
    d.onDialogClosed = _ -> state.isHaxeUIDialogOpen = false;
    d.showDialog(true);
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

  static function updatePastShade(state:ChartEditorState):Void
  {
    var s = pastShade, grid = state.gridTiledSprite;
    if (s == null || grid == null) return;
    if (sideFade != null)
    {
      var left = (state.measureTicks?.x ?? grid.x) - sideFade.frameWidth;
      sideFade.visible = state.currentTheme == Golden;
      sideFade.setPosition(left, ChartEditorState.GRID_INITIAL_Y_POS);
      sideFade.scale.set(1, (FlxG.height - ChartEditorState.GRID_INITIAL_Y_POS) / sideFade.frameHeight);
    }
    var top = Math.max(grid.y, 0);
    var bottom = Math.min(state.gridPlayhead.y, grid.y + grid.height);
    s.visible = state.currentTheme == Golden && bottom > top;
    if (!s.visible) return;
    s.setPosition(grid.x, top);
    s.scale.set(ChartEditorState.GRID_SIZE * ChartEditorThemeHandler.TOTAL_COLUMN_COUNT, bottom - top);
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
      + 'Step: ${Math.floor(steps)}\nBeat: ${Math.floor(beats) % c.timeSignatureNumerator + 1}\nMeasure: $measure / $total\n'
      + 'BPM: ${Math.round(c.bpm * 100) / 100}\nTime Signature: ${c.timeSignatureNumerator}/${c.timeSignatureDenominator}';
    if (songTitleText != null) songTitleText.text = state.currentSongName;
    if (songSubText != null) songSubText.text = state.selectedDifficulty.toUpperCase()
      + (state.selectedVariation == Constants.DEFAULT_VARIATION ? '' : '  (${state.selectedVariation})')
      + ((state.currentSongArtist ?? '') != '' ? '  -  ${state.currentSongArtist}' : '');
    if (snapLabelUI != null) snapLabelUI.text = '1/${state.noteSnapQuant}';
    if (playButtonUI != null) playButtonUI.text = (state.audioInstTrack?.isPlaying ?? false) ? '||' : '>';
    var spd = state.menubarItemPlaybackSpeed;
    if (speedSlider != null && spd != null)
    {
      if (speedSlider.pos != spd.pos) speedSlider.pos = spd.pos;
      var pitch = Math.max(0.05, Math.min(2.0, Math.round(spd.pos * 2.0 / 100 / 0.05) * 0.05));
      if (speedLabelUI != null) speedLabelUI.text = '${Math.round(pitch * 100) / 100}x';
    }
    updatePastShade(state);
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
    removeBottomBar(state);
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
    // Psych-style charting controls: Z / X zoom out / in (plain keys; Ctrl+Z / Ctrl+X stay undo / cut).
    if (!FlxG.keys.pressed.CONTROL && !FlxG.keys.pressed.SHIFT && !FlxG.keys.pressed.ALT && !state.isHaxeUIDialogOpen
      && !state.isHaxeUIFocused && !golden.input.GoldenInput.isTyping() && state.currentLiveInputStyle == None)
    {
      if (FlxG.keys.justPressed.Z) zoomBy(state, -1);
      else if (FlxG.keys.justPressed.X) zoomBy(state, 1);
    }
    if (FlxG.keys.pressed.CONTROL && !FlxG.keys.pressed.SHIFT && !state.isHaxeUIDialogOpen && !golden.input.GoldenInput.isTyping())
    {
      if (FlxG.keys.justPressed.PLUS || FlxG.keys.justPressed.NUMPADPLUS) zoomBy(state, 1);
      else if (FlxG.keys.justPressed.MINUS || FlxG.keys.justPressed.NUMPADMINUS) zoomBy(state, -1);
      else if (FlxG.keys.justPressed.ZERO || FlxG.keys.justPressed.NUMPADZERO) setZoom(state, 1.0);
    }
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
