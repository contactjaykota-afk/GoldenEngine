package golden.studio;

/**
 * Golden Studio — built-in reference for the Script Editor: every Golden Lua function and callback, the
 * common FNF HScript module callbacks, and language keywords. Used for completion (Ctrl+Space) and help
 * (F1), so beginners can see what a function does without leaving the game.
 */
typedef HelpEntry =
{
  name:String,
  lang:String, // lua | haxe
  sig:String,
  help:String,
  ?example:String
}

class ScriptHelp
{
  public static final ENTRIES:Array<HelpEntry> = [
    // ---- Lua: functions you can call (golden.lua.LuaApi) ----
    {name: 'print', lang: 'lua', sig: 'print(...)', help: 'Write a message to the log (F8 console).', example: 'print("beat " .. getBeat())'},
    {name: 'getSongPosition', lang: 'lua', sig: 'getSongPosition() -> ms', help: 'Current song time in milliseconds.'},
    {name: 'getBPM', lang: 'lua', sig: 'getBPM() -> number', help: 'Current beats per minute of the song.'},
    {name: 'getBeat', lang: 'lua', sig: 'getBeat() -> int', help: 'Current beat number (4 steps per beat).'},
    {name: 'getStep', lang: 'lua', sig: 'getStep() -> int', help: 'Current step number.'},
    {name: 'getSongName', lang: 'lua', sig: 'getSongName() -> string', help: 'Id of the song being played (e.g. "bopeebo").'},
    {name: 'getDifficulty', lang: 'lua', sig: 'getDifficulty() -> string', help: 'Difficulty being played (easy, normal, hard...).'},
    {name: 'getHealth', lang: 'lua', sig: 'getHealth() -> number', help: 'Player health, 0 (dead) to 2 (full).'},
    {name: 'setHealth', lang: 'lua', sig: 'setHealth(value)', help: 'Set the player health (0 to 2).', example: 'setHealth(1)'},
    {name: 'addHealth', lang: 'lua', sig: 'addHealth(amount)', help: 'Add to (or take away from, with a negative number) the player health.', example: 'addHealth(-0.1)'},
    {name: 'getScore', lang: 'lua', sig: 'getScore() -> int', help: 'Current score.'},
    {name: 'addScore', lang: 'lua', sig: 'addScore(points)', help: 'Add points to the score.'},
    {name: 'cameraFlash', lang: 'lua', sig: 'cameraFlash(color, seconds)', help: 'Flash the screen with a colour ("#FFFFFF" or 0xFFFFFF) for a duration.', example: 'cameraFlash("#FFFFFF", 0.5)'},
    {name: 'cameraShake', lang: 'lua', sig: 'cameraShake(intensity, seconds)', help: 'Shake the game camera. Intensity around 0.005 (small) to 0.05 (big).', example: 'cameraShake(0.01, 0.3)'},
    {name: 'setCameraZoom', lang: 'lua', sig: 'setCameraZoom(zoom)', help: 'Set the game camera zoom (1 = normal).', example: 'setCameraZoom(1.2)'},
    {name: 'playAnimation', lang: 'lua', sig: 'playAnimation(who, animation)', help: 'Play an animation on "bf", "dad" or "gf".', example: 'playAnimation("bf", "hey")'},
    {name: 'playSound', lang: 'lua', sig: 'playSound(key, volume)', help: 'Play a sound from sounds/<key>.ogg (mods or the game).', example: 'playSound("confirmMenu", 1)'},
    {name: 'setHUDVisible', lang: 'lua', sig: 'setHUDVisible(visible)', help: 'Show or hide the HUD (notes, health bar, score).', example: 'setHUDVisible(false)'},
    {name: 'setVar', lang: 'lua', sig: 'setVar(name, value)', help: 'Store a value shared by all Lua scripts during the song.', example: 'setVar("hits", 0)'},
    {name: 'getVar', lang: 'lua', sig: 'getVar(name) -> value', help: 'Read a value stored with setVar (nil if none).'},
    // ---- Lua: callbacks the game calls in your script ----
    {name: 'onCreate', lang: 'lua', sig: 'function onCreate()', help: 'Called once when the script is loaded (song starting up).'},
    {name: 'onSongStart', lang: 'lua', sig: 'function onSongStart()', help: 'Called when the song starts playing.'},
    {name: 'onSongEnd', lang: 'lua', sig: 'function onSongEnd()', help: 'Called when the song ends.'},
    {name: 'onUpdate', lang: 'lua', sig: 'function onUpdate(elapsed)', help: 'Called every frame; elapsed = seconds since the last frame.'},
    {name: 'onBeatHit', lang: 'lua', sig: 'function onBeatHit(beat)', help: 'Called on every beat.', example: 'function onBeatHit(beat)\n  if beat % 4 == 0 then cameraFlash("#FFFFFF", 0.2) end\nend'},
    {name: 'onStepHit', lang: 'lua', sig: 'function onStepHit(step)', help: 'Called on every step (4 per beat).'},
    {name: 'onNoteHit', lang: 'lua', sig: 'function onNoteHit(direction, mustHit, kind)', help: 'Called when a note is hit: direction 0-3 = left, down, up, right; mustHit = true for the player\'s notes; kind = note kind ("" for normal notes).'},
    {name: 'onNoteMiss', lang: 'lua', sig: 'function onNoteMiss(direction)', help: 'Called when the player misses a note.'},
    {name: 'onPause', lang: 'lua', sig: 'function onPause()', help: 'Called when the game is paused.'},
    {name: 'onResume', lang: 'lua', sig: 'function onResume()', help: 'Called when the game is resumed.'},
    {name: 'onGameOver', lang: 'lua', sig: 'function onGameOver()', help: 'Called when the player dies.'},
    {name: 'onEvent', lang: 'lua', sig: 'function onEvent(name, value)', help: 'Called by Event System "Lua call" effects and chart events.'},
    {name: 'onDestroy', lang: 'lua', sig: 'function onDestroy()', help: 'Called when the script is unloaded.'},
    // ---- HScript (.hxc) modules ----
    {name: 'onSongStart', lang: 'haxe', sig: 'override function onSongStart(event:ScriptEvent):Void', help: 'A module callback: the song starts.'},
    {name: 'onSongEnd', lang: 'haxe', sig: 'override function onSongEnd(event:ScriptEvent):Void', help: 'A module callback: the song ends.'},
    {name: 'onBeatHit', lang: 'haxe', sig: 'override function onBeatHit(event:SongTimeScriptEvent):Void', help: 'A module callback on every beat (event.beat).'},
    {name: 'onStepHit', lang: 'haxe', sig: 'override function onStepHit(event:SongTimeScriptEvent):Void', help: 'A module callback on every step (event.step).'},
    {name: 'onUpdate', lang: 'haxe', sig: 'override function onUpdate(event:UpdateScriptEvent):Void', help: 'Called every frame (event.elapsed).'},
    {name: 'onNoteHit', lang: 'haxe', sig: 'override function onNoteHit(event:HitNoteScriptEvent):Void', help: 'A note was hit (event.note, event.judgement).'},
    {name: 'onNoteMiss', lang: 'haxe', sig: 'override function onNoteMiss(event:NoteScriptEvent):Void', help: 'A note was missed.'},
    {name: 'onCreate', lang: 'haxe', sig: 'override function onCreate(event:ScriptEvent):Void', help: 'The module was created.'},
    {name: 'onStateChangeBegin', lang: 'haxe', sig: 'override function onStateChangeBegin(event:StateChangeScriptEvent):Void', help: 'The game is switching screens.'},
    {name: 'PlayState', lang: 'haxe', sig: 'PlayState.instance', help: 'The running song: PlayState.instance.camGame, .health, .songScore, .currentStage...'},
    {name: 'FlxG', lang: 'haxe', sig: 'FlxG', help: 'Flixel globals: FlxG.camera, FlxG.sound, FlxG.keys, FlxG.random...'},
    {name: 'trace', lang: 'haxe', sig: 'trace(value)', help: 'Write a message to the log (F8 console).'}
  ];

