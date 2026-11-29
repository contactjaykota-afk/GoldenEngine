package golden.charting;

import golden.charting.ChartStyle;
import golden.charting.MidiAnalysis;
import golden.charting.MidiImport.ImportedNote;

enum abstract SideMode(String) to String from String
{
  /** One melody shared by both characters: phrases alternate opponent / player (FNF call and response). */
  var Alternate = 'alternate';

  /** Only the player sings these tracks. */
  var PlayerOnly = 'player';

  /** Only the opponent sings these tracks. */
  var OpponentOnly = 'opponent';
}

typedef GeneratorOptions =
{
  var seed:Int;
  var holds:Bool;
  var chords:Bool;

  /** Alternate mode: which side sings the first phrase. */
  var opponentFirst:Bool;

  /** Milliseconds added to every note. */
  var offsetMs:Float;
}

/** FNF FocusCamera event: target 0 = player, 1 = opponent. */
typedef CameraCue =
{
  var time:Float;
  var target:Int;
}

typedef GeneratedChart =
{
  var notes:Array<ImportedNote>;
  var holds:Int;
  var chords:Int;
}

/**
 * Golden Engine — the "Golden Charter": turns a MIDI analysis into a playable FNF chart for one difficulty,
 * shaped by the style learned from real FNF charts (ChartStyle). Not a note dump:
 *
 * - Rhythm: only onsets the music actually has; each measure gets a note budget from the difficulty's learned
 *   density x the measure's intensity (quiet parts get fewer notes, silence gets none). The most salient onsets
 *   (accents, downbeats, long notes, chords) win; subdivisions the difficulty rarely uses are left out, and fast
 *   gaps (1/4 beat or less) are kept to the learned share for the difficulty.
 * - Lanes: follow the melody's contour (higher pitch -> further right), with step sizes, zig-zags and jacks in the
 *   learned proportions; fast runs avoid jacks. Repeated music repeats its pattern (mirrored on some repeats
 *   in Hard / Expert); new music gets a new pattern.
 * - Holds: on long notes, never running into the next note. Chords: only on accented multi-note onsets, at the
 *   learned rate, never in fast runs.
 * - Deterministic for a given seed ("Regenerate" picks a new seed).
 */
class ChartGenerator
{
  var a:MidiAnalysis;
  var style:TierStyle;
  var tier:String;
  var opts:GeneratorOptions;
  var rng:Int;

  function new(a:MidiAnalysis, style:TierStyle, tier:String, opts:GeneratorOptions)
  {
    this.a = a;
    this.style = style;
    this.tier = tier;
    this.opts = opts;
    rng = (opts.seed * 7919 + ChartStyle.TIERS.indexOf(tier) * 104729 + 12345) & 0x7FFFFFFF;
    if (rng == 0) rng = 1;
  }

  /** Deterministic pseudo-random 0..1 (xorshift). */
  function rand():Float
  {
    rng ^= rng << 13;
    rng ^= rng >>> 17;
    rng ^= rng << 5;
    rng &= 0x7FFFFFFF;
    return (rng % 100000) / 100000;
  }

  /** Which side sings each phrase (0 player, 1 opponent) for the given mode. */
  public static function phraseSides(a:MidiAnalysis, mode:SideMode, opponentFirst:Bool):Array<Int>
  {
    return [
      for (p in a.phrases)
        switch (mode)
        {
          case PlayerOnly: 0;
          case OpponentOnly: 1;
          default: (p.index % 2 == 0) == opponentFirst ? 1 : 0;
        }
    ];
  }

  /** Camera cues at every phrase where the singer changes. */
  public static function cameraCues(a:MidiAnalysis, sides:Array<Int>, offsetMs:Float):Array<CameraCue>
  {
    var out:Array<CameraCue> = [];
    var last = -1;
    for (p in a.phrases)
    {
      var s = sides[p.index];
      if (s == last) continue;
      last = s;
      var m = a.measures[p.firstMeasure];
      out.push({time: Math.max(0, a.beatToMs(m.startBeat) + offsetMs), target: s});
    }
    return out;
  }

  public static function generate(a:MidiAnalysis, sides:Array<Int>, style:TierStyle, tier:String, opts:GeneratorOptions):GeneratedChart
    return new ChartGenerator(a, style, tier, opts).run(sides);

