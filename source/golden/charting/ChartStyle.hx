package golden.charting;

import haxe.Json;

/**
 * What a difficulty "looks like" in real FNF charts, measured per strumline (one side's notes).
 * All rhythmic values are in beats so they carry over to any tempo.
 */
typedef TierStyle =
{
  /** Charts / notes this tier was learned from (0 = built-in defaults). */
  var charts:Int;
  var notes:Int;

  /** Notes per beat while the side is playing (over the measures in which that side has notes). */
  var notesPerBeat:Float;

  /** Share of notes on each subdivision class: [quarter, 8th, 16th, triplet, finer]. */
  var subdiv:Array<Float>;

  /** Short gaps between one side's consecutive notes: 5th percentile, in beats. */
  var minGapBeats:Float;

  /** Share of gaps between one side's notes that are 1/4 beat or shorter (how much fast rhythm). */
  var fastShare:Float;

  /** Share of note onsets that are chords (2+ lanes at once). */
  var chordRate:Float;

  /** Share of notes that are holds, and the median hold length in beats. */
  var holdRate:Float;
  var holdBeats:Float;

  /** Share of consecutive single notes on the same lane (jacks). */
  var jackRate:Float;

  /** Lane distance of moves between consecutive notes: shares of 1, 2 and 3 lanes. */
  var moves:Array<Float>;

  /** Share of moves that reverse direction (zig-zags / trills vs. rolls). */
  var reversalRate:Float;

  /** Typical (median) length of streams: runs of notes 1/4 beat apart or less. */
  var streamLen:Float;
}

typedef StyleProfile =
{
  /** Where it was learned from, for the import dialog ("27 songs, 96 charts" / "built-in"). */
  var source:String;

  var tiers:Map<String, TierStyle>;
}

private class Acc
{
  public var charts = 0;
  public var notes = 0;
  public var activeBeats = 0.0;
  public var subdiv = [0, 0, 0, 0, 0];
  public var gaps:Array<Float> = [];
  public var onsets = 0;
  public var chords = 0;
  public var holds = 0;
  public var holdLens:Array<Float> = [];
  public var singles = 0;
  public var jacks = 0;
  public var moves = [0, 0, 0];
  public var turns = 0;
  public var dirMoves = 0;
  public var runs:Array<Float> = [];

  public function new() {}
}

/**
 * Golden Engine — learns charting style from existing FNF charts (the "Golden Charter" model).
 *
 * Feeds every available chart (base game and mods) through `addSongJson` / `addChart`, measuring per
 * difficulty tier and per strumline: note density, which subdivisions are used, chords, holds, jacks,
 * lane movement, zig-zags and streams. Nothing is copied from the charts: only these statistics are
 * kept, and ChartGenerator uses them to decide how a generated chart for each difficulty should feel.
 *
 * Tiers: easy, normal, hard, expert. FNF's "erect" difficulty counts as hard and "nightmare" as expert.
 */
class ChartStyle
{
  public static final TIERS:Array<String> = ['easy', 'normal', 'hard', 'expert'];

  var acc:Map<String, Acc> = [];
  var songs:Array<String> = [];

  public function new()
  {
    for (t in TIERS)
      acc.set(t, new Acc());
  }

  public static function tierOf(difficulty:String):Null<String>
  {
    return switch (difficulty.toLowerCase())
    {
      case 'easy': 'easy';
      case 'normal': 'normal';
      case 'hard' | 'erect': 'hard';
      case 'nightmare' | 'expert': 'expert';
      default: null;
    }
  }

  /** Subdivision class of a beat position: 0 quarter, 1 8th, 2 16th, 3 triplet, 4 finer. */
  public static function subdivClass(beat:Float):Int
  {
    var p = Math.round(beat * 24) % 24;
    if (p < 0) p += 24;
    return switch (p)
    {
      case 0: 0;
      case 12: 1;
      case 6 | 18: 2;
      case 8 | 16 | 4 | 20: 3;
      default: 4;
    }
  }

