package golden.editor;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.ui.MusicBeatState;
import golden.audio.UISound;
import golden.editor.EditorUI;

typedef EditorEntry =
{
  name:String,
  description:String,
  open:Void->Void
}

/**
 * Golden Engine — Editors hub (Main menu > Editors). One card per editor; arrows/Enter or the mouse.
 * Lists the Golden editors and FNF's own editors (Chart, Animation offsets, Stage).
 */
class EditorHubState extends MusicBeatState
{
  public static function entries():Array<EditorEntry>
  {
    var list:Array<EditorEntry> = [];
    #if FEATURE_CHART_EDITOR
    list.push({name: 'Chart Editor', description: 'Place the notes of a song (FNF\'s chart editor + Golden tools).', open: () -> FlxG.switchState(() -> new funkin.ui.debug.charting.ChartEditorState())});
    #end
    list.push({name: 'Animation Studio', description: 'Animate a character from body-part pictures, like Adobe Animate.', open: () -> FlxG.switchState(() -> new golden.editor.anim.AnimationStudioState())});
    list.push({name: 'Character Editor', description: 'Set up a character: animations, offsets, icon, health colour.', open: () -> FlxG.switchState(() -> new golden.editor.CharacterEditorState())});
    #if FEATURE_STAGE_EDITOR
    list.push({name: 'Stage Editor', description: 'Build a stage with the mouse: backgrounds, props, characters, camera.', open: () -> FlxG.switchState(() -> new golden.editor.stage.StageEditorState())});
    #end
    list.push({name: 'Event System', description: 'Add camera moves, effects, text and more on a song timeline.', open: () -> FlxG.switchState(() -> new golden.editor.EventSystemState())});
    list.push({name: 'Game Over Editor', description: 'Change the Game Over screen: music, pictures, retry button.', open: () -> FlxG.switchState(() -> new golden.editor.GameOverEditorState())});
    list.push({name: 'Week Editor', description: 'Make Story Mode weeks: songs, characters, unlocks.', open: () -> FlxG.switchState(() -> new golden.editor.WeekEditorState())});
    list.push({name: 'Note Skin Editor', description: 'Make note skins, even from one note picture.', open: () -> FlxG.switchState(() -> new golden.editor.NoteSkinEditorState())});
    list.push({name: 'Main Menu Editor', description: 'Change the main menu: background, logo, buttons, colours.', open: () -> FlxG.switchState(() -> new golden.editor.MainMenuEditorState())});
    list.push({name: 'Cutscene Editor', description: 'Make a cutscene that plays before a song.', open: () -> FlxG.switchState(() -> new golden.editor.EventSystemState(true))});
    list.push({name: 'Mod Asset Manager', description: 'See, import and organise the files of your mod.', open: () -> FlxG.switchState(() -> new golden.editor.AssetManagerState())});
    list.push({name: 'Script Editor', description: 'Write Lua or Haxe code for your mod, right inside the game.', open: () -> FlxG.switchState(() -> EditorFiles.target() != null ? new golden.studio.ScriptEditorState(EditorFiles.target()) : new golden.ui.ModManagerState())});
    list.push({name: '3D Model Viewer', description: 'Look at 3D models (.obj) and put them in the game (first step of 3D).', open: () -> FlxG.switchState(() -> new golden.editor.ModelViewerState())});
    #if FEATURE_ANIMATION_EDITOR
    list.push({name: 'Stage Editor (FNF)', description: 'FNF\'s original stage editor (classic).', open: () -> FlxG.switchState(() -> new funkin.ui.debug.stageeditor.StageEditorState())});
    list.push({name: 'Offset Editor (FNF)', description: 'FNF\'s animation offset tool (classic).', open: () -> FlxG.switchState(() -> new funkin.ui.debug.anim.DebugBoundingState())});
    #end
    return list;
  }

  var list:Array<EditorEntry>;
  var cards:Array<{bg:FlxSprite, title:FlxText, desc:FlxText, icon:Null<FlxSprite>}> = [];

