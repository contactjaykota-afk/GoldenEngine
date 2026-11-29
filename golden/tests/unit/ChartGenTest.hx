import golden.charting.ChartGenerator;
import golden.charting.ChartStyle;
import golden.charting.MidiAnalysis;
import golden.charting.MidiFile;
import golden.charting.MidiImport.ImportedNote;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;

/**
 * Unit tests for the Golden Charter (MIDI analysis + chart style learning + chart generation).
 * MIDI files are built byte by byte, so the music is known exactly. If the base game charts are present
 * (assets/preload/data/songs), the style is learned from them and checked too.
 * Run: golden/tests/unit/run-unit-tests.sh
 */
class ChartGenTest
{
  static var pass = 0;
  static var fail = 0;

  static function check(name:String, ok:Bool, ?detail:String)
  {
    if (ok)
    {
      pass++;
      Sys.println('PASS  $name');
    }
    else
    {
      fail++;
      Sys.println('FAIL  $name ${detail ?? ""}');
    }
  }

  // ---- tiny MIDI writer: notes as [beat, lengthBeats, key, velocity] ----

  static function vlq(b:BytesBuffer, v:Int)
  {
    var stack = [v & 0x7F];
    v >>= 7;
    while (v > 0)
    {
      stack.unshift((v & 0x7F) | 0x80);
      v >>= 7;
    }
    for (x in stack)
      b.addByte(x);
  }

  static function trackBytes(events:Array<{tick:Int, data:Array<Int>}>):Bytes
  {
    events.sort((x, y) -> x.tick != y.tick ? x.tick - y.tick : (x.data[0] & 0xF0) - (y.data[0] & 0xF0)); // note-offs (0x80) first
    var b = new BytesBuffer();
    var now = 0;
    for (e in events)
    {
      vlq(b, e.tick - now);
      now = e.tick;
      for (x in e.data)
        b.addByte(x);
    }
    vlq(b, 0);
    b.addByte(0xFF);
    b.addByte(0x2F);
    b.addByte(0);
    return b.getBytes();
  }

  /** bpms: [[beat, bpm]], sigs: [[beat, num]] (x/4), notes: [[beat, len, key, vel]] */
  static function makeMidi(bpms:Array<Array<Float>>, sigs:Array<Array<Int>>, notes:Array<Array<Float>>):MidiFile
  {
    var ppq = 480;
    var cond:Array<{tick:Int, data:Array<Int>}> = [];
    for (t in bpms)
    {
      var us = Math.round(60000000 / t[1]);
      cond.push({tick: Math.round(t[0] * ppq), data: [0xFF, 0x51, 3, (us >> 16) & 0xFF, (us >> 8) & 0xFF, us & 0xFF]});
    }
    for (s in sigs)
      cond.push({tick: s[0] * ppq, data: [0xFF, 0x58, 4, s[1], 2, 24, 8]});
    var lead:Array<{tick:Int, data:Array<Int>}> = [];
    for (n in notes)
    {
      var on = Math.round(n[0] * ppq), off = Math.round((n[0] + n[1]) * ppq);
      lead.push({tick: on, data: [0x90, Std.int(n[2]), Std.int(n[3])]});
      lead.push({tick: off, data: [0x80, Std.int(n[2]), 0]});
    }
    var tracks = [trackBytes(cond), trackBytes(lead)];
    var b = new BytesBuffer();
    b.addString('MThd');
    for (x in [0, 0, 0, 6, 0, 1, 0, tracks.length, (ppq >> 8) & 0xFF, ppq & 0xFF])
      b.addByte(x);
    for (t in tracks)
    {
      b.addString('MTrk');
      for (x in [(t.length >> 24) & 0xFF, (t.length >> 16) & 0xFF, (t.length >> 8) & 0xFF, t.length & 0xFF])
        b.addByte(x);
      b.add(t);
    }
    return MidiFile.parse(b.getBytes());
  }

