package golden.charting;

import golden.charting.MidiFile;

/** One musical event: every selected note starting at (nearly) the same time. */
typedef Onset =
{
  var tick:Int;
  var beat:Float; // quarter notes from the start (MIDI ticks / ticks per quarter)
  var ms:Float;
  var keys:Array<Int>;
  var top:Int; // highest key (the melody line)
  var durBeats:Float; // longest note in the onset
  var velocity:Float; // 0..1, loudest note
  var subdiv:Int; // ChartStyle.subdivClass
  var measure:Int;
  var salience:Float; // how much this onset "deserves" a note (accent, metre, length, chord size)
}

typedef MeasureInfo =
{
  var index:Int;
  var startBeat:Float;
  var beats:Float;
  var onsets:Int;
  var intensity:Float; // 0 (silent) .. 1 (busiest / loudest part of the song)
  var rhythmKey:String; // rhythm + melodic contour, to find repeats
  var repeatOf:Int; // earlier measure with the same rhythm and contour, or -1
  var phrase:Int;
}

typedef PhraseInfo =
{
  var index:Int;
  var firstMeasure:Int;
  var lastMeasure:Int;
  var intensity:Float;
}

/**
 * Golden Engine — musical analysis of MIDI tracks for the chart generator.
 *
 * Finds onsets (with beat position, subdivision, length, accent), measures from the time signatures,
 * how intense each measure is (density x loudness, smoothed), repeated measures (same rhythm and melodic
 * contour), and musical phrases (split at rests, at most 4 measures). Beats come straight from MIDI ticks,
 * so tempo changes never shift the grid; milliseconds come from the MIDI tempo map.
 */
class MidiAnalysis
{
  public var midi(default, null):MidiFile;
  public var onsets(default, null):Array<Onset> = [];
  public var measures(default, null):Array<MeasureInfo> = [];
  public var phrases(default, null):Array<PhraseInfo> = [];
  public var lowKey(default, null):Int = 127;
  public var highKey(default, null):Int = 0;

  /** Salience above which an onset is an accent (top ~15%). */
  public var accentLevel(default, null):Float = 1;

  function new(midi:MidiFile)
  {
    this.midi = midi;
  }

  public function beatToMs(beat:Float):Float
    return midi.tickToMs(Math.round(beat * midi.ticksPerQuarter));