  public static final LUA_KEYWORDS:Array<String> = [
    'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return', 'then',
    'true', 'until', 'while'
  ];
  public static final HAXE_KEYWORDS:Array<String> = [
    'class', 'extends', 'function', 'override', 'public', 'private', 'static', 'var', 'final', 'if', 'else', 'for', 'while', 'switch', 'case', 'default',
    'return', 'new', 'null', 'true', 'false', 'this', 'super', 'import', 'package', 'trace'
  ];

  public static function langOf(path:String):String
    return path.toLowerCase().endsWith('.lua') ? 'lua' : 'haxe';

  /** Help for a word (in the file's language first). */
  public static function find(word:String, lang:String):Null<HelpEntry>
  {
    var any:Null<HelpEntry> = null;
    for (e in ENTRIES)
      if (e.name == word)
      {
        if (e.lang == lang) return e;
        any = e;
      }
    return any;
  }

  /** Completion candidates for a prefix. */
  public static function complete(prefix:String, lang:String):Array<String>
  {
    var out:Array<String> = [];
    if (prefix == '') return out;
    var lp = prefix.toLowerCase();
    for (e in ENTRIES)
      if (e.lang == lang && e.name.toLowerCase().startsWith(lp) && !out.contains(e.name)) out.push(e.name);
    for (k in (lang == 'lua' ? LUA_KEYWORDS : HAXE_KEYWORDS))
      if (k.startsWith(lp) && k != prefix && !out.contains(k)) out.push(k);
    return out;
  }

