package golden.editor;

import flixel.FlxCamera;
import flixel.group.FlxGroup;
import flixel.text.FlxBitmapFont;
import flixel.text.FlxBitmapText;
import flixel.tweens.FlxTween;
import flixel.ui.FlxBar;
import flixel.util.FlxColor;
import funkin.Conductor;
import funkin.data.song.SongData.SongNoteData;
import funkin.graphics.FunkinSprite;
import funkin.play.components.HealthIcon;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.notes.notestyle.NoteStyle;

/**
 * Golden Engine Event System — the gameplay HUD of the preview: FNF's real strumlines with the song's notes
 * scrolling (sustains, note splashes, hold covers), an autoplay bot that hits every note for both sides,
 * the health bar with both icons, and the score / combo, laid out exactly like PlayState's HUD.
 *
 * Everything follows the editor's playhead (`setTime`), so playing, pausing and scrubbing show the song at
 * that exact moment; the chart itself is never changed (the bot only previews it).
 */
class PreviewGameplay extends FlxGroup
{
  public var player:Strumline;
  public var opponent:Strumline;
  public var health:Float = 1.0;
  public var score:Int = 0;
  public var combo:Int = 0;
  public var hits:Int = 0;

  /** Called for every note the bot hits: (isPlayer, direction 0-3, note length ms). */
  public var onHit:Null<(Bool, Int, Float) -> Void> = null;

  var conductor:Conductor;
  var noteStyle:NoteStyle;
  var cam:FlxCamera;
  var healthBarBG:FunkinSprite;
  var healthBar:FlxBar;
  var iconP1:HealthIcon;
  var iconP2:HealthIcon;
  var scoreText:FlxBitmapText;
  var popups:FlxGroup;
  var playerNotes:Array<SongNoteData> = [];
  var opponentNotes:Array<SongNoteData> = [];
  var lastTime:Float = -1;
  var confirmUntil:Array<Array<Float>> = [[0, 0, 0, 0], [0, 0, 0, 0]];

  public function new(cam:FlxCamera, noteStyle:NoteStyle, scrollSpeed:Float)
  {
    super();
    this.cam = cam;
    this.noteStyle = noteStyle;
    conductor = new Conductor();
    // Bot preview: both strumlines are "not the player" so holds are played automatically, like PlayState's
    // bot play mode.
    player = new Strumline(noteStyle, false, scrollSpeed);
    opponent = new Strumline(noteStyle, false, scrollSpeed);
    for (s in [player, opponent])
    {
      s.conductorInUse = conductor;
      s.scrollSpeed = scrollSpeed;
      s.cameras = [cam];
    }
    player.x = FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET;
    opponent.x = Constants.STRUMLINE_X_OFFSET;
    var down = Preferences.downscroll;
    for (s in [player, opponent])
      s.y = down ? FlxG.height - s.height - Constants.STRUMLINE_Y_OFFSET - noteStyle.getStrumlineOffsets()[1] : Constants.STRUMLINE_Y_OFFSET;
    add(opponent);
    add(player);

    healthBarBG = FunkinSprite.create(0, 0, 'healthBar');
    healthBarBG.y = down ? FlxG.height * 0.1 : FlxG.height * 0.9;
    healthBarBG.screenCenter(X);
    healthBarBG.scrollFactor.set(1, 1); // follows the preview HUD camera (it frames the game screen)
    healthBarBG.cameras = [cam];
    add(healthBarBG);
    healthBar = new FlxBar(healthBarBG.x + 4, healthBarBG.y + 4, RIGHT_TO_LEFT, Std.int(healthBarBG.width - 8), Std.int(healthBarBG.height - 8), this, 'health', 0, 2);
    healthBar.scrollFactor.set(1, 1); // follows the preview HUD camera (it frames the game screen)
    healthBar.cameras = [cam];
    add(healthBar);

    scoreText = new FlxBitmapText(0, 0, '', FlxBitmapFont.fromAngelCode(Paths.font("vcr-bmp.png"), Paths.font("vcr-bmp.fnt")));
    scoreText.x = healthBarBG.x + healthBarBG.width - 190;
    scoreText.y = healthBarBG.y + 30;
    scoreText.alignment = RIGHT;
    scoreText.borderStyle = OUTLINE;
    scoreText.borderColor = FlxColor.BLACK;
    scoreText.letterSpacing = -1;
    scoreText.scrollFactor.set(1, 1); // follows the preview HUD camera (it frames the game screen)
    scoreText.cameras = [cam];
    add(scoreText);

    popups = new FlxGroup();
    popups.cameras = [cam];
    add(popups);
  }

  /** The song's characters: health bar colours and icons. */
  public function setCharacters(playerIcon:Dynamic, opponentIcon:Dynamic, playerColor:FlxColor, opponentColor:FlxColor):Void
  {
    healthBar.createFilledBar(opponentColor, playerColor);
    healthBar.updateBar();
    for (ic in [iconP1, iconP2])
      if (ic != null)
      {
        remove(ic, true);
        ic.destroy();
      }
    // the characters' own icon data (as BaseCharacter.initHealthIcon gives PlayState's icons)
    iconP1 = new HealthIcon('bf', 0);
    iconP2 = new HealthIcon('dad', 1);
    iconP1.configure(playerIcon);
    iconP1.flipX = !iconP1.flipX; // BF looks the other way
    iconP2.configure(opponentIcon);
    for (ic in [iconP1, iconP2])
    {
      ic.autoUpdate = false;
      ic.scrollFactor.set(1, 1); // follows the preview HUD camera (it frames the game screen)
      ic.cameras = [cam];
      ic.y = healthBar.y - ic.height / 2;
      add(ic);
    }
    placeIcons();
  }