  public static function analyze(midi:MidiFile, trackIndexes:Array<Int>):MidiAnalysis
  {
    var a = new MidiAnalysis(midi);
    var ppq = midi.ticksPerQuarter;
    var notes:Array<MidiNote> = [];
    for (i in trackIndexes)
      if (i >= 0 && i < midi.tracks.length) for (n in midi.tracks[i].notes)
        notes.push(n);
    notes.sort((x, y) -> x.tick - y.tick);
    if (notes.length == 0) return a;

    // 1. onsets: notes within 1/24 beat of each other start together (human / unquantized MIDI)
    var window = Std.int(Math.max(1, ppq / 24));
    var maxVel = 1;
    for (n in notes)
      if (n.velocity > maxVel) maxVel = n.velocity;
    for (n in notes)
    {
      var last = a.onsets.length > 0 ? a.onsets[a.onsets.length - 1] : null;
      var d = n.durationTicks / ppq;
      if (last != null && n.tick - last.tick <= window)
      {
        if (!last.keys.contains(n.key)) last.keys.push(n.key);
        if (n.key > last.top) last.top = n.key;
        if (d > last.durBeats) last.durBeats = d;
        last.velocity = Math.max(last.velocity, n.velocity / maxVel);
        continue;
      }
      // snap the onset to the nearest 1/24 beat (charts live on a grid)
      var beat = Math.round(n.tick / ppq * 24) / 24;
      a.onsets.push({
        tick: n.tick,
        beat: beat,
        ms: midi.tickToMs(Math.round(beat * ppq)),
        keys: [n.key],
        top: n.key,
        durBeats: d,
        velocity: n.velocity / maxVel,
        subdiv: ChartStyle.subdivClass(beat),
        measure: 0,
        salience: 0
      });
      if (n.key < a.lowKey) a.lowKey = n.key;
      if (n.key > a.highKey) a.highKey = n.key;
    }

    // 2. measures from the time signatures (in beats)
    var sigs = midi.timeSignatures.copy();
    sigs.sort((x, y) -> x.tick - y.tick);
    var lastBeat = a.onsets[a.onsets.length - 1].beat + a.onsets[a.onsets.length - 1].durBeats;
    var beat = 0.0, si = 0, num = 4, den = 4, idx = 0;
    while (beat <= lastBeat + 0.001)
    {
      while (si < sigs.length && sigs[si].tick / ppq <= beat + 0.001)
      {
        num = sigs[si].numerator;
        den = sigs[si].denominator;
        si++;
      }
      var len = num * 4 / den;
      if (len <= 0) len = 4;
      a.measures.push({index: idx++, startBeat: beat, beats: len, onsets: 0, intensity: 0, rhythmKey: '', repeatOf: -1, phrase: 0});
      beat += len;
    }
    var mi = 0;
    for (o in a.onsets)
    {
      while (mi + 1 < a.measures.length && a.measures[mi + 1].startBeat <= o.beat + 0.001) mi++;
      o.measure = mi;
      a.measures[mi].onsets++;
    }

    // 3. salience: accent, metre, length, chord size, melodic leap
    var prevTop = -1;
    for (o in a.onsets)
    {
      var m = a.measures[o.measure];
      var inMeasure = o.beat - m.startBeat;
      var metre = Math.abs(inMeasure) < 0.01 ? 1.0 : switch (o.subdiv)
      {
        case 0: 0.65;
        case 1: 0.4;
        case 2: 0.22;
        case 3: 0.25;
        default: 0.1;
      }
      var leap = prevTop < 0 ? 0 : Math.min(1, Math.abs(o.top - prevTop) / 7);
      o.salience = o.velocity * 0.9 + metre + Math.min(2, o.durBeats) * 0.25 + Math.min(2, o.keys.length - 1) * 0.15 + leap * 0.2;
      prevTop = o.top;
    }
    var sal = [for (o in a.onsets) o.salience];
    sal.sort((x, y) -> x < y ? -1 : (x > y ? 1 : 0));
    a.accentLevel = sal[Std.int(Math.floor(0.85 * (sal.length - 1)))];

    // 4. intensity: density x loudness per measure, normalised, smoothed
    var raw = [for (m in a.measures) 0.0];
    for (o in a.onsets)
      raw[o.measure] += 0.5 + o.velocity;
    for (i in 0...raw.length)
      raw[i] /= a.measures[i].beats;
    var sorted = raw.copy();
    sorted.sort((x, y) -> x < y ? -1 : (x > y ? 1 : 0));
    var ref = Math.max(0.0001, sorted[Std.int(Math.floor(0.9 * (sorted.length - 1)))]);
    for (i in 0...a.measures.length)
    {
      var prev = i > 0 ? raw[i - 1] : raw[i];
      var next = i + 1 < raw.length ? raw[i + 1] : raw[i];
      var v = raw[i] == 0 ? 0 : (prev * 0.2 + raw[i] * 0.6 + next * 0.2) / ref;
      a.measures[i].intensity = Math.min(1, v);
    }

    // 5. repeats: same rhythm (positions in 24ths) and contour (up / down / same)
    var keyOf = new Map<String, Int>();
    var perMeasure:Array<Array<Onset>> = [for (_ in a.measures) []];
    for (o in a.onsets)
      perMeasure[o.measure].push(o);
    for (m in a.measures)
    {
      var parts:Array<String> = [];
      var last = -1; // contour within the measure only, so a repeat matches wherever it comes from
      for (o in perMeasure[m.index])
      {
        var c = last < 0 ? '' : (o.top > last ? '+' : (o.top < last ? '-' : '='));
        parts.push(Math.round((o.beat - m.startBeat) * 24) + c + (o.keys.length > 1 ? 'c' : ''));
        last = o.top;
      }
      m.rhythmKey = parts.join(',');
      if (parts.length > 0)
      {
        if (keyOf.exists(m.rhythmKey)) m.repeatOf = keyOf.get(m.rhythmKey);
        else
          keyOf.set(m.rhythmKey, m.index);
      }
    }

    // 6. phrases: break at rests (empty measure or 2+ beats of silence), at most 4 measures
    var p:Null<PhraseInfo> = null;
    var prevEnd = 0.0;
    for (m in a.measures)
    {
      var list = perMeasure[m.index];
      if (list.length == 0)
      {
        if (p != null) p = null; // a rest ends the phrase
        m.phrase = -1;
        continue;
      }
      var gapBefore = list[0].beat - prevEnd;
      if (p == null || gapBefore >= 2 || m.index - p.firstMeasure >= 4)
      {
        p = {index: a.phrases.length, firstMeasure: m.index, lastMeasure: m.index, intensity: 0};
        a.phrases.push(p);
      }
      p.lastMeasure = m.index;
      m.phrase = p.index;
      var lo = list[list.length - 1];
      prevEnd = lo.beat + lo.durBeats;
    }
    for (ph in a.phrases)
    {
      var s = 0.0;
      for (i in ph.firstMeasure...ph.lastMeasure + 1)
        s += a.measures[i].intensity;
      ph.intensity = s / (ph.lastMeasure - ph.firstMeasure + 1);
    }
    return a;
  }

  /** One-line description for the import dialog and the log. */
  public function summary():String
  {
    if (onsets.length == 0) return 'no notes in the chosen tracks';
    var quiet = 0, loud = 0, rep = 0;
    for (m in measures)
    {
      if (m.onsets == 0 || m.intensity < 0.35) quiet++;
      else if (m.intensity > 0.75) loud++;
      if (m.repeatOf >= 0) rep++;
    }
    var subs = [0, 0, 0, 0, 0];
    for (o in onsets)
      subs[o.subdiv]++;
    var names = ['1/4', '1/8', '1/16', 'triplets', 'finer'];
    var used = [for (i in 0...5) if (subs[i] > onsets.length * 0.03) names[i]];
    return '${onsets.length} onsets, ${measures.length} measures, ${phrases.length} phrases, $rep repeated measures, '
      + '$quiet quiet / $loud intense measures; rhythm: ${used.join(" ")}';
  }
}
