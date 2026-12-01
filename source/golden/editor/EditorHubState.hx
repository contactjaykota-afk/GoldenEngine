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
    list.push({name: 'Event System', description: 'Camera moves, effects and text on a song timeline, and the cutscene before the song.', open: () -> FlxG.switchState(() -> new golden.editor.EventSystemState())});
    list.push({name: 'Song Lighting', description: 'Light a song: dark areas, glowing lights (even a swinging light bulb), shadows under the characters.', open: () -> FlxG.switchState(() -> new golden.editor.SongLightingState())});
    list.push({name: 'Game Over Editor', description: 'Change the Game Over screen: music, pictures, retry button.', open: () -> FlxG.switchState(() -> new golden.editor.GameOverEditorState())});
    list.push({name: 'Week Editor', description: 'Make Story Mode weeks: songs, characters, unlocks.', open: () -> FlxG.switchState(() -> new golden.editor.WeekEditorState())});
    list.push({name: 'Dialogue Editor', description: 'Write dialogue: speakers, speech boxes, text, and the song it plays before.', open: () -> FlxG.switchState(() -> new golden.editor.DialogueEditorState())});
    list.push({name: 'Note Skin Editor', description: 'Make note skins, even from one note picture.', open: () -> FlxG.switchState(() -> new golden.editor.NoteSkinEditorState())});
    list.push({name: 'Main Menu Editor', description: 'Change the main menu: background, logo, buttons, colours.', open: () -> FlxG.switchState(() -> new golden.editor.MainMenuEditorState())});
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
      case 'Song Lighting': healthIcon('parents');
      case 'Dialogue Editor': healthIcon('senpai');
      case 'Note Skin Editor': noteFrame('noteUp');
      case 'Main Menu Editor': image('menuBG');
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

  /** Card to select when the hub opens next (e.g. coming back from the Chart Editor). */
  public static var selectNext:Null<String> = null;

  static inline var COLS:Int = 4;
  static inline var CW:Int = 296;
  static inline var CH:Int = 104;

  static final CATEGORIES:Array<String> = ['CHARACTERS AND ART', 'LEVEL AND GAMEPLAY', 'STORY AND PRESENTATION', 'DEVELOPMENT'];

  static final ORDER:Array<String> = [
    'Character Editor', 'Animation Studio', 'Note Skin Editor', 'Stage Editor', 'Chart Editor', 'Event System', 'Week Editor', 'Song Lighting', 'Dialogue Editor',
    'Game Over Editor', 'Main Menu Editor', 'Script Editor', '3D Model Viewer', 'Mod Asset Manager', 'Stage Editor (FNF)', 'Offset Editor (FNF)'
  ];

  static function categoryOf(name:String):Int
  {
    return switch (name)
    {
      case 'Character Editor' | 'Animation Studio' | 'Note Skin Editor': 0;
      case 'Stage Editor' | 'Chart Editor' | 'Event System': 1;
      case 'Week Editor' | 'Song Lighting' | 'Dialogue Editor' | 'Game Over Editor' | 'Main Menu Editor': 2;
      default: 3;
    }
  }

  var cardPos:Array<{col:Int, row:Int, h:Int}> = [];
  var cardW:Int = CW;

  override function create():Void
  {
    super.create();
    FlxG.mouse.visible = true;
    FlxG.stage.addEventListener(openfl.events.MouseEvent.MOUSE_DOWN, onMouseDownEvent);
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
    // Editors grouped by what they are for: one column per category.
    var all = entries();
    list = [];
    var colX = 24.0;
    var colW = Std.int((FlxG.width - 48 - 3 * 12) / 4);
    for (ci in 0...CATEGORIES.length)
    {
      var cat = CATEGORIES[ci];
      var members = all.filter(e -> categoryOf(e.name) == ci);
      members.sort((a, b) -> ORDER.indexOf(a.name) - ORDER.indexOf(b.name));
      var head = EditorUI.text(colX, 96, colW, cat, 15, EditorUI.ACCENT);
      add(head);
      add(EditorUI.rect(colX, 116, colW, 2, 0x66FFC83D));
      var cy = 124.0;
      var row = 0;
      for (e in members)
      {
        var small = e.name.indexOf('(FNF)') >= 0; // classic FNF tools: smaller cards
        var ch = small ? 56 : CH;
        var bg = EditorUI.rect(colX, cy, colW, ch, EditorUI.PANEL);
        bg.alpha = 0.92;
        add(bg);
        var icon = iconFor(e.name);
        var tx = colX + 12.0;
        if (icon != null)
        {
          var isz = small ? 40 : 62;
          var k = Math.min(isz / icon.frameWidth, isz / icon.frameHeight);
          icon.scale.set(k, k);
          icon.updateHitbox();
          icon.x = colX + 8 + (isz + 4 - icon.width) / 2;
          icon.y = cy + (ch - icon.height) / 2;
          icon.antialiasing = true;
          add(icon);
          tx = colX + isz + 18;
        }
        var title = EditorUI.text(tx, cy + (small ? 8 : 10), Std.int(colX + colW - 10 - tx), e.name, small ? 14 : 17, EditorUI.TEXT);
        add(title);
        var desc = EditorUI.text(tx, title.y + title.height + 2, Std.int(colX + colW - 10 - tx), e.description, small ? 11 : 12, EditorUI.MUTED);
        add(desc);
        if (!small)
        {
          var open = EditorUI.text(colX + colW - 70, cy + ch - 20, 62, 'OPEN >', 12, EditorUI.ACCENT);
          open.alignment = RIGHT;
          add(open);
        }
        cards.push({bg: bg, title: title, desc: desc, icon: icon});
        cardPos.push({col: ci, row: row, h: ch});
        EditorUI.mapLog('card:${e.name}', colX, cy, colW, ch);
        list.push(e);
        cy += ch + 8;
        row++;
      }
      colX += colW + 12;
    }
    cardW = colW;
    selected = Std.int(Math.min(lastSelected, list.length - 1));
    if (selectNext != null)
    {
      for (i in 0...list.length)
        if (list[i].name == selectNext) selected = i;
      trace('[GOLDEN EDITOR] Editors hub: "${list[selected].name}" selected (coming back from it)');
      selectNext = null;
    }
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

  /** Up/Down within a category column, Left/Right to the next column (same row or its last card). */
  function move(d:Int):Void
  {
    var cur = cardPos[selected];
    var target = -1;
    if (d == -1 || d == 1)
    {
      var col = (cur.col + d + CATEGORIES.length) % CATEGORIES.length;
      var best = -1;
      for (i in 0...cardPos.length)
        if (cardPos[i].col == col && (best < 0 || Math.abs(cardPos[i].row - cur.row) < Math.abs(cardPos[best].row - cur.row))) best = i;
      target = best;
    }
    else
    {
      var dir = d < 0 ? -1 : 1;
      for (i in 0...cardPos.length)
        if (cardPos[i].col == cur.col && cardPos[i].row == cur.row + dir) target = i;
    }
    if (target < 0) return;
    selected = target;
    UISound.play(Scroll);
    refreshCards();
  }

  var openReason:String = '?';

  function openSelected():Void
  {
    lastSelected = selected;
    UISound.play(Confirm);
    trace('[GOLDEN EDITOR] Opening ${list[selected].name} (by $openReason)');
    // The menu music stops while editing (it starts again on the main menu).
    if (FlxG.sound.music != null && FlxG.sound.music.playing)
    {
      FlxG.sound.music.stop();
      trace('[GOLDEN EDITOR] Menu music stopped');
    }
    pending = list[selected].open;
  }

  var lastFrameStamp:Float = -1;

  /** Diagnostics (UI map on): every mouse button / key edge the hub sees, and slow frames. */
  function logInput():Void
  {
    if (!EditorUI.uiMapOn()) return;
    var now = haxe.Timer.stamp();
    if (lastFrameStamp > 0 && now - lastFrameStamp > 0.1) trace('[GOLDEN EDITOR] Editors hub: slow frame ${Math.round((now - lastFrameStamp) * 1000)} ms');
    lastFrameStamp = now;
    var m = FlxG.mouse;
    if (m.justPressed) trace('[GOLDEN EDITOR] Editors hub: mouse down at ${Std.int(m.viewX)},${Std.int(m.viewY)} (armed $armed)');
    if (m.justReleased) trace('[GOLDEN EDITOR] Editors hub: mouse up at ${Std.int(m.viewX)},${Std.int(m.viewY)} (armed $armed)');
    var keys = FlxG.keys.getIsDown().filter(k -> k.justPressed).map(k -> k.ID.toString());
    if (keys.length > 0) trace('[GOLDEN EDITOR] Editors hub: key down ${keys.join(", ")} (armed $armed)');
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    logInput();
    if (leaving) return;
    // Ignore input until the key/button that opened the hub is released (FNF controls are polled lazily,
    // so poll them while waiting or a stale "just pressed" would fire later).
    if (!armed)
    {
      // Accept input only once the hub has been drawn at least once: the first draw uploads every card
      // picture (about 1 s with software rendering), and presses made before the screen is visible must
      // not act on it (they were merged, lost or acted on the wrong card).
      if (framesDrawn > 0 && !FlxG.keys.pressed.ENTER && !FlxG.keys.pressed.SPACE && !FlxG.mouse.pressed)
      {
        armed = true;
        trace('[GOLDEN EDITOR] Editors hub ready for input');
      }
      mouseDownSeen = false; // only presses made once the hub accepts input count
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
    if (k.ENTER || (pad != null && pad.justPressed.A))
    {
      openReason = k.ENTER ? 'Enter key' : 'gamepad A';
      openSelected();
    }
    else if (k.ESCAPE || k.BACKSPACE || (pad != null && pad.justPressed.B))
    {
      UISound.play(Back);
      pending = () -> FlxG.switchState(() -> new funkin.ui.mainmenu.MainMenuState());
    }
    var p = FlxG.mouse.getViewPosition();
    for (i in 0...cards.length)
    {
      var b = cards[i].bg;
      if (p.x >= b.x && p.x < b.x + cardW && p.y >= b.y && p.y < b.y + cardPos[i].h)
      {
        if (selected != i && FlxG.mouse.justMoved)
        {
          selected = i;
          UISound.play(Hover);
          refreshCards();
        }
        // A press seen by the mouse-down listener counts too: when a frame is slow (the hub's first frame
        // uploads all card pictures, about 1 s on software rendering) a quick click's press and release
        // are processed in the same frame and Flixel never reports the press as "just pressed".
        if (FlxG.mouse.justPressed || mouseDownSeen) pressedCard = i;
        // Open only when the press also started on this card (no stale releases from the previous screen).
        if (FlxG.mouse.justReleased && pressedCard == i)
        {
          openReason = 'mouse click at ${Std.int(p.x)},${Std.int(p.y)}';
          selected = i;
          openSelected();
        }
      }
    }
    mouseDownSeen = false;
    p.put();
  }

  var framesDrawn:Int = 0;

  override function draw():Void
  {
    super.draw();
    framesDrawn++;
  }

  /** Set by a real mouse-down event in this screen (see update). Never set by the click that opened the hub. */
  var mouseDownSeen:Bool = false;

  function onMouseDownEvent(_):Void
    mouseDownSeen = true;

  override function destroy():Void
  {
    FlxG.stage.removeEventListener(openfl.events.MouseEvent.MOUSE_DOWN, onMouseDownEvent);
    super.destroy();
  }
}
