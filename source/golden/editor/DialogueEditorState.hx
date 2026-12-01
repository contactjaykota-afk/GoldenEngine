package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.dialogue.ConversationRegistry;
import funkin.data.dialogue.DialogueBoxRegistry;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.data.song.SongRegistry;
import funkin.modding.events.ScriptEvent;
import funkin.play.cutscene.dialogue.DialogueBox;
import funkin.play.cutscene.dialogue.Speaker;
import golden.editor.EditorUI;
import golden.editor.PsychBox;

using StringTools;

/**
 * Golden Engine — Dialogue Editor (Psych Engine DialogueEditorState layout, user reference 2026-11-30).
 * Writes FNF's own conversation files (data/dialogue/conversations/<id>.json, played by
 * funkin.play.cutscene.dialogue.Conversation): each line has a speaker + animation, a dialogue box +
 * animation, its text (pages split with "|") and a typing speed. The preview uses the real FNF speaker
 * portraits and speech boxes. A conversation can be linked to a song (data/golden/songdialogue.json,
 * golden.GoldenDialogue) so it plays before the countdown.
 */
class DialogueEditorState extends GoldenEditorState
{
  var convId:String = 'new-dialogue';
  var conv:Dynamic;
  var line:Int = 0;
  /** Song this conversation plays before ('' = none) and whether only in Story Mode. */
  var song:String = '';
  var storyOnly:Bool = false;

  var backdrop:FlxSprite;
  var speaker:Null<Speaker> = null;
  var speakerId:String = '';
  var dbox:Null<DialogueBox> = null;
  var dboxId:String = '';
  var page:Int = 0;

  var topText:FlxText;
  var lineText:FlxText;
  var animText:FlxText;
  var lineBox:PsychBox;

  public function new()
  {
    super('Dialogue Editor');
    animCache.clear(); // speakers / boxes may have changed since the last visit
  }

  override function floatingUI():Bool
    return true;

  override function floatTools():Bool
    return false;

  override function showShortcutHelp():Bool
    return false;

  // the preview is the dialogue at its real size: no pan / zoom
  override public function mouseInWorkspace():Bool
    return false;

