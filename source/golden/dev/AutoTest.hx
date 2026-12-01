package golden.dev;

import flixel.FlxBasic;
import openfl.events.KeyboardEvent;
import openfl.ui.Keyboard;

private enum Step
{
  WaitState(name:String, timeout:Float);
  WaitStateOptional(name:String, timeout:Float); // like WaitState, but timing out is not a failure
  Delay(seconds:Float);
  Press(keyCode:Int);
  PressIf(state:String, keyCode:Int); // only if the current state is `state`
  Log(message:String);
  PlaySong(songId:String, difficulty:String);
  ExpectState(name:String); // fail if the current state is not `name`
  Die; // set the player's health to 0 (practice mode off) to reach the Game Over screen
  Open(className:String); // switch to a state by class name (editors route)
}

/**
 * Golden Engine — scripted smoke test driven from INSIDE the game, for CI machines that cannot inject
 * OS keyboard input (e.g. GitHub-hosted Windows runners). Only active when the environment variable
 * `GOLDEN_AUTOTEST=play` or `=mods` is set; normal players never run it.
 *
 * It dispatches real OpenFL KeyboardEvents to the stage, so the game's own input handling (Flixel
 * keyboard, FNF controls, menus) processes them exactly like key presses; only the operating-system
 * keyboard layer is bypassed. Every step is logged as "[GOLDEN AUTOTEST] ...".
 *
 * Routes (GOLDEN_AUTOTEST=...): "play" = title -> main menu -> Bopeebo (started through the Golden song
 *   launcher used by Play-in-Editor, practice mode) plays for 15 s;
 * "mods" = title -> main menu -> Mod Manager -> Esc back to the main menu.
 */
class AutoTest extends FlxBasic
{
  var steps:Array<Step> = [];
  var timer:Float = 0;
  var waited:Float = 0;
  var pendingUp:Array<{code:Int, frames:Int}> = [];

  public static function initIfRequested():Void
  {
    #if sys
    var route = Sys.getEnv('GOLDEN_AUTOTEST');
    if (!['play', 'mods', 'gameover', 'editors', 'hit'].contains(route)) return;
    FlxG.plugins.addPlugin(new AutoTest(route));
    trace('[GOLDEN AUTOTEST] enabled (route: $route)');
    #end
  }