  /** A real FNF picture for each card (health icons, notes, stage art, menu art). */
  static function iconFor(name:String):Null<FlxSprite>
  {
    function healthIcon(id:String):FlxSprite
    {
      var h = new funkin.play.components.HealthIcon(id, 0);
      h.autoUpdate = false;
      @:privateAccess h.loadCharacter(id);
      return h;
    }
    function image(key:String, ?lib:String):Null<FlxSprite>
      return Assets.exists(Paths.image(key, lib)) ? new FlxSprite().loadGraphic(Paths.image(key, lib)) : null;
    function noteFrame(prefix:String):Null<FlxSprite>
    {
      if (!Assets.exists(Paths.image('notes', 'shared'))) return null;
      var sp = new FlxSprite();
      sp.frames = Paths.getSparrowAtlas('notes', 'shared');
      sp.animation.addByPrefix('a', prefix, 24, false);
      sp.animation.play('a');
      return sp;
    }
    return try switch (name)
    {
      case 'Chart Editor': noteFrame('noteLeft');
      case 'Animation Studio': healthIcon('bf');
      case 'Character Editor': healthIcon('dad');
      case 'Stage Editor' | 'Stage Editor (FNF)': image('stagefront', 'shared');
      case 'Event System': healthIcon('gf');
      case 'Game Over Editor':
        var h = healthIcon('bf');
        h.animation.frameIndex = 1; // BF's "losing" face
        h;
      case 'Week Editor': healthIcon('spooky');
      case 'Note Skin Editor': noteFrame('noteUp');
      case 'Main Menu Editor': image('menuBG');
      case 'Cutscene Editor': healthIcon('tankman');
      case 'Mod Asset Manager': healthIcon('pico');
      case 'Script Editor': healthIcon('monster');
      case '3D Model Viewer': noteFrame('noteRight');
      default: healthIcon('face');
    }
    catch (e:Dynamic) null;
  }
  var selected:Int = 0;
  var leaving:Bool = false;
  var armed:Bool = false;
  var pressedCard:Int = -1;
  var pending:Null<Void->Void> = null;
  static var lastSelected:Int = 0;

  static inline var COLS:Int = 4;
  static inline var CW:Int = 296;
  static inline var CH:Int = 120;

  override function create():Void
  {
    super.create();
    FlxG.mouse.visible = true;
    add(EditorUI.rect(0, 0, FlxG.width, FlxG.height, EditorUI.BG));
    // FNF's menu background, tinted dark like the editors
    if (Assets.exists(Paths.image('menuDesat')))
    {
      var mbg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
      mbg.setGraphicSize(FlxG.width, 0);
      mbg.updateHitbox();
      mbg.screenCenter();
      mbg.color = 0xFF3A2A5A;
      mbg.alpha = 0.55;
      add(mbg);
    }
    add(EditorUI.rect(0, 0, FlxG.width, 84, EditorUI.HEADER));
    add(EditorUI.rect(0, 82, FlxG.width, 2, EditorUI.ACCENT));
    // FNF's own bold lettering (the in-game Alphabet atlas) for the title.
    var title = new funkin.ui.AtlasText(20, 8, 'EDITORS', funkin.ui.AtlasText.AtlasFont.BOLD);
    title.color = EditorUI.ACCENT;
    add(title);
    add(EditorUI.text(360, 22, 520, 'What do you want to make?', 22, EditorUI.TEXT));
    add(EditorUI.text(360, 52, 520, 'Pick an editor. Everything you make is saved into your mod.', 13, EditorUI.MUTED));
    var t = EditorUI.text(FlxG.width - 524, 34, 500, 'Arrows + Enter or click  -  Esc: main menu', 13, EditorUI.MUTED);
    t.alignment = RIGHT;
    add(t);
    var target = EditorFiles.target();
    add(EditorUI.text(24, FlxG.height - 30, FlxG.width - 48, 'Editors save into a mod folder (current: ' + (target ?? 'none - create a mod in Main menu > Mods first') + '). Developer Mode tools: F8 console, Tab mod selector.', 12, EditorUI.MUTED));
    list = entries();
    for (i in 0...list.length)
    {
      var cx = 24 + (i % COLS) * (CW + 12);
      var cy = 100 + Std.int(i / COLS) * (CH + 12);
      var bg = EditorUI.rect(cx, cy, CW, CH, EditorUI.PANEL);
      bg.alpha = 0.92;
      add(bg);
      var icon = iconFor(list[i].name);
      var tx = cx + 14.0;
      if (icon != null)
      {
        var k = Math.min(70 / icon.frameWidth, 70 / icon.frameHeight);
        icon.scale.set(k, k);
        icon.updateHitbox();
        icon.x = cx + 10 + (74 - icon.width) / 2;
        icon.y = cy + (CH - icon.height) / 2;
        icon.antialiasing = true;
        add(icon);
        tx = cx + 90;
      }
      var title = EditorUI.text(tx, cy + 14, Std.int(cx + CW - 10 - tx), list[i].name, 18, EditorUI.TEXT);
      add(title);
      var desc = EditorUI.text(tx, title.y + title.height + 4, Std.int(cx + CW - 10 - tx), list[i].description, 13, EditorUI.MUTED);
      add(desc);
      cards.push({bg: bg, title: title, desc: desc, icon: icon});
      EditorUI.mapLog('card:${list[i].name}', cx, cy, CW, CH);
    }
    selected = Std.int(Math.min(lastSelected, list.length - 1));
    refreshCards();
    trace('[GOLDEN EDITOR] Editors hub opened (${list.length} editors)');
  }