  function run(sides:Array<Int>):GeneratedChart
  {
    var picked = select(sides);
    var out:Array<ImportedNote> = [];
    var holds = 0, chords = 0;
    for (side in 0...2)
    {
      var mine = [for (p in picked) if (p.side == side) p];
      var r = assignLanes(mine);
      holds += r.holds;
      chords += r.chords;
      for (n in r.notes)
        out.push(n);
    }
    out.sort((x, y) -> x.time != y.time ? (x.time < y.time ? -1 : 1) : x.data - y.data);
    return {notes: out, holds: holds, chords: chords};
  }

  // ---- rhythm: which onsets become notes ----

  function allowedSubdiv(c:Int):Bool
  {
    if (c <= 1) return true; // quarters and 8ths: every difficulty
    var share = style.subdiv[c];
    return share >= (c == 2 ? 0.06 : 0.02);
  }

  function select(sides:Array<Int>):Array<{o:Onset, side:Int}>
  {
    var bySide:Array<Array<Float>> = [[], []];
    var fast = [0, 0], gaps = [0, 0];
    var result:Array<{o:Onset, side:Int}> = [];
    var perMeasure:Array<Array<Onset>> = [for (_ in a.measures) []];
    for (o in a.onsets)
      perMeasure[o.measure].push(o);
    for (m in a.measures)
    {
      if (m.phrase < 0) continue;
      var list = perMeasure[m.index];
      if (list.length == 0) continue;
      var side = sides[m.phrase];
      var scale = 0.45 + 0.85 * m.intensity;
      var budget = Math.max(1, Math.round(style.notesPerBeat * m.beats * scale));
      var cands = list.copy();
      cands.sort((x, y) -> x.salience > y.salience ? -1 : (x.salience < y.salience ? 1 : (x.beat < y.beat ? -1 : 1)));
      var taken = 0;
      var accepted = bySide[side];
      for (o in cands)
      {
        if (taken >= budget) break;
        if (!allowedSubdiv(o.subdiv)) continue;
        // nearest accepted neighbours on this side
        var prev = -1e9, next = 1e9;
        for (b in accepted)
        {
          if (b <= o.beat && b > prev) prev = b;
          if (b > o.beat && b < next) next = b;
        }
        var gp = o.beat - prev, gn = next - o.beat;
        var g = Math.min(gp, gn);
        if (g < 0.24) continue; // never faster than 1/16 (unreadable in FNF)
        if (g < 0.26)
        {
          // a fast gap: only within the learned share for this difficulty
          if (fast[side] + 1 > style.fastShare * (gaps[side] + 1) + 1) continue;
          fast[side]++;
        }
        gaps[side]++;
        accepted.push(o.beat);
        result.push({o: o, side: side});
        taken++;
      }
    }
    result.sort((x, y) -> x.o.beat < y.o.beat ? -1 : (x.o.beat > y.o.beat ? 1 : 0));
    return result;
  }

  // ---- lanes, holds, chords ----

  function sampleDistance(leap:Int):Int
  {
    // bigger melodic leaps prefer bigger lane jumps; otherwise follow the learned move shares
    var w = [style.moves[0], style.moves[1], style.moves[2]];
    if (leap >= 7) w = [w[0] * 0.4, w[1] * 1.2, w[2] * 1.8];
    else if (leap <= 2) w = [w[0] * 1.6, w[1] * 0.8, w[2] * 0.4];
    var total = w[0] + w[1] + w[2];
    var r = rand() * total;
    return r < w[0] ? 1 : (r < w[0] + w[1] ? 2 : 3);
  }

  function chordEligible(list:Array<{o:Onset, side:Int}>, i:Int):Bool
  {
    var o = list[i].o;
    var prev = i > 0 ? list[i - 1].o.beat : -1e9;
    var next = i + 1 < list.length ? list[i + 1].o.beat : 1e9;
    return o.keys.length >= 2 && o.salience >= a.accentLevel && o.beat - prev >= 0.5 && next - o.beat >= 0.5;
  }