  /** A 24-measure "song": verse A (8th notes) x2, rest, busy chorus with 16ths, chords and long notes x2, outro. */
  static function song():Array<Array<Float>>
  {
    var n:Array<Array<Float>> = [];
    var verse = [60, 62, 64, 62, 60, 67, 65, 64];
    for (rep in 0...4) // measures 0-3: the same 1-measure riff 4 times (repeats)
      for (i in 0...8)
        n.push([rep * 4 + i * 0.5, 0.4, verse[i], 80]);
    for (m in 4...6) // measures 4-5: varied 8ths, quieter
      for (i in 0...8)
        n.push([m * 4 + i * 0.5, 0.4, 60 + ((i * 5 + m) % 9), 50]);
    // measure 6-7: silence
    for (m in 8...16) // chorus: 16ths runs, accents with chords, held notes at the end of each 2 measures
    {
      var base = m * 4;
      if (m % 2 == 1)
      {
        for (i in 0...8)
          n.push([base + i * 0.25, 0.2, 64 + (i % 4) * 2, 110]);
        n.push([base + 2, 2, 72, 127]); // long note: hold
      }
      else
      {
        n.push([base, 0.9, 72, 127]);
        n.push([base, 0.9, 64, 120]); // chord on the downbeat
        for (i in 2...16)
          n.push([base + i * 0.25, 0.2, 60 + (i * 3 % 12), 105]);
      }
    }
    for (m in 16...24) // outro: half-notes, triplets in 22-23
      for (i in 0...2)
        n.push([m * 4 + i * 2, m >= 22 ? 0.3 : 1.8, 60 + i * 4, 70]);
    for (i in 0...6)
      n.push([22 * 4 + 2 + i / 3, 0.3, 67, 90]);
    return n;
  }

  static function sideNotes(notes:Array<ImportedNote>, side:Int)
    return [for (x in notes) if (Std.int(x.data / 4) == side) x];