  /**
   * Learn from one song: its chart JSON (FNF 2.x: notes per difficulty) and metadata JSON (time changes).
   * Returns the number of difficulty charts used. Bad / unknown data is skipped.
   */
  public function addSongJson(id:String, chartJson:String, metadataJson:String):Int
  {
    var chart:Dynamic, meta:Dynamic;
    try
    {
      chart = Json.parse(chartJson);
      meta = Json.parse(metadataJson);
    }
    catch (e:Dynamic)
    {
      return 0;
    }
    var tempo = TempoMap.fromMetadata(Reflect.field(meta, 'timeChanges'));
    var notesField:Dynamic = Reflect.field(chart, 'notes');
    if (notesField == null) return 0;
    var used = 0;
    for (diff in Reflect.fields(notesField))
    {
      var raw:Array<Dynamic> = Reflect.field(notesField, diff);
      if (raw == null || raw.length < 16) continue;
      var notes = [
        for (n in raw)
          {
            t: (Reflect.field(n, 't') : Float),
            d: Std.int(Reflect.field(n, 'd') ?? 0),
            l: (Reflect.field(n, 'l') ?? 0 : Float)
          }
      ];
      if (addChart(diff, notes, tempo)) used++;
    }
    if (used > 0 && !songs.contains(id)) songs.push(id);
    return used;
  }

  /** Learn from one difficulty's notes (`d` 0-3 = player, 4-7 = opponent). False if the tier is unknown. */
  public function addChart(difficulty:String, notes:Array<{t:Float, d:Int, l:Float}>, tempo:TempoMap):Bool
  {
    var tier = tierOf(difficulty);
    if (tier == null) return false;
    var a = acc.get(tier);
    a.charts++;
    for (side in 0...2)
    {
      var mine = [for (n in notes) if (Std.int(n.d / 4) % 2 == side) n];
      if (mine.length == 0) continue;
      mine.sort((x, y) -> x.t < y.t ? -1 : (x.t > y.t ? 1 : 0));
      // group into onsets (same beat within 1/48)
      var onsets:Array<{beat:Float, lanes:Array<Int>}> = [];
      var measures = new Map<Int, Bool>();
      for (n in mine)
      {
        var b = tempo.msToBeat(n.t);
        var last = onsets.length > 0 ? onsets[onsets.length - 1] : null;
        if (last != null && Math.abs(b - last.beat) < 1 / 48)
        {
          if (!last.lanes.contains(n.d % 4)) last.lanes.push(n.d % 4);
        }
        else
          onsets.push({beat: b, lanes: [n.d % 4]});
        measures.set(Math.floor(b / 4), true);
        a.notes++;
        a.subdiv[subdivClass(b)]++;
        if (n.l > 0)
        {
          a.holds++;
          a.holdLens.push(tempo.msToBeat(n.t + n.l) - b);
        }
      }
      var m = 0;
      for (_ in measures) m++;
      a.activeBeats += m * 4;
      var prevLane = -1, prevDir = 0, run = 1;
      for (i in 0...onsets.length)
      {
        var o = onsets[i];
        a.onsets++;
        if (o.lanes.length > 1) a.chords++;
        if (i > 0)
        {
          var gap = o.beat - onsets[i - 1].beat;
          a.gaps.push(gap);
          if (gap <= 0.26) run++;
          else
          {
            if (run >= 3) a.runs.push(run);
            run = 1;
          }
        }
        if (o.lanes.length == 1)
        {
          var lane = o.lanes[0];
          if (prevLane >= 0)
          {
            a.singles++;
            if (lane == prevLane) a.jacks++;
            else
            {
              var d = Std.int(Math.abs(lane - prevLane));
              a.moves[d - 1]++;
              var dir = lane > prevLane ? 1 : -1;
              if (prevDir != 0)
              {
                a.dirMoves++;
                if (dir != prevDir) a.turns++;
              }
              prevDir = dir;
            }
          }
          prevLane = lane;
        }
        else
          prevLane = -1;
      }
      if (run >= 3) a.runs.push(run);
    }
    return true;
  }

  static function pct(list:Array<Float>, p:Float, fallback:Float):Float
  {
    if (list.length == 0) return fallback;
    var s = list.copy();
    s.sort((x, y) -> x < y ? -1 : (x > y ? 1 : 0));
    return s[Std.int(Math.min(s.length - 1, Math.max(0, Math.floor(p * (s.length - 1)))))];
  }

