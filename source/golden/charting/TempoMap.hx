package golden.charting;

/**
 * Golden Engine — piecewise-constant tempo map for FNF charts: converts song time (ms) to beats and back.
 * Built from FNF metadata time changes ({t, bpm}). Pure Haxe (unit-tested without the game).
 */
class TempoMap
{
  var startMs:Array<Float> = [];
  var startBeat:Array<Float> = [];
  var bpms:Array<Float> = [];

  public function new(changes:Array<{time:Float, bpm:Float}>)
  {
    var list = changes.copy();
    list.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
    if (list.length == 0 || list[0].time > 0) list.unshift({time: 0, bpm: list.length > 0 ? list[0].bpm : 100});
    var beat = 0.0;
    for (i in 0...list.length)
    {
      var c = list[i];
      if (i > 0) beat += (c.time - list[i - 1].time) / (60000 / list[i - 1].bpm);
      startMs.push(c.time);
      startBeat.push(beat);
      bpms.push(c.bpm > 0 ? c.bpm : 100);
    }
  }

  /** From FNF metadata JSON `timeChanges` ([{t, bpm, ...}]). */
  public static function fromMetadata(timeChanges:Array<Dynamic>):TempoMap
  {
    var list:Array<{time:Float, bpm:Float}> = [];
    if (timeChanges != null) for (c in timeChanges)
    {
      var t:Float = Reflect.hasField(c, 't') ? Reflect.field(c, 't') : 0;
      var bpm:Float = Reflect.hasField(c, 'bpm') ? Reflect.field(c, 'bpm') : 100;
      list.push({time: t, bpm: bpm});
    }
    return new TempoMap(list);
  }

  function segmentForMs(ms:Float):Int
  {
    var i = startMs.length - 1;
    while (i > 0 && startMs[i] > ms) i--;
    return i;
  }

  public function msToBeat(ms:Float):Float
  {
    var i = segmentForMs(ms);
    return startBeat[i] + (ms - startMs[i]) / (60000 / bpms[i]);
  }

  public function beatToMs(beat:Float):Float
  {
    var i = startBeat.length - 1;
    while (i > 0 && startBeat[i] > beat) i--;
    return startMs[i] + (beat - startBeat[i]) * (60000 / bpms[i]);
  }

  public function bpmAtMs(ms:Float):Float
    return bpms[segmentForMs(ms)];
}