  override function buildEditor():Void
  {
    camWorld.zoom = 1;
    camWorld.scroll.set(0, 0);
    backdrop = new FlxSprite().makeGraphic(1, 1, 0xFFFFFFFF);
    backdrop.origin.set(0, 0);
    backdrop.scale.set(FlxG.width, FlxG.height);
    add(backdrop);
    newConversation();

    // Psych: help line on top, Line / Animation counters under it
    topText = ui(new FlxText(10, 10, FlxG.width - 340, 'Press O to remove the current dialogue line, Press P to add another line after the current one.', 16));
    topText.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);
    lineText = ui(new FlxText(10, 40, FlxG.width - 340, '', 24));
    lineText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);
    animText = ui(new FlxText(10, 72, FlxG.width - 340, '', 24));
    animText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);

    // the "Dialogue Line" box (top-right)
    var b = lineBox = box(new PsychBox('dialogue', FlxG.width - 310, 10, 300, 300, ['Dialogue Line', 'Conversation']));
    b.onTab = v -> trace('[GOLDEN EDITOR] Dialogue Editor: tab "$v"');
    b.label('Dialogue Line', 10, 6, 'Character:');
    b.field('Dialogue Line', 10, 22, 160, () -> cur().speaker ?? '', v -> setSpeaker(v.trim()), 'Character');
    b.dropdown('Dialogue Line', 172, 22, 18, () -> SpeakerRegistry.instance.listEntryIds(), () -> cur().speaker ?? '', v -> setSpeaker(v), 'Character list');
    b.label('Dialogue Line', 200, 6, 'Interval/Speed:');
    b.stepper('Dialogue Line', 200, 22, 60, () -> cur().speed ?? 1.0, v -> edit(() -> cur().speed = Math.round(v * 100) / 100), 0.1, 0.1, 5, 'Speed');
    b.label('Dialogue Line', 10, 50, 'Box:');
    b.field('Dialogue Line', 10, 66, 160, () -> cur().box ?? '', v -> setBox(v.trim()), 'Box');
    b.dropdown('Dialogue Line', 172, 66, 18, () -> DialogueBoxRegistry.instance.listEntryIds(), () -> cur().box ?? '', v -> setBox(v), 'Box list');
    b.check('Dialogue Line', 200, 66, 'Angry Textbox', () -> isAngry(), v -> setAngry(v));
    b.label('Dialogue Line', 10, 94, 'Box animation:');
    b.dropdown('Dialogue Line', 10, 110, 180, () -> boxAnims(cur().box), () -> cur().boxAnimation ?? '', v -> edit(() -> cur().boxAnimation = v), 'Box animation');
    b.label('Dialogue Line', 10, 138, 'Text: ("|" = next page)');
    b.field('Dialogue Line', 10, 154, 280, () -> (cur().text : Array<String>).join(' | '), v -> edit(() ->
    {
      var pages = [for (p in v.split('|')) if (p.trim() != '') p.trim()];
      cur().text = pages.length > 0 ? pages : [''];
      page = 0;
    }), 'Text');
    b.button('Dialogue Line', 10, 186, 136, 'Replay Line', () -> showLine(true), 'Type the line again (Enter: next page)');
    b.button('Dialogue Line', 154, 186, 136, 'Test in Song', testInSong, 'Save, link it to the song in Conversation and play the song');
    b.dropButton('Dialogue Line', 10, 222, 136, 'Load Dialogue', () -> ['+ New dialogue'].concat(ConversationRegistry.instance.listEntryIds()),
      v -> confirmDiscard(() -> v == '+ New dialogue' ? newConversation() : loadConversation(v)), null, 'Open a conversation (data/dialogue/conversations)');
    b.button('Dialogue Line', 154, 222, 136, 'Save Dialogue', doSave, 'Save into the target mod (Ctrl+S)');
    b.liveLabel('Dialogue Line', 10, 256, 280, () -> 'Saving into: ' + (EditorFiles.target() ?? '(no mod)'), 0xFFCFCFCF);

    // Conversation tab
    b.label('Conversation', 10, 6, 'Dialogue file (id):');
    b.field('Conversation', 10, 22, 180, () -> convId, v ->
    {
      var id = EditorFiles.safeId(v);
      if (id != '') convId = id;
      changed();
    }, 'Dialogue id');
    b.label('Conversation', 10, 50, 'Background colour (#AARRGGBB):');
    b.field('Conversation', 10, 66, 120, () -> conv.backdrop?.color ?? '#00000000', v -> edit(() -> backdropRec().color = v.trim()), 'Background colour');
    b.label('Conversation', 150, 50, 'Fade (s):');
    b.stepper('Conversation', 150, 66, 60, () -> conv.backdrop?.fadeTime ?? 0.0, v -> edit(() -> backdropRec().fadeTime = Math.max(0, v)), 0.5, 0, 10, 'Backdrop fade');
    b.label('Conversation', 10, 94, 'Music (music/<key>, empty = none):');
    b.field('Conversation', 10, 110, 180, () -> conv.music?.asset ?? '', v -> edit(() ->
    {
      var k = v.trim();
      if (k == '') Reflect.deleteField(conv, 'music');
      else
      {
        if (conv.music == null) conv.music = {asset: k, fadeTime: 1.0, looped: true};
        conv.music.asset = k;
      }
    }), 'Music');
    b.check('Conversation', 200, 110, 'Looped', () -> conv.music?.looped == true, v -> edit(() -> if (conv.music != null) conv.music.looped = v));
    b.label('Conversation', 10, 138, 'Ending:');
    b.dropdown('Conversation', 10, 154, 100, () -> ['fade', 'none'], () -> conv.outro?.type ?? 'none', v -> edit(() ->
    {
      var o:Dynamic = v == 'fade' ? ({type: 'fade', fadeTime: 1.0} : Dynamic) : ({type: 'none'} : Dynamic);
      conv.outro = o;
    }), 'Ending');
    b.label('Conversation', 10, 182, 'Play before song:');
    b.dropdown('Conversation', 10, 198, 180, () -> ['(none)'].concat(SongRegistry.instance.listEntryIds()), () -> song == '' ? '(none)' : song, v -> edit(() ->
    {
      song = v == '(none)' ? '' : v;
    }), 'Song');
    b.check('Conversation', 10, 228, 'Story Mode only', () -> storyOnly, v -> edit(() -> storyOnly = v));
    b.liveLabel('Conversation', 10, 256, 280, () -> '${(conv.dialogue : Array<Dynamic>).length} lines', 0xFFCFCFCF);

    resetHistory();
    trace('[GOLDEN EDITOR] Dialogue Editor: ready ("$convId")');
  }

  // ---- data

  function cur():Dynamic
  {
    var d:Array<Dynamic> = conv.dialogue;
    if (d.length == 0) d.push(newLine(null));
    line = Std.int(Math.max(0, Math.min(d.length - 1, line)));
    return d[line];
  }

  function backdropRec():Dynamic
  {
    if (conv.backdrop == null) conv.backdrop = {type: 'solid', color: '#00000000', fadeTime: 0.0};
    return conv.backdrop;
  }

  /** A new line: copies the speaker / box of `like` (the line before), FNF defaults otherwise. */
  static function newLine(like:Null<Dynamic>):Dynamic
    return {
      speaker: like?.speaker ?? 'bf-pixel',
      speakerAnimation: like?.speakerAnimation ?? 'talk',
      box: like?.box ?? 'roses',
      boxAnimation: like?.boxAnimation ?? 'speaking',
      text: ['Type the dialogue here.'],
      speed: like?.speed ?? 1.0
    };

  /** Animation names in a speaker / box JSON (data/dialogue/<folder>/<id>.json). */
  static function animNames(folder:String, id:Null<String>):Array<String>
  {
    if (id == null || id == '') return [];
    var key = '$folder/$id';
    var hit = animCache.get(key);
    if (hit != null) return hit;
    var names:Array<String> = [];
    var p = Paths.json('dialogue/$folder/$id');
    if (Assets.exists(p))
    {
      try
      {
        var d:Dynamic = haxe.Json.parse(Assets.getText(p));
        var a:Array<Dynamic> = d.animations ?? [];
        names = [for (x in a) Std.string(x.name)];
      }
      catch (e:Dynamic) {}
    }
    animCache.set(key, names);
    return names;
  }

  /** Animation names per speaker / box (read once; the editor shows them every frame). */
  static var animCache:Map<String, Array<String>> = [];

  function speakerAnims():Array<String>
    return animNames('speakers', cur().speaker);

  function boxAnims(id:Null<String>):Array<String>
    return animNames('boxes', id);

  function angryAnim():Null<String>
  {
    for (a in boxAnims(cur().box))
      if (a.toLowerCase().indexOf('angry') >= 0 || a.toLowerCase().indexOf('mad') >= 0) return a;
    return null;
  }

  function isAngry():Bool
  {
    var a = angryAnim();
    return a != null && cur().boxAnimation == a;
  }

  function setAngry(v:Bool):Void
  {
    var a = angryAnim();
    if (a == null)
    {
      notify('Box "${cur().box}" has no angry animation (the Roses box has "angrySenpai").', 0xFFFFB347);
      lineBox.refresh();
      return;
    }
    var anims = boxAnims(cur().box);
    edit(() -> cur().boxAnimation = v ? a : (anims.contains('speaking') ? 'speaking' : (anims.length > 0 ? anims[0] : 'idle')));
  }

  function setSpeaker(id:String):Void
  {
    if (id == '' || !SpeakerRegistry.instance.hasEntry(id))
    {
      notify('Speaker "$id" not found (data/dialogue/speakers).', 0xFFFF5C5C);
      lineBox.refresh();
      return;
    }
    edit(() ->
    {
      cur().speaker = id;
      var anims = animNames('speakers', id);
      if (!anims.contains(cur().speakerAnimation)) cur().speakerAnimation = anims.contains('talk') ? 'talk' : (anims.length > 0 ? anims[0] : 'talk');
    });
  }

  function setBox(id:String):Void
  {
    if (id == '' || !DialogueBoxRegistry.instance.hasEntry(id))
    {
      notify('Box "$id" not found (data/dialogue/boxes).', 0xFFFF5C5C);
      lineBox.refresh();
      return;
    }
    edit(() ->
    {
      cur().box = id;
      var anims = animNames('boxes', id);
      if (!anims.contains(cur().boxAnimation)) cur().boxAnimation = anims.contains('speaking') ? 'speaking' : (anims.length > 0 ? anims[0] : 'idle');
    });
  }

  function edit(fn:Void->Void):Void
  {
    fn();
    changed();
    lineBox?.refresh();
  }

  function newConversation():Void
  {
    var n = 1;
    while (ConversationRegistry.instance.hasEntry('dialogue$n'))
      n++;
    convId = 'dialogue$n';
    conv = {
      version: '1.0.0',
      backdrop: {type: 'solid', color: '#BFB3DFD8', fadeTime: 1.0},
      outro: {type: 'fade', fadeTime: 1.0},
      dialogue: [newLine(null)]
    };
    line = 0;
    song = '';
    storyOnly = false;
    resetHistory();
    lineBox?.refresh();
    refreshPreview();
    trace('[GOLDEN EDITOR] Dialogue Editor: new dialogue "$convId"');
  }

  function loadConversation(id:String):Void
  {
    var p = Paths.json('dialogue/conversations/$id');
    try
      conv = haxe.Json.parse(Assets.getText(p))
    catch (e:Dynamic)
    {
      notify('Could not read $p: $e', 0xFFFF5C5C);
      return;
    }
    if (conv.dialogue == null) conv.dialogue = [];
    convId = id;
    line = 0;
    // the song this conversation is linked to (if any)
    song = '';
    storyOnly = false;
    golden.GoldenDialogue.clearCache();
    var links:Dynamic = golden.GoldenDialogue.links();
    for (s in Reflect.fields(links))
    {
      var e:Dynamic = Reflect.field(links, s);
      if (e?.conversation == id)
      {
        song = s;
        storyOnly = e.storyOnly == true;
      }
    }
    resetHistory();
    lineBox?.refresh();
    refreshPreview();
    trace('[GOLDEN EDITOR] Dialogue Editor: opened "$id" (${(conv.dialogue : Array<Dynamic>).length} lines)');
  }

  function confirmDiscard(fn:Void->Void):Void
  {
    if (!dirty) fn();
    else
      openSubState(new golden.ui.GoldenDialogs.GoldenConfirmSubState('Discard unsaved changes to "$convId"?', fn));
  }

  override function serialize():String
    return haxe.Json.stringify({id: convId, conv: conv, line: line, song: song, storyOnly: storyOnly});

  override function deserialize(s:String):Void
  {
    var d:Dynamic = haxe.Json.parse(s);
    convId = d.id;
    conv = d.conv;
    line = d.line;
    song = d.song;
    storyOnly = d.storyOnly;
    lineBox?.refresh();
  }

  override function save():Null<String>
  {
    var d:Array<Dynamic> = conv.dialogue;
    if (d.length == 0) return 'A dialogue needs at least one line.';
    for (i in 0...d.length)
    {
      if (!SpeakerRegistry.instance.hasEntry(d[i].speaker)) return 'Line ${i + 1}: speaker "${d[i].speaker}" does not exist.';
      if (!DialogueBoxRegistry.instance.hasEntry(d[i].box)) return 'Line ${i + 1}: box "${d[i].box}" does not exist.';
    }
    var mod = EditorFiles.target();
    var err = EditorFiles.saveJson(EditorFiles.modPath('data/dialogue/conversations/$convId.json', mod), conv);
    if (err != null) return err;
    // song link (merged with the mod's existing file)
    var lp = EditorFiles.modPath('data/golden/songdialogue.json', mod);
    var links:Dynamic = EditorFiles.exists(lp) ? (EditorFiles.loadJson(lp) ?? {}) : {};
    for (s in Reflect.fields(links))
    {
      var e:Dynamic = Reflect.field(links, s);
      if (e?.conversation == convId && s != song) Reflect.deleteField(links, s);
    }
    if (song != '') Reflect.setField(links, song, {conversation: convId, storyOnly: storyOnly});
    err = EditorFiles.saveJson(lp, links);
    if (err != null) return err;
    golden.GoldenDialogue.clearCache();
    EditorFiles.reloadGameContent();
    trace('[GOLDEN EDITOR] Dialogue Editor: saved "$convId" (${d.length} lines, registered: ${ConversationRegistry.instance.hasEntry(convId)}'
      + (song != '' ? ', plays before $song' : '') + ')');
    return null;
  }

  function testInSong():Void
  {
    if (song == '')
    {
      lineBox.selectTab('Conversation');
      notify('Pick "Play before song" in the Conversation tab first.', 0xFFFFB347);
      return;
    }
    doSave();
    if (dirty) return; // the save failed (message shown)
    var s = SongRegistry.instance.fetchEntry(song);
    if (s == null) return;
    leaving = true;
    var diff = s.listDifficulties()[0] ?? 'normal';
    trace('[GOLDEN EDITOR] Dialogue Editor: testing "$convId" before $song ($diff)');
    golden.studio.GoldenStudio.editorReturn = () -> FlxG.switchState(() -> new DialogueEditorState());
    funkin.ui.transition.LoadingState.loadPlayState({targetSong: s, targetDifficulty: diff, practiceMode: true}, true);
  }

  // ---- lines (Psych keys: A / D line, W / S animation, O remove, P add)

  function goLine(d:Int):Void
  {
    var n = (conv.dialogue : Array<Dynamic>).length;
    line = (line + d + n) % n;
    page = 0;
    trace('[GOLDEN EDITOR] Dialogue Editor: line ' + (line + 1) + ' of ' + n);
    lineBox.refresh();
    showLine(true);
  }

  function cycleAnim(d:Int):Void
  {
    var anims = speakerAnims();
    if (anims.length == 0) return;
    var i = anims.indexOf(cur().speakerAnimation);
    var a = anims[(i + d + anims.length) % anims.length];
    edit(() -> cur().speakerAnimation = a);
    trace('[GOLDEN EDITOR] Dialogue Editor: line ${line + 1} animation "$a"');
  }

  function addLine():Void
  {
    var d:Array<Dynamic> = conv.dialogue;
    d.insert(line + 1, newLine(cur()));
    line++;
    page = 0;
    changed();
    lineBox.refresh();
    trace('[GOLDEN EDITOR] Dialogue Editor: line ${line + 1} added (${d.length} lines)');
  }

  function removeLine():Void
  {
    var d:Array<Dynamic> = conv.dialogue;
    if (d.length <= 1)
    {
      notify('A dialogue needs at least one line.', 0xFFFFB347);
      return;
    }
    d.splice(line, 1);
    if (line >= d.length) line = d.length - 1;
    page = 0;
    changed();
    lineBox.refresh();
    trace('[GOLDEN EDITOR] Dialogue Editor: line removed (${d.length} lines)');
  }

  override function editorKeys():Void
  {
    if (FlxG.keys.justPressed.A) goLine(-1);
    else if (FlxG.keys.justPressed.D) goLine(1);
    else if (FlxG.keys.justPressed.W) cycleAnim(-1);
    else if (FlxG.keys.justPressed.S && !FlxG.keys.pressed.CONTROL) cycleAnim(1);
    else if (FlxG.keys.justPressed.O) removeLine();
    else if (FlxG.keys.justPressed.P) addLine();
    else if (FlxG.keys.justPressed.ENTER)
    {
      // next page of the line (FNF: each click shows the next text page)
      var pages:Array<String> = cur().text;
      if (dbox != null && @:privateAccess dbox.textDisplay.text.length < (pages[page] ?? '').length) dbox.skip();
      else
      {
        page = (page + 1) % pages.length;
        showLine(false);
      }
    }
  }

  // ---- preview: the real FNF speaker portrait and speech box

  override function rebuildPreview():Void
  {
    if (backdrop == null) return;
    var col:String = conv.backdrop?.color ?? '#00000000';
    var c = FlxColor.fromString(col) ?? 0x00000000;
    // Psych's grey editor background under the conversation's backdrop colour
    var base:FlxColor = 0xFF4A4A4A;
    var a = c.alphaFloat;
    backdrop.color = FlxColor.fromRGBFloat(base.redFloat * (1 - a) + c.redFloat * a, base.greenFloat * (1 - a) + c.greenFloat * a,
      base.blueFloat * (1 - a) + c.blueFloat * a);
    showLine(false);
  }

  function showLine(restart:Bool):Void
  {
    if (conv == null || backdrop == null) return;
    var e = cur();
    var sid:String = e.speaker ?? '';
    if (sid != speakerId)
    {
      if (speaker != null)
      {
        remove(speaker, true);
        speaker.destroy();
        speaker = null;
      }
      speakerId = sid;
      if (SpeakerRegistry.instance.hasEntry(sid))
      {
        try
        {
          speaker = new Speaker(sid);
          speaker.onCreate(new ScriptEvent(CREATE, false));
          speaker.cameras = [camWorld];
          insert(members.indexOf(backdrop) + 1, speaker);
        }
        catch (err:Dynamic)
        {
          trace('[GOLDEN EDITOR] Dialogue Editor: speaker "$sid" failed: $err');
          speaker = null;
        }
      }
    }
    var bid:String = e.box ?? '';
    if (bid != dboxId)
    {
      if (dbox != null)
      {
        remove(dbox, true);
        dbox.destroy();
        dbox = null;
      }
      dboxId = bid;
      if (DialogueBoxRegistry.instance.hasEntry(bid))
      {
        try
        {
          dbox = new DialogueBox(bid);
          dbox.onCreate(new ScriptEvent(CREATE, false));
          dbox.cameras = [camWorld];
          insert(members.indexOf(backdrop) + (speaker != null ? 2 : 1), dbox);
        }
        catch (err:Dynamic)
        {
          trace('[GOLDEN EDITOR] Dialogue Editor: box "$bid" failed: $err');
          dbox = null;
        }
      }
      restart = true;
    }
    if (speaker != null && e.speakerAnimation != null) speaker.playAnimation(e.speakerAnimation, true);
    if (dbox != null)
    {
      if (e.boxAnimation != null) dbox.playAnimation(e.boxAnimation, true);
      dbox.speed = e.speed ?? 1.0;
      var pages:Array<String> = e.text ?? [''];
      if (page >= pages.length) page = 0;
      dbox.setText(pages[page] ?? '');
    }
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (conv == null || lineText == null) return;
    var n = (conv.dialogue : Array<Dynamic>).length;
    var anims = speakerAnims();
    var ai = anims.indexOf(cur().speakerAnimation);
    lineText.text = 'Line: (${line + 1} / $n) - Press A or D to scroll';
    animText.text = 'Animation: ${cur().speakerAnimation} (${ai + 1} / ${anims.length}) - Press W or S to scroll';
  }

  override function destroy():Void
  {
    // own instances (not the registry's shared ones): safe to destroy with the state
    speaker = null;
    dbox = null;
    super.destroy();
  }
}