  static inline function ratio(a:Float, b:Float, fallback:Float):Float
    return b > 0 ? a / b : fallback;

  /** The learned profile; tiers with too little data fall back to the built-in values. */
  public function profile():StyleProfile
  {
    var base = builtin();
    var tiers = new Map<String, TierStyle>();
    var charts = 0;
    for (t in TIERS)
    {
      var a = acc.get(t);
      charts += a.charts;
      if (a.notes < 200)
      {
        tiers.set(t, base.tiers.get(t));
        continue;
      }
      var mv = a.moves[0] + a.moves[1] + a.moves[2];
      tiers.set(t, {
        charts: a.charts,
        notes: a.notes,
        notesPerBeat: ratio(a.notes, a.activeBeats, 1),
        subdiv: [for (c in a.subdiv) c / a.notes],
        minGapBeats: pct(a.gaps, 0.05, 0.5),
        fastShare: ratio([for (g in a.gaps) if (g <= 0.26) 1].length, a.gaps.length, 0.1),
        chordRate: ratio(a.chords, a.onsets, 0),
        holdRate: ratio(a.holds, a.notes, 0.1),
        holdBeats: pct(a.holdLens, 0.5, 1),
        jackRate: ratio(a.jacks, a.singles, 0.1),
        moves: [for (c in a.moves) ratio(c, mv, 1 / 3)],
        reversalRate: ratio(a.turns, a.dirMoves, 0.5),
        streamLen: pct(a.runs, 0.5, 4)
      });
    }
    return {source: charts > 0 ? '${songs.length} songs, $charts charts' : 'built-in', tiers: tiers};
  }

  /** Defaults (used when no charts are available), in line with what the learner measures on FNF's charts. */
  public static function builtin():StyleProfile
  {
    function tier(npb:Float, sub:Array<Float>, gap:Float, fast:Float, chord:Float, hold:Float, jack:Float, mv:Array<Float>, rev:Float, stream:Float):TierStyle
      return {charts: 0, notes: 0, notesPerBeat: npb, subdiv: sub, minGapBeats: gap, fastShare: fast, chordRate: chord, holdRate: hold, holdBeats: 1, jackRate: jack, moves: mv, reversalRate: rev, streamLen: stream};
    return {
      source: 'built-in',
      tiers: [
        'easy' => tier(1.2, [0.57, 0.33, 0.08, 0, 0.02], 0.25, 0.1, 0, 0.18, 0.1, [0.55, 0.3, 0.15], 0.55, 3),
        'normal' => tier(1.45, [0.49, 0.37, 0.12, 0, 0.02], 0.25, 0.17, 0.02, 0.16, 0.12, [0.5, 0.32, 0.18], 0.55, 3),
        'hard' => tier(1.7, [0.44, 0.36, 0.17, 0.01, 0.02], 0.25, 0.32, 0.05, 0.15, 0.14, [0.45, 0.33, 0.22], 0.55, 4),
        'expert' => tier(1.9, [0.41, 0.33, 0.23, 0.01, 0.02], 0.25, 0.46, 0.08, 0.14, 0.15, [0.42, 0.33, 0.25], 0.55, 6)
      ]
    };
  }

  public static function describe(t:TierStyle):String
  {
    inline function r(v:Float, d = 100) return Math.round(v * d) / d;
    return '${r(t.notesPerBeat)} notes/beat, 1/4 ${r(t.subdiv[0])} 1/8 ${r(t.subdiv[1])} 1/16 ${r(t.subdiv[2])} trip ${r(t.subdiv[3])}, '
      + 'min gap ${r(t.minGapBeats)} b, fast ${r(t.fastShare)}, chords ${r(t.chordRate)}, holds ${r(t.holdRate)} (${r(t.holdBeats)} b), jacks ${r(t.jackRate)}, '
      + 'moves ${[for (m in t.moves) r(m)]}, zig-zag ${r(t.reversalRate)}, streams ${r(t.streamLen)}';
  }
}