  /** Ready-to-use, commented example scripts (Script Editor: F2). */
  public static final EXAMPLES:Array<{title:String, path:String, code:String}> = [
    {
      title: 'Camera effects (Lua)',
      path: 'scripts/lua/example-camera.lua',
      code: '-- Camera effects for every song of this mod.\n-- Lua scripts in scripts/lua/ run in every song.\n\nfunction onBeatHit(beat)\n  -- every 4th beat: a small zoom pulse\n  if beat % 4 == 0 then\n    setCameraZoom(1.08)\n  else\n    setCameraZoom(1.0)\n  end\n  -- every 16th beat: a white flash\n  if beat % 16 == 0 then\n    cameraFlash("#FFFFFF", 0.3)\n  end\nend\n'
    },
    {
      title: 'Character behaviour (Lua)',
      path: 'scripts/lua/example-character.lua',
      code: '-- Make characters react during the song.\n\nfunction onBeatHit(beat)\n  -- Boyfriend says "hey" every 32 beats\n  if beat > 0 and beat % 32 == 0 then\n    playAnimation("bf", "hey")\n  end\nend\n\nfunction onNoteHit(direction, mustHit, kind)\n  -- when the opponent sings, Girlfriend cheers now and then\n  if not mustHit and direction == 2 then\n    playAnimation("gf", "cheer")\n  end\nend\n'
    },
    {
      title: 'Gameplay rules (Lua)',
      path: 'scripts/lua/example-gameplay.lua',
      code: '-- Change how the game plays.\n\nfunction onNoteMiss(direction)\n  -- missing shakes the screen\n  cameraShake(0.01, 0.2)\nend\n\nfunction onNoteHit(direction, mustHit, kind)\n  -- the opponent\'s notes drain a little health (never below 0.2)\n  if not mustHit and getHealth() > 0.2 then\n    addHealth(-0.01)\n  end\nend\n'
    },
    {
      title: 'One song only (Lua)',
      path: 'data/songs/bopeebo/example-song.lua',
      code: '-- Lua scripts in data/songs/<song>/ run only in that song (here: Bopeebo).\n\nfunction onSongStart()\n  print("Bopeebo started: " .. getDifficulty())\n  setVar("hits", 0)\nend\n\nfunction onNoteHit(direction, mustHit, kind)\n  if mustHit then\n    setVar("hits", getVar("hits") + 1)\n    if getVar("hits") == 50 then\n      cameraFlash("#FFC83D", 0.5) -- 50 notes hit!\n    end\n  end\nend\n'
    },
    {
      title: 'Stage interaction (Haxe module)',
      path: 'scripts/modules/ExampleStage.hxc',
      code: 'import funkin.modding.module.Module;\nimport funkin.modding.events.ScriptEvent;\nimport funkin.play.PlayState;\n\n// A Haxe (HScript) module: the stage background bounces on every beat.\nclass ExampleStage extends Module\n{\n  public function new()\n  {\n    super("ExampleStage");\n  }\n\n  override function onBeatHit(event:SongTimeScriptEvent):Void\n  {\n    super.onBeatHit(event);\n    var stage = PlayState.instance?.currentStage;\n    if (stage == null) return;\n    // props have the names given in the Stage Editor (Main Stage: stageBack, stageFront...)\n    var back = stage.getNamedProp("stageBack");\n    if (back != null && event.beat % 2 == 0) back.y -= 6;\n    else if (back != null) back.y += 6;\n  }\n}\n'
    },
    {
      title: 'Character module (Haxe module)',
      path: 'scripts/modules/ExampleCharacter.hxc',
      code: 'import funkin.modding.module.Module;\nimport funkin.modding.events.ScriptEvent;\nimport funkin.play.PlayState;\n\n// The opponent turns a little more see-through each time the player misses.\nclass ExampleCharacter extends Module\n{\n  public function new()\n  {\n    super("ExampleCharacter");\n  }\n\n  override function onNoteMiss(event:NoteScriptEvent):Void\n  {\n    super.onNoteMiss(event);\n    var dad = PlayState.instance?.currentStage?.getDad();\n    if (dad != null && dad.alpha > 0.3) dad.alpha -= 0.05;\n  }\n}\n'
    }
  ];
}