  function assignLanes(list:Array<{o:Onset, side:Int}>):{notes:Array<ImportedNote>, holds:Int, chords:Int}
  {
    var notes:Array<ImportedNote> = [];
    var holds = 0, chords = 0;
    var lane = -1, dir = 1, prevTop = -1;
    var range = Math.max(1, a.highKey - a.lowKey + 1);
    var patterns = new Map<Int, Array<Int>>(); // measure -> lanes used (for repeats)
    var repeatCount = new Map<Int, Int>();
    var lanesThisMeasure:Array<Int> = [];
    var curMeasure = -1;
    var reuse:Null<Array<Int>> = null;
    var reuseMirror = false;
    var reuseIdx = 0;
    var holdRelease = (tier == 'easy' || tier == 'normal') ? 0.5 : 0.25;
    // chords: hit the learned share of onsets, spread over the accented multi-note onsets that can take one
    var eligible = 0;
    for (i in 0...list.length)
      if (chordEligible(list, i)) eligible++;
    var chordChance = eligible == 0 ? 0 : Math.min(0.9, style.chordRate * list.length / eligible);
    // holds: the longest notes first, up to about twice the learned hold share (FNF holds ~10-15% of notes)
    var minHold = tier == 'easy' ? 1.0 : 0.75;
    var longOnes = [for (x in list) if (x.o.durBeats >= minHold) x.o.durBeats];
    longOnes.sort((p, q) -> p > q ? -1 : (p < q ? 1 : 0));
    var holdCap = Std.int(Math.ceil(list.length * Math.min(0.5, style.holdRate * 2)));
    var holdMinBeats = longOnes.length == 0 ? 1e9 : (longOnes.length <= holdCap ? minHold : Math.max(minHold, longOnes[holdCap - 1]));

    for (i in 0...list.length)
    {
      var o = list[i].o;
      var base = list[i].side == 0 ? 0 : 4;
      if (o.measure != curMeasure)
      {
        if (curMeasure >= 0 && !patterns.exists(curMeasure)) patterns.set(curMeasure, lanesThisMeasure);
        curMeasure = o.measure;
        lanesThisMeasure = [];
        reuse = null;
        var m = a.measures[o.measure];
        if (m.repeatOf >= 0 && patterns.exists(m.repeatOf))
        {
          var n = (repeatCount.get(m.repeatOf) ?? 0) + 1;
          repeatCount.set(m.repeatOf, n);
          reuse = patterns.get(m.repeatOf);
          reuseMirror = (tier == 'hard' || tier == 'expert') && n % 2 == 0;
          reuseIdx = 0;
        }
      }
      var prevBeat = i > 0 ? list[i - 1].o.beat : -1e9;
      var nextBeat = i + 1 < list.length ? list[i + 1].o.beat : 1e9;
      var gapPrev = o.beat - prevBeat;

      var newLane:Int;
      if (reuse != null && reuseIdx < reuse.length)
      {
        newLane = reuse[reuseIdx++];
        if (reuseMirror) newLane = 3 - newLane;
      }
      else if (lane < 0 || gapPrev > 4)
      {
        // phrase start: lane from where the pitch sits in the song's range
        newLane = Std.int(Math.min(3, Math.floor((o.top - a.lowKey) / (range / 4))));
      }
      else
      {
        var delta = o.top - prevTop;
        if (delta == 0 && gapPrev >= 0.5 && rand() < style.jackRate * 2.5) newLane = lane;
        else
        {
          if (delta > 0) dir = 1;
          else if (delta < 0) dir = -1;
          else if (rand() < style.reversalRate) dir = -dir;
          var dist = sampleDistance(Std.int(Math.abs(delta)));
          newLane = lane + dir * dist;
          if (newLane < 0 || newLane > 3)
          {
            dir = -dir;
            newLane = lane + dir * dist;
            if (newLane < 0 || newLane > 3) newLane = lane + dir; // fits for any lane
          }
        }
      }
      if (newLane < 0) newLane = 0;
      if (newLane > 3) newLane = 3;
      if (newLane == lane && gapPrev < 0.5) newLane = lane == 3 ? 2 : lane + 1; // no fast jacks
      lane = newLane;
      prevTop = o.top;
      lanesThisMeasure.push(lane);

      // hold: long note, released before the next note on this side
      var len = 0.0;
      if (opts.holds && style.holdRate > 0.01)
      {
        var room = nextBeat - o.beat - holdRelease;
        if (o.durBeats >= holdMinBeats && room >= 0.5 && holds < holdCap)
        {
          var beats = Math.floor(Math.min(o.durBeats, room) * 4) / 4;
          if (beats >= 0.5) len = a.beatToMs(o.beat + beats) - a.beatToMs(o.beat);
        }
      }
      if (len > 0) holds++;
      var t = Math.round((o.ms + opts.offsetMs) * 1000) / 1000;
      notes.push({time: t, data: base + lane, length: Math.round(len * 1000) / 1000});

      // chord: an accented multi-note onset with room around it
      if (opts.chords && chordEligible(list, i) && rand() < chordChance)
      {
        var other = 3 - lane;
        if (other == lane) other = (lane + 2) % 4;
        notes.push({time: t, data: base + other, length: 0});
        chords++;
      }
    }
    return {notes: notes, holds: holds, chords: chords};
  }
}
