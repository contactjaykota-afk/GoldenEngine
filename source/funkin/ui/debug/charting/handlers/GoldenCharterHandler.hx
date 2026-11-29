package funkin.ui.debug.charting.handlers;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongTimeChange;
import funkin.data.song.SongRegistry;
import funkin.ui.debug.charting.commands.GoldenChartGenerateCommand;
import golden.charting.ChartGenerator;
import golden.charting.ChartStyle;
import golden.charting.MidiAnalysis;
import golden.charting.MidiFile;
import golden.charting.MidiImport;

typedef CharterSettings =
{
  /** Per MIDI track: 'skip', 'melody' (both sides, call and response), 'player', 'opponent'. */
  var targets:Array<String>;

  var difficulties:Array<String>;
  var holds:Bool;
  var chords:Bool;
  var camera:Bool;
  var opponentFirst:Bool;
  var offsetMs:Float;
  var seed:Int;
  var tempo:Bool;
}

typedef CharterResult =
{
  var charts:Map<String, Array<SongNoteData>>;
  var camera:Null<Array<SongEventData>>;
  var timeChanges:Null<Array<SongTimeChange>>;
  var summary:String;
  var counts:Map<String, {notes:Int, holds:Int, chords:Int}>;
}

/**
 * Golden Engine (new file): the Chart Editor side of the Golden Charter (golden.charting.ChartGenerator).
 *
 * - Learns the charting style from every chart the game can load (base game and enabled mods: all songs,
 *   variations and difficulties), once per session, and caches it.
 * - Generates Easy / Normal / Hard / Expert from a MIDI with the chosen settings and applies them as one
 *   undoable command; remembers the MIDI and settings so the chart can be regenerated (new seed) later.
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
class GoldenCharterHandler
{
  static var cachedProfile:Null<StyleProfile> = null;

  /** The last MIDI generated from, for Chart > Regenerate. */
  public static var lastMidi:Null<MidiFile> = null;

  public static var lastName:String = '';
  public static var lastSettings:Null<CharterSettings> = null;

  public static function profile():StyleProfile
  {
    if (cachedProfile != null) return cachedProfile;
    var learner = new ChartStyle();
    var t0 = haxe.Timer.stamp();
    for (id in SongRegistry.instance.listEntryIds())
    {
      for (variation in variationsOf(id))
      {
        var suffix = variation == Constants.DEFAULT_VARIATION ? '' : '-$variation';
        var chartPath = Paths.json('songs/$id/$id-chart$suffix');
        var metaPath = Paths.json('songs/$id/$id-metadata$suffix');
        try
        {
          if (!openfl.Assets.exists(chartPath) || !openfl.Assets.exists(metaPath)) continue;
          learner.addSongJson(id, openfl.Assets.getText(chartPath), openfl.Assets.getText(metaPath));
        }
        catch (e:Dynamic)
        {
          trace('[GOLDEN] Charter: skipped $id$suffix ($e)');
        }
      }
    }
    cachedProfile = learner.profile();
    trace('[GOLDEN] Charter: learned FNF charting style from ${cachedProfile.source} in ${Math.round((haxe.Timer.stamp() - t0) * 1000)} ms');
    for (t in ChartStyle.TIERS)
      trace('[GOLDEN] Charter:   $t: ${ChartStyle.describe(cachedProfile.tiers.get(t))}');
    return cachedProfile;
  }

  static function variationsOf(id:String):Array<String>
  {
    var out = [Constants.DEFAULT_VARIATION];
    try
    {
      var metaPath = Paths.json('songs/$id/$id-metadata');
      if (openfl.Assets.exists(metaPath))
      {
        var meta:Dynamic = haxe.Json.parse(openfl.Assets.getText(metaPath));
        var vars:Array<Dynamic> = meta?.playData?.songVariations ?? [];
        for (v in vars)
          out.push(Std.string(v));
      }
    }
    catch (_:Dynamic) {}
    return out;
  }

  /** Suggested track roles: the busiest non-drum track carries the melody (both sides); others are skipped. */
  public static function suggestTargets(midi:MidiFile):Array<String>
  {
    var best = -1, bestN = 0;
    for (t in midi.tracks)
    {
      if (t.notes.length == 0) continue;
      var drums = 0;
      for (n in t.notes)
        if (n.channel == 9) drums++;
      if (drums > t.notes.length / 2) continue;
      if (t.notes.length > bestN)
      {
        bestN = t.notes.length;
        best = t.index;
      }
    }
    return [for (t in midi.tracks) t.index == best ? 'melody' : 'skip'];
  }

  public static function defaultSettings(midi:MidiFile):CharterSettings
  {
    return {
      targets: suggestTargets(midi),
      difficulties: ChartStyle.TIERS.copy(),
      holds: true,
      chords: true,
      camera: true,
      opponentFirst: true,
      offsetMs: 0,
      seed: 1,
      tempo: true
    };
  }

  static function tracksWith(s:CharterSettings, role:String):Array<Int>
    return [for (i in 0...s.targets.length) if (s.targets[i] == role) i];

  /** Analyse + generate (no changes to the chart). */
  public static function build(midi:MidiFile, s:CharterSettings):CharterResult
  {
    var style = profile();
    var groups:Array<{a:MidiAnalysis, mode:SideMode}> = [];
    for (role in ['melody', 'player', 'opponent'])
    {
      var tracks = tracksWith(s, role);
      if (tracks.length == 0) continue;
      var a = MidiAnalysis.analyze(midi, tracks);
      if (a.onsets.length == 0) continue;
      groups.push({a: a, mode: role == 'melody' ? Alternate : (role == 'player' ? PlayerOnly : OpponentOnly)});
    }
    var opts:GeneratorOptions = {seed: s.seed, holds: s.holds, chords: s.chords, opponentFirst: s.opponentFirst, offsetMs: s.offsetMs};
    var charts = new Map<String, Array<SongNoteData>>();
    var counts = new Map<String, {notes:Int, holds:Int, chords:Int}>();
    for (diff in s.difficulties)
    {
      var notes:Array<SongNoteData> = [];
      var c = {notes: 0, holds: 0, chords: 0};
      for (g in groups)
      {
        var r = ChartGenerator.generate(g.a, ChartGenerator.phraseSides(g.a, g.mode, s.opponentFirst), style.tiers.get(diff), diff, opts);
        for (n in r.notes)
          notes.push(new SongNoteData(n.time, n.data, n.length));
        c.notes += r.notes.length;
        c.holds += r.holds;
        c.chords += r.chords;
      }
      notes.sort((x, y) -> x.time != y.time ? (x.time < y.time ? -1 : 1) : x.data - y.data);
      charts.set(diff, notes);
      counts.set(diff, c);
    }
    var camera:Null<Array<SongEventData>> = null;
    if (s.camera && groups.length > 0)
    {
      var g = groups[0];
      camera = [
        for (cue in ChartGenerator.cameraCues(g.a, ChartGenerator.phraseSides(g.a, g.mode, s.opponentFirst), s.offsetMs))
          new SongEventData(cue.time, 'FocusCamera', {char: cue.target})
      ];
    }
    var timeChanges:Null<Array<SongTimeChange>> = null;
    if (s.tempo)
    {
      var r = MidiImport.convert(midi, [], {minSustainMs: 0, offsetMs: s.offsetMs});
      timeChanges = [for (c in r.timeChanges) new SongTimeChange(c.time, c.bpm, c.num, c.den)];
    }
    var summary = groups.length == 0 ? 'No track chosen: set a track to Melody, Player or Opponent.' : [for (g in groups) g.a.summary()].join('; ');
    return {charts: charts, camera: camera, timeChanges: timeChanges, summary: summary, counts: counts};
  }

  /** Generate and apply (one undoable step). */
  public static function apply(state:ChartEditorState, midi:MidiFile, name:String, s:CharterSettings):Bool
  {
    var r = build(midi, s);
    var total = 0;
    for (c in r.counts)
      total += c.notes;
    if (total == 0)
    {
      state.warning('Generate Chart', r.summary);
      return false;
    }
    lastMidi = midi;
    lastName = name;
    lastSettings = s;
    state.performCommand(new GoldenChartGenerateCommand(r.charts, r.camera, r.timeChanges));
    var desc = [for (d in s.difficulties) '$d ${r.counts.get(d).notes}'].join(', ');
    trace('[GOLDEN] Charter: generated from $name (seed ${s.seed}): $desc; ${r.summary}');
    state.success('Charts Generated', '$name: $desc notes. Play (Space) to check, Ctrl+Z to undo.');
    return true;
  }

  /** Chart > Regenerate from MIDI: same MIDI and settings, a new seed (different patterns, same rhythm rules). */
  public static function regenerate(state:ChartEditorState):Void
  {
    if (lastMidi == null || lastSettings == null)
    {
      state.warning('Regenerate', 'Generate a chart from a MIDI first (Chart > Generate from MIDI...).');
      return;
    }
    var s = Reflect.copy(lastSettings);
    s.seed = lastSettings.seed + 1;
    apply(state, lastMidi, lastName, s);
  }
}
#end