  /** The chart (raw Golden/FNF notes: t, d 0-7, l, k). Player = lanes 0-3. */
  public function setNotes(raw:Array<Dynamic>):Void
  {
    playerNotes = [];
    opponentNotes = [];
    for (n in raw)
    {
      var d = Std.int(n.d);
      var sn = new SongNoteData(n.t, d % 4, n.l ?? 0.0, n.k ?? '');
      if (d < 4) playerNotes.push(sn);
      else
        opponentNotes.push(sn);
    }
    player.applyNoteData(playerNotes);
    opponent.applyNoteData(opponentNotes);
    lastTime = -1;
  }

  public function setScrollSpeed(v:Float):Void
  {
    player.scrollSpeed = v;
    opponent.scrollSpeed = v;
  }

  /**
   * Show the song at `ms`. Jumps (scrubbing, a new start point) rebuild the HUD at that moment: notes before
   * it are already hit, score / combo / health are what the bot would have by then.
   */
  public function setTime(ms:Float):Void
  {
    var jumped = lastTime < 0 || ms < lastTime - 1 || ms > lastTime + 400;
    conductor.update(ms, false);
    if (jumped)
    {
      player.handleSkippedNotes();
      opponent.handleSkippedNotes();
      hits = 0;
      for (n in playerNotes)
        if (n.time < ms) hits++;
      combo = hits;
      score = hits * 350;
      health = Math.min(2, 1 + hits * Constants.HEALTH_SICK_BONUS);
      confirmUntil = [[0, 0, 0, 0], [0, 0, 0, 0]];
      lastTime = ms;
      return;
    }
    lastTime = ms;
    botHits(player, true, ms);
    botHits(opponent, false, ms);
    // back to the static arrow when a note (or its hold) is over
    for (side in 0...2)
    {
      var s = side == 0 ? player : opponent;
      for (d in 0...4)
        if (confirmUntil[side][d] > 0 && ms >= confirmUntil[side][d])
        {
          confirmUntil[side][d] = 0;
          s.playStatic(NoteDirection.fromInt(d));
        }
    }
  }

  function botHits(s:Strumline, isPlayer:Bool, ms:Float):Void
  {
    for (note in s.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit) continue;
      if (note.strumTime > ms) continue;
      var dir = note.direction;
      var len = note.holdNoteSprite != null ? note.holdNoteSprite.fullSustainLength : 0.0;
      s.hitNote(note, true);
      confirmUntil[isPlayer ? 0 : 1][dir] = note.strumTime + Math.max(len, 0) + 140;
      if (len > 0 && note.holdNoteSprite != null) s.playNoteHoldCover(note.holdNoteSprite);
      if (isPlayer)
      {
        hits++;
        combo++;
        score += 350;
        health = Math.min(2, health + Constants.HEALTH_SICK_BONUS);
        s.playNoteSplash(dir);
        popRating();
      }
      if (onHit != null) onHit(isPlayer, dir, len);
    }
    // holds: keep the arrow lit while the sustain plays
    for (h in s.holdNotes.members)
      if (h != null && h.alive && h.hitNote && !h.missedNote && ms >= h.strumTime && ms < h.strumTime + h.fullSustainLength)
        s.holdConfirm(h.noteDirection);
  }

  /** "Sick!" and the combo number, like PlayState's pop-ups (on the HUD camera of the preview). */
  function popRating():Void
  {
    var rating = noteStyle.buildJudgementSprite('sick');
    if (rating != null)
    {
      rating.x = FlxG.width * 0.474 - rating.width / 2;
      rating.y = FlxG.height * 0.45 - 60 - rating.height / 2;
      rating.acceleration.y = 550;
      rating.velocity.y -= FlxG.random.int(140, 175);
      rating.scrollFactor.set(1, 1); // follows the preview HUD camera (it frames the game screen)
      rating.cameras = [cam];
      popups.add(rating);
      FlxTween.tween(rating, {alpha: 0}, 0.2, {startDelay: 0.3, onComplete: _ -> {
        popups.remove(rating, true);
        rating.destroy();
      }});
    }
    if (combo < 10) return;
    var digits = Std.string(combo).split('');
    for (i in 0...digits.length)
    {
      var num = noteStyle.buildComboNumSprite(Std.parseInt(digits[i]));
      if (num == null) continue;
      num.x = FlxG.width * 0.507 - 36 * (digits.length - i) - 65;
      num.y = FlxG.height * 0.44;
      num.acceleration.y = FlxG.random.int(250, 300);
      num.velocity.y -= FlxG.random.int(130, 150);
      num.scrollFactor.set(1, 1); // follows the preview HUD camera (it frames the game screen)
      num.cameras = [cam];
      popups.add(num);
      FlxTween.tween(num, {alpha: 0}, 0.2, {startDelay: 0.4, onComplete: _ -> {
        popups.remove(num, true);
        num.destroy();
      }});
    }
    // keep the pop-up layer small during long songs
    while (popups.members.length > 40)
    {
      var o = popups.members[0];
      popups.remove(o, true);
      if (o != null) o.destroy();
    }
  }

  function placeIcons():Void
  {
    if (iconP1 == null) return;
    var k = (2 - health) / 2;
    var cx = healthBar.x + healthBar.width * k;
    iconP1.x = cx - 26;
    iconP2.x = cx - iconP2.width + 26;
    @:privateAccess iconP1.updateHealthIcon(health);
    @:privateAccess iconP2.updateHealthIcon(2 - health);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    placeIcons();
    scoreText.text = 'Score: $score';
  }
}
