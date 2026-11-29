package golden.dev;

import flixel.FlxBasic;
import funkin.Conductor;
import funkin.input.PreciseInputManager;
import funkin.play.PlayState;
import funkin.play.notes.NoteDirection;
import lime.ui.KeyCode;

/**
 * Golden Engine — test-only player that hits the notes through the game's REAL input path, so things that
 * FNF's bot play skips (note splashes, judgements, combo) can be checked in gameplay. Only active when the
 * environment variable `GOLDEN_TEST_AUTOHIT=1` is set; normal players never run it.
 *
 * It sends key down / key up for the arrow keys through the window's precise key signals
 * (`onKeyDownPrecise` / `onKeyUpPrecise`), the same signals the operating system's key presses arrive on,
 * so PreciseInputManager, PlayState's input queue, judgement and `goodNoteHit` all run unchanged.
 * It also reports what happens to the note splashes on screen ("[GOLDEN AUTOHIT] ..." lines).
 */
class AutoHit extends FlxBasic
{
  static final KEYS:Array<KeyCode> = [KeyCode.LEFT, KeyCode.DOWN, KeyCode.UP, KeyCode.RIGHT];

  var releaseAt:Array<Float> = [-1, -1, -1, -1];
  var pressed:Array<Bool> = [false, false, false, false];
  var presses:Int = 0;
  var splashesSeen:Int = 0;
  var splashLogged:Int = 0;
  var seenSplash:Map<Int, Bool> = [];
  var reportTimer:Float = 0;
  var lastReportPos:Float = -1;

  /** GOLDEN_TEST_AUTOHIT=watch: press nothing, only report (an outside test presses real X11 keys). */
  public var watchOnly:Bool = false;

  var notesListed:Bool = false;
  var clockTimer:Float = 0;

  public static function initIfRequested():Void
  {
    #if sys
    var mode = Sys.getEnv('GOLDEN_TEST_AUTOHIT');
    if (mode != '1' && mode != 'watch') return;
    var a = new AutoHit();
    a.watchOnly = mode == 'watch';
    FlxG.plugins.addPlugin(a);
    if (a.watchOnly) trace('[GOLDEN AUTOHIT] watch mode: no keys are pressed; the song clock, the player\'s notes, judgements and splashes are logged for a test that presses real keys');
    else
      trace('[GOLDEN AUTOHIT] enabled: arrow keys are pressed for the player\'s notes through the real input path');
    #end
  }

  function new()
  {
    super();
  }

  function key(dir:Int, down:Bool):Void
  {
    var w = FlxG.stage.application.window;
    var ts = PreciseInputManager.getCurrentTimestamp();
    if (down) w.onKeyDownPrecise.dispatch(KEYS[dir], 0, ts);
    else
      w.onKeyUpPrecise.dispatch(KEYS[dir], 0, ts);
    pressed[dir] = down;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    var play = PlayState.instance;
    if (play == null || !(FlxG.state is PlayState) || play.playerStrumline == null || play.isPlayerDying)
    {
      for (d in 0...4)
        if (pressed[d]) key(d, false);
      return;
    }
    var pos = Conductor.instance.songPosition;
    if (watchOnly)
    {
      if (!notesListed && play.currentChart != null)
      {
        notesListed = true;
        var list = [for (n in play.currentChart.notes) if (n.getStrumlineIndex() == 0) '${n.getDirection()}@${Math.round(n.time)}'];
        trace('[GOLDEN AUTOHIT] player notes: ' + list.join(','));
      }
      clockTimer += elapsed;
      if (clockTimer >= 0.25 && pos > 0)
      {
        clockTimer = 0;
        trace('[GOLDEN AUTOHIT] song clock ${Math.round(pos)} ms at unix ${Sys.time()}');
      }
    }
    for (d in 0...4)
      if (pressed[d] && pos >= releaseAt[d]) key(d, false);
    if (!watchOnly) for (note in play.playerStrumline.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit || note.noteData == null) continue;
      var d:Int = note.direction;
      if (pressed[d] || note.strumTime > pos) continue;
      key(d, true);
      presses++;
      releaseAt[d] = note.strumTime + Math.max(note.length, 0) + 50;
    }
    watchSplashes(play);
    reportTimer += elapsed;
    if (reportTimer >= 5 && pos != lastReportPos)
    {
      reportTimer = 0;
      lastReportPos = pos;
      var t = funkin.Highscore.tallies;
      trace('[GOLDEN AUTOHIT] ${presses} key presses, ${splashesSeen} note splashes seen so far (song position ${Math.round(pos)} ms); '
        + 'judgements: sick ${t.sick}, good ${t.good}, bad ${t.bad}, shit ${t.shit}, missed ${t.missed}');
    }
  }

  /** Count note splashes that actually show on screen and describe the first few. */
  function watchSplashes(play:PlayState):Void
  {
    var group = @:privateAccess play.playerStrumline.noteSplashes;
    if (group == null) return;
    for (i in 0...group.members.length)
    {
      var s = group.members[i];
      var active = s != null && s.alive && s.exists && s.visible && s.animation.curAnim != null && !s.animation.curAnim.finished;
      if (!active)
      {
        seenSplash.remove(i);
        continue;
      }
      if (seenSplash.exists(i)) continue;
      seenSplash.set(i, true);
      splashesSeen++;
      if (splashLogged < 12)
      {
        splashLogged++;
        var cam = s.cameras != null && s.cameras.length > 0 ? s.cameras[0] : FlxG.camera;
        var onScreen = s.isOnScreen(cam);
        trace('[GOLDEN AUTOHIT] note splash on screen: animation ${s.animation.curAnim.name}, frame ${s.animation.curAnim.curFrame}/${s.animation.curAnim.numFrames}, '
          + 'at ${Math.round(s.x)},${Math.round(s.y)} size ${Math.round(s.width)}x${Math.round(s.height)}, transparency ${s.alpha}, visible on camera: $onScreen');
      }
    }
  }
}