  static function main()
  {
    var midi = makeMidi([[0, 120]], [[0, 4]], song());
    var a = MidiAnalysis.analyze(midi, [1]);
    Sys.println('analysis: ' + a.summary());

    // ---- analysis ----
    check('measures cover the song (24)', a.measures.length == 24, '${a.measures.length}');
    check('silent measures 6-7 have intensity 0', a.measures[6].intensity == 0 && a.measures[7].intensity == 0);
    check('chorus is more intense than the quiet verse', a.measures[9].intensity > a.measures[4].intensity);
    check('repeated riff found (measures 1-3 repeat measure 0)', a.measures[1].repeatOf == 0 && a.measures[3].repeatOf == 0);
    check('different music is not a repeat (measure 4)', a.measures[4].repeatOf == -1);
    check('phrase breaks at the rest (measure 8 starts a phrase)', a.measures[8].phrase >= 0 && a.measures[7].phrase == -1
      && a.phrases[a.measures[8].phrase].firstMeasure == 8);
    check('phrases are at most 4 measures', Lambda.foreach(a.phrases, p -> p.lastMeasure - p.firstMeasure < 4));
    check('chord onset detected (2 keys at beat 32)', Lambda.exists(a.onsets, o -> o.beat == 32 && o.keys.length == 2));
    check('16ths classified', Lambda.exists(a.onsets, o -> o.subdiv == 2));
    check('triplets classified', Lambda.exists(a.onsets, o -> o.subdiv == 3));

    // ---- style learned from real FNF charts (when available) ----
    var profile = ChartStyle.builtin();
    var songsDir = 'assets/preload/data/songs';
    if (sys.FileSystem.exists(songsDir))
    {
      var learner = new ChartStyle();
      for (id in sys.FileSystem.readDirectory(songsDir))
      {
        var dir = '$songsDir/$id';
        if (!sys.FileSystem.isDirectory(dir)) continue;
        for (f in sys.FileSystem.readDirectory(dir))
        {
          var at = f.indexOf('-chart');
          if (at < 0) continue;
          var meta = '$dir/$id-metadata${f.substring(at + 6)}';
          if (sys.FileSystem.exists(meta)) learner.addSongJson(id, sys.io.File.getContent('$dir/$f'), sys.io.File.getContent(meta));
        }
      }
      profile = learner.profile();
      Sys.println('learned from ' + profile.source);
      for (t in ChartStyle.TIERS)
        Sys.println('  $t: ' + ChartStyle.describe(profile.tiers.get(t)));
      var t = [for (x in ChartStyle.TIERS) profile.tiers.get(x)];
      check('learned from FNF charts', t[0].charts > 0 && t[2].charts > 0, profile.source);
      check('learned density rises easy < normal < hard < expert', t[0].notesPerBeat < t[1].notesPerBeat && t[1].notesPerBeat < t[2].notesPerBeat
        && t[2].notesPerBeat < t[3].notesPerBeat);
      check('learned fast rhythm rises with difficulty', t[0].fastShare < t[1].fastShare && t[1].fastShare < t[2].fastShare && t[2].fastShare < t[3].fastShare);
    }
    else
      Sys.println('(no FNF charts at $songsDir: built-in style)');

    // ---- generation ----
    var opts:GeneratorOptions = {seed: 1, holds: true, chords: true, opponentFirst: true, offsetMs: 0};
    var sides = ChartGenerator.phraseSides(a, Alternate, true);
    var charts = new Map<String, GeneratedChart>();
    for (t in ChartStyle.TIERS)
    {
      var c = ChartGenerator.generate(a, sides, profile.tiers.get(t), t, opts);
      charts.set(t, c);
      Sys.println('  generated $t: ${c.notes.length} notes, ${c.holds} holds, ${c.chords} chords');
    }
    var onsetMs = [for (o in a.onsets) Math.round(o.ms)];
    var beatOfMs = (ms:Float) -> ms / 500; // 120 BPM

    for (t in ChartStyle.TIERS)
    {
      var c = charts.get(t);
      check('$t: every note is on a real onset (no notes in silence)', Lambda.foreach(c.notes, n -> onsetMs.contains(Math.round(n.time))));
      check('$t: nothing in the silent measures 6-7', !Lambda.exists(c.notes, n -> beatOfMs(n.time) >= 24 && beatOfMs(n.time) < 32));
      var ok = true, fastJack = false, holdOverlap = false, stacked = false;
      for (side in 0...2)
      {
        var s = sideNotes(c.notes, side);
        for (i in 1...s.length)
        {
          if (s[i].time == s[i - 1].time && s[i].data == s[i - 1].data) stacked = true;
          if (s[i].data == s[i - 1].data && s[i].time - s[i - 1].time < 250 && s[i].time != s[i - 1].time) fastJack = true;
        }
        for (i in 0...s.length)
          if (s[i].length > 0) for (j in i + 1...s.length)
            if (s[j].time > s[i].time && s[j].time < s[i].time + s[i].length) holdOverlap = true;
      }
      check('$t: no stacked notes', !stacked);
      check('$t: no jacks faster than 1/2 beat', !fastJack);
      check('$t: holds end before the next note', !holdOverlap);
    }
    var counts = [for (t in ChartStyle.TIERS) charts.get(t).notes.length];
    check('note count rises easy < normal < hard < expert', counts[0] < counts[1] && counts[1] < counts[2] && counts[2] <= counts[3], '$counts');
    var fastIn = (t:String) -> {
      var n = 0;
      for (side in 0...2)
      {
        var s = sideNotes(charts.get(t).notes, side);
        for (i in 1...s.length)
          if (s[i].time - s[i - 1].time > 1 && s[i].time - s[i - 1].time <= 130) n++;
      }
      n;
    };
    check('Expert uses more 1/16 runs than Easy', fastIn('expert') > fastIn('easy'), 'easy ${fastIn("easy")} expert ${fastIn("expert")}');
    check('holds on long notes (Normal)', charts.get('normal').holds > 0);
    var hardChords = charts.get('hard').chords;
    check('chords on accents at the learned rate (Hard: some, not many)', hardChords > 0 && hardChords <= charts.get('hard').notes.length * 0.1, '$hardChords');
    check('no chords on Easy', charts.get('easy').chords == 0 || profile.tiers.get('easy').chordRate > 0.005);
    var both = sideNotes(charts.get('hard').notes, 0).length > 0 && sideNotes(charts.get('hard').notes, 1).length > 0;
    check('call and response: both sides sing', both);
    var firstSide = Std.int(charts.get('hard').notes[0].data / 4);
    check('opponent sings first', firstSide == 1);
    var cues = ChartGenerator.cameraCues(a, sides, 0);
    check('camera cues alternate', cues.length >= 2 && cues[0].target == 1 && cues[1].target == 0);

    // repeated riff -> same lane pattern (measure 0 vs measure 2 for the same side, Normal)
    var normal = charts.get('normal').notes;
    var lanesIn = (m:Int) -> [for (x in normal) if (beatOfMs(x.time) >= m * 4 && beatOfMs(x.time) < m * 4 + 4) x.data % 4];
    check('repeated music repeats its pattern', lanesIn(0).join(',') == lanesIn(1).join(',') || lanesIn(0).join(',') == lanesIn(2).join(','),
      '${lanesIn(0)} ${lanesIn(1)} ${lanesIn(2)}');

    // lanes use all four directions, and generation is deterministic per seed
    var used = new Map<Int, Bool>();
    for (x in charts.get('hard').notes)
      used.set(x.data % 4, true);
    check('all four lanes used', [for (k in used.keys()) k].length == 4);
    var again = ChartGenerator.generate(a, sides, profile.tiers.get('hard'), 'hard', opts);
    check('same seed -> same chart', again.notes.length == charts.get('hard').notes.length
      && Lambda.foreach([for (i in 0...again.notes.length) i], i -> again.notes[i].data == charts.get('hard').notes[i].data));
    var other = ChartGenerator.generate(a, sides, profile.tiers.get('hard'), 'hard', {seed: 99, holds: true, chords: true, opponentFirst: true, offsetMs: 0});
    check('new seed -> different lanes', [for (i in 0...Std.int(Math.min(other.notes.length, again.notes.length))) if (other.notes[i].data != again.notes[i].data) 1].length > 0);

    // tempo change: 120 -> 180 BPM at beat 8, 3/4 from beat 8; notes keep their beats
    var m2 = makeMidi([[0, 120], [8, 180]], [[0, 4], [8, 3]], [for (i in 0...40) [i * 0.5, 0.4, 60 + (i % 5), 90]]);
    var a2 = MidiAnalysis.analyze(m2, [1]);
    check('tempo change: measures switch to 3 beats', a2.measures[2].beats == 3 && a2.measures[1].beats == 4);
    var c2 = ChartGenerator.generate(a2, ChartGenerator.phraseSides(a2, PlayerOnly, true), profile.tiers.get('hard'), 'hard', opts);
    var afterChange = [for (x in c2.notes) if (x.time > 4000) x];
    check('tempo change: notes after it follow 180 BPM (on 1/6 s steps)', afterChange.length > 0
      && Lambda.foreach(afterChange, x -> Math.abs(((x.time - 4000) / (1000 / 6)) - Math.round((x.time - 4000) / (1000 / 6))) < 0.01));
    check('player only: no opponent notes', sideNotes(c2.notes, 1).length == 0);

    // GE-034: long files (tick x tempo used to overflow 32-bit Int after ~4300 ticks)
    var long = makeMidi([[0, 120]], [[0, 4]], [[200, 1, 60, 90]]);
    check('MIDI timing past 4300 ticks (beat 200 at 120 BPM = 100 s)', Math.abs(long.tickToMs(200 * 480) - 100000) < 0.01, '${long.tickToMs(200 * 480)}');

    Sys.println('\n$pass passed, $fail failed');
    if (fail > 0) Sys.exit(1);
  }
}