  function new(route:String)
  {
    super();
    FlxG.signals.postUpdate.add(flushKeys);
    steps = [
      WaitState('TitleState', 180), Delay(20),
      // One Enter normally leaves the title; on slow machines the state switch can take seconds, so only
      // press again if the title is still there after waiting.
      Press(Keyboard.ENTER), WaitStateOptional('MainMenuState', 8), PressIf('TitleState', Keyboard.ENTER),
      WaitState('MainMenuState', 30), Log('main menu reached'), Delay(7)
    ];
    if (route == 'mods') steps = steps.concat([
      // Golden menu order: Story Mode, Freeplay, Editor, Mods (then the options gear)
      Press(Keyboard.DOWN), Delay(0.5), Press(Keyboard.DOWN), Delay(0.5), Press(Keyboard.DOWN), Delay(0.5), Press(Keyboard.ENTER),
      WaitState('ModManagerState', 30), Log('mod manager reached'), Delay(3),
      Press(Keyboard.ESCAPE),
      WaitState('MainMenuState', 30), Log('back at main menu'), Delay(5),
      ExpectState('MainMenuState'), // regression: Esc from the Mod Manager must not continue to the title screen
      Log('done')
    ]);
    else if (route == 'editors') steps = steps.concat([
      Open('golden.editor.EditorHubState'), WaitState('EditorHubState', 30), Log('editors hub reached'), Delay(3),
      Open('golden.editor.anim.AnimationStudioState'), WaitState('AnimationStudioState', 60), Delay(5), Log('animation studio reached'),
      Open('golden.editor.EventSystemState'), WaitState('EventSystemState', 60), Delay(5), Log('event system reached'),
      Open('golden.editor.WeekEditorState'), WaitState('WeekEditorState', 30), Delay(3), Log('week editor reached'),
      Open('golden.editor.GameOverEditorState'), WaitState('GameOverEditorState', 30), Delay(3), Log('game over editor reached'),
      Open('golden.editor.stage.StageEditorState'), WaitState('StageEditorState', 60), Delay(4), Log('stage editor reached'),
      Open('golden.editor.CharacterEditorState'), WaitState('CharacterEditorState', 60), Delay(3), Log('character editor reached'),
      Open('golden.editor.NoteSkinEditorState'), WaitState('NoteSkinEditorState', 30), Delay(3), Log('note skin editor reached'),
      Open('golden.editor.MainMenuEditorState'), WaitState('MainMenuEditorState', 30), Delay(3), Log('main menu editor reached'), Delay(4),
      // Dialogue Editor (Psych keys): P adds a line after the current one, A / D change line, W / S the animation
      Open('golden.editor.DialogueEditorState'), WaitState('DialogueEditorState', 30), Delay(3), Log('dialogue editor reached'), Delay(4),
      Press(Keyboard.P), Delay(0.5), Press(Keyboard.A), Delay(0.5), Press(Keyboard.D), Delay(0.5), Press(Keyboard.W), Delay(1),
      Log('dialogue editor keys sent'),
      Open('golden.editor.SongLightingState'), WaitState('SongLightingState', 60), Delay(4), Log('song lighting reached'),
      Open('golden.editor.ModelViewerState'), WaitState('ModelViewerState', 30), Delay(3), Log('3d model viewer reached'),
      Open('golden.editor.EditorHubState'), WaitState('EditorHubState', 30), Delay(2),
      Log('done')
    ]);
    else if (route == 'gameover') steps = steps.concat([
      PlaySong(#if sys Sys.getEnv('GOLDEN_AUTOTEST_SONG') ?? #end 'bopeebo', 'normal'),
      WaitState('PlayState', 90), Log('gameplay reached'), Delay(8), Die, Delay(8),
      Log('done')
    ]);
    else if (route == 'hit') steps = steps.concat([
      // with GOLDEN_TEST_AUTOHIT=1 (AutoHit) the notes are hit through the real input path
      PlaySong(#if sys Sys.getEnv('GOLDEN_AUTOTEST_SONG') ?? #end 'bopeebo', 'normal'),
      WaitState('PlayState', 90), Log('gameplay reached'), Delay(40),
      Log('done')
    ]);
    else steps = steps.concat([
      PlaySong('bopeebo', 'normal'),
      WaitState('PlayState', 90), Log('gameplay reached'), Delay(1), Press(Keyboard.LEFT), Delay(14),
      Log('done')
    ]);
  }

  function stateName():String
  {
    var s = FlxG.state;
    return s == null ? '' : Type.getClassName(Type.getClass(s)).split('.').pop();
  }

  /**
   * Send a key event the way the operating system does: BETWEEN frames. Flixel updates its key states at
   * the start of a frame (before plugins like this one run), so an event dispatched from inside this
   * plugin's update would be "just pressed" for the rest of this frame AND the whole next frame — menus
   * then moved twice for one press. Queued events are delivered at the end of the frame instead.
   */
  function key(type:String, code:Int):Void
  {
    queued.push({type: type, code: code});
  }

  var queued:Array<{type:String, code:Int}> = [];

  function flushKeys():Void
  {
    var q = queued;
    queued = [];
    for (e in q)
      FlxG.stage.dispatchEvent(new KeyboardEvent(e.type, true, false, 0, e.code));
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    // Release keys a few frames after pressing them, so "just pressed" is seen for one frame.
    for (p in pendingUp.copy())
      if (--p.frames <= 0)
      {
        key(KeyboardEvent.KEY_UP, p.code);
        trace('[GOLDEN AUTOTEST] key ${p.code} up (at ${FlxG.game.ticks} ms)');
        pendingUp.remove(p);
      }
    if (steps.length == 0) return;
    var dt = FlxG.elapsed / Math.max(FlxG.timeScale, 0.0001);
    switch (steps[0])
    {
      case WaitState(name, timeout):
        waited += dt;
        if (stateName() == name)
        {
          trace('[GOLDEN AUTOTEST] state $name reached after ${Math.round(waited * 10) / 10}s');
          next();
        }
        else if (waited > timeout)
        {
          trace('[GOLDEN AUTOTEST] FAILED waiting for $name (current: ${stateName()})');
          steps = [];
        }
      case WaitStateOptional(name, timeout):
        waited += dt;
        if (stateName() == name || waited > timeout) next();
      case Delay(seconds):
        timer += dt;
        if (timer >= seconds) next();
      case Press(code):
        key(KeyboardEvent.KEY_DOWN, code);
        pendingUp.push({code: code, frames: 4});
        trace('[GOLDEN AUTOTEST] key $code down in ${stateName()} (at ${FlxG.game.ticks} ms)');
        next();
      case PressIf(state, code):
        if (stateName() == state)
        {
          key(KeyboardEvent.KEY_DOWN, code);
          pendingUp.push({code: code, frames: 4});
          trace('[GOLDEN AUTOTEST] key $code down in ${stateName()} (at ${FlxG.game.ticks} ms)');
        }
        next();
      case PlaySong(songId, difficulty):
        trace('[GOLDEN AUTOTEST] starting $songId ($difficulty)');
        var err = golden.studio.GoldenStudio.playSong(songId, difficulty);
        if (err != null)
        {
          trace('[GOLDEN AUTOTEST] FAILED: $err');
          steps = [];
          return;
        }
        next();
      case ExpectState(name):
        if (stateName() != name)
        {
          trace('[GOLDEN AUTOTEST] FAILED: expected $name, but the game is in ${stateName()}');
          steps = [];
          return;
        }
        trace('[GOLDEN AUTOTEST] still in $name (ok)');
        next();
      case Open(className):
        var cls = Type.resolveClass(className);
        if (cls == null)
        {
          trace('[GOLDEN AUTOTEST] FAILED: no class $className');
          steps = [];
          return;
        }
        trace('[GOLDEN AUTOTEST] opening $className');
        FlxG.switchState(() -> cast Type.createInstance(cls, []));
        next();
      case Die:
        var ps = funkin.play.PlayState.instance;
        if (ps != null)
        {
          ps.isPracticeMode = false;
          ps.health = 0;
          trace('[GOLDEN AUTOTEST] health set to 0');
        }
        next();
      case Log(message):
        trace('[GOLDEN AUTOTEST] $message');
        next();
    }
  }

  function next():Void
  {
    steps.shift();
    timer = 0;
    waited = 0;
  }
}
