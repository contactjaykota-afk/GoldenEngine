package funkin.ui.debug.charting.commands;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongTimeChange;
import funkin.ui.debug.charting.toolboxes.ChartEditorMetadataToolbox;

/**
 * Golden Engine (new file): applies a Golden Charter result (charts generated from a MIDI) as ONE undoable step:
 * the notes of every generated difficulty in the current variation (replacing them), new difficulties added to
 * the song (e.g. "expert", with the scroll speed of the hardest existing one), FocusCamera events where the
 * singer changes (replacing the old FocusCamera events), and optionally the MIDI's BPM / time signature changes.
 * Undo restores all of it. The notes are normal SongNoteData: edit, play and save them like any chart.
 */
@:nullSafety @:access(funkin.ui.debug.charting.ChartEditorState)
class GoldenChartGenerateCommand implements ChartEditorCommand
{
  var charts:Map<String, Array<SongNoteData>>;
  var cameraEvents:Null<Array<SongEventData>>;
  var timeChanges:Null<Array<SongTimeChange>>;

  var prevNotes:Map<String, Null<Array<SongNoteData>>> = [];
  var prevDifficulties:Array<String> = [];
  var prevScrollSpeeds:Map<String, Null<Float>> = [];
  var prevEvents:Array<SongEventData> = [];
  var prevTimeChanges:Array<SongTimeChange> = [];
  var prevDifficulty:String = '';

  public function new(charts:Map<String, Array<SongNoteData>>, cameraEvents:Null<Array<SongEventData>>, timeChanges:Null<Array<SongTimeChange>>)
  {
    this.charts = charts;
    this.cameraEvents = cameraEvents;
    this.timeChanges = timeChanges;
  }

  public function execute(state:ChartEditorState):Void
  {
    var data = state.currentSongChartData;
    var meta = state.currentSongMetadata;
    prevDifficulties = meta.playData.difficulties.copy();
    prevEvents = state.currentSongChartEventData.copy();
    prevTimeChanges = meta.timeChanges.copy();
    prevDifficulty = state.selectedDifficulty;
    prevNotes = [];
    prevScrollSpeeds = [];

    var speedFrom = prevDifficulties.length > 0 ? prevDifficulties[prevDifficulties.length - 1] : state.selectedDifficulty;
    var baseSpeed:Float = data.scrollSpeed.get(speedFrom) ?? state.currentSongChartScrollSpeed;
    for (diff => notes in charts)
    {
      prevNotes.set(diff, data.notes.get(diff));
      prevScrollSpeeds.set(diff, data.scrollSpeed.get(diff));
      data.notes.set(diff, notes);
      if (!data.scrollSpeed.exists(diff)) data.scrollSpeed.set(diff, baseSpeed);
      if (!meta.playData.difficulties.contains(diff)) meta.playData.difficulties.push(diff);
    }
    if (cameraEvents != null)
    {
      var kept = [for (e in prevEvents) if (e.eventKind != 'FocusCamera') e];
      state.currentSongChartEventData = kept.concat(cameraEvents);
    }
    if (timeChanges != null && timeChanges.length > 0) applyTimeChanges(state, timeChanges);
    if (!charts.exists(state.selectedDifficulty))
    {
      for (d in ['normal', 'hard', 'easy', 'expert'])
        if (charts.exists(d))
        {
          state.selectedDifficulty = d;
          break;
        }
    }
    state.currentNoteSelection = [];
    state.currentEventSelection = [];
    markDirty(state);
  }

  public function undo(state:ChartEditorState):Void
  {
    var data = state.currentSongChartData;
    var meta = state.currentSongMetadata;
    for (diff => notes in prevNotes)
    {
      if (notes == null) data.notes.remove(diff);
      else
        data.notes.set(diff, notes);
      var sp = prevScrollSpeeds.get(diff);
      if (sp == null) data.scrollSpeed.remove(diff);
      else
        data.scrollSpeed.set(diff, sp);
    }
    meta.playData.difficulties = prevDifficulties.copy();
    state.currentSongChartEventData = prevEvents.copy();
    if (timeChanges != null && timeChanges.length > 0) applyTimeChanges(state, prevTimeChanges);
    state.selectedDifficulty = prevDifficulty;
    state.currentNoteSelection = [];
    state.currentEventSelection = [];
    state.playSound(Paths.sound('chartingSounds/undo'));
    markDirty(state);
  }

  static function applyTimeChanges(state:ChartEditorState, changes:Array<SongTimeChange>):Void
  {
    state.currentSongMetadata.timeChanges = changes.copy();
    Conductor.instance.mapTimeChanges(state.currentSongMetadata.timeChanges);
    var metadataToolbox:Null<ChartEditorMetadataToolbox> = cast state.getToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT);
    if (metadataToolbox != null) metadataToolbox.refreshTimeChangeInputs();
    state.notePreviewViewportBoundsDirty = true;
    state.updateSongTime();
    state.updateGridHeight();
    state.updateTimeSignature();
  }

  static function markDirty(state:ChartEditorState):Void
  {
    state.saveDataDirty = true;
    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.editButtonsDirty = true;
    state.sortChartData();
  }

  public function shouldAddToHistory(state:ChartEditorState):Bool
    return charts.keys().hasNext();

  public function toString():String
  {
    var n = 0;
    for (c in charts)
      n += c.length;
    return 'Generate ${[for (k in charts.keys()) k].length} Charts from MIDI ($n notes)';
  }
}
#end