  function refreshCards():Void
  {
    for (i in 0...cards.length)
    {
      var c = cards[i];
      var on = i == selected;
      c.bg.color = on ? EditorUI.SELECT : EditorUI.PANEL;
      c.title.color = on ? EditorUI.ACCENT : EditorUI.TEXT;
      if (c.icon != null)
      {
        // the selected card's picture bounces a little, like FNF menu items
        c.icon.angle = on ? -4 : 0;
      }
    }
  }

  function move(d:Int):Void
  {
    selected = (selected + d + list.length) % list.length;
    UISound.play(Scroll);
    refreshCards();
  }

  function openSelected():Void
  {
    lastSelected = selected;
    UISound.play(Confirm);
    trace('[GOLDEN EDITOR] Opening ${list[selected].name}');
    // The menu music stops while editing (it starts again on the main menu).
    if (FlxG.sound.music != null && FlxG.sound.music.playing)
    {
      FlxG.sound.music.stop();
      trace('[GOLDEN EDITOR] Menu music stopped');
    }
    pending = list[selected].open;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;
    // Ignore input until the key/button that opened the hub is released (FNF controls are polled lazily,
    // so poll them while waiting or a stale "just pressed" would fire later).
    if (!armed)
    {
      if (!FlxG.keys.pressed.ENTER && !FlxG.keys.pressed.SPACE && !FlxG.mouse.pressed)
      {
        armed = true;
        trace('[GOLDEN EDITOR] Editors hub ready for input');
      }
      return;
    }
    if (pending != null)
    {
      // Switch only once the key/button is released, so it does not act in the next screen.
      if (!golden.ui.GoldenSubState.anyInputHeld())
      {
        leaving = true;
        pending();
      }
      return;
    }
    // Frame-accurate keyboard/gamepad checks (FNF's shared controls can report a stale press from the menu).
    var k = FlxG.keys.justPressed;
    var pad = FlxG.gamepads.lastActive;
    if (k.LEFT || (pad != null && pad.justPressed.DPAD_LEFT)) move(-1);
    if (k.RIGHT || (pad != null && pad.justPressed.DPAD_RIGHT)) move(1);
    if (k.UP || (pad != null && pad.justPressed.DPAD_UP)) move(-COLS);
    if (k.DOWN || (pad != null && pad.justPressed.DPAD_DOWN)) move(COLS);
    if (k.ENTER || (pad != null && pad.justPressed.A)) openSelected();
    else if (k.ESCAPE || k.BACKSPACE || (pad != null && pad.justPressed.B))
    {
      UISound.play(Back);
      pending = () -> FlxG.switchState(() -> new funkin.ui.mainmenu.MainMenuState());
    }
    var p = FlxG.mouse.getViewPosition();
    for (i in 0...cards.length)
    {
      var b = cards[i].bg;
      if (p.x >= b.x && p.x < b.x + CW && p.y >= b.y && p.y < b.y + CH)
      {
        if (selected != i && FlxG.mouse.justMoved)
        {
          selected = i;
          UISound.play(Hover);
          refreshCards();
        }
        if (FlxG.mouse.justPressed) pressedCard = i;
        // Open only when the press also started on this card (no stale releases from the previous screen).
        if (FlxG.mouse.justReleased && pressedCard == i)
        {
          selected = i;
          openSelected();
        }
      }
    }
    p.put();
  }
}
