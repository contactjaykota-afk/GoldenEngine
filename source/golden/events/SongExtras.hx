package golden.events;

import flixel.FlxSprite;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;

/**
 * Golden Engine — extra characters and stage props for a song (Event System, saved in
 * data/golden/events/<song>.json as "characters" and "props"):
 *
 *   "characters": [{ "id": "pico", "x": 400, "y": 750, "scale": 1, "flipX": false, "layer": "behind" | "front",
 *                    "start": 0, "end": -1, "sings": "none" | "player" | "opponent" }]
 *   "props":      [{ "image": "myprop", "x": 0, "y": 0, "scale": 1, "angle": 0, "scroll": 1, "alpha": 1,
 *                    "layer": "behind" | "front", "start": 0, "end": -1 }]
 *
 * x/y of a character = its feet (bottom centre) in stage space. start/end in ms (end < 0 = whole song).
 * Characters dance on beats and, with "sings", copy the player's or opponent's sing animations.
 * Used by gameplay (GoldenFxModule) and by the Event System preview, so both show the same thing.
 */
class SongExtras
{
  public var chars:Array<{data:Dynamic, c:BaseCharacter}> = [];
  public var props:Array<{data:Dynamic, s:FlxSprite}> = [];

  var stage:Stage;
  var sang:Map<String, Bool> = [];

  public function new(stage:Stage)
    this.stage = stage;

  static function num(d:Dynamic, f:String, def:Float):Float
  {
    var v:Dynamic = Reflect.field(d, f);
    return v == null ? def : Std.parseFloat(Std.string(v));
  }

  function zFor(layer:String):Int
  {
    var lo = 1000, hi = 0;
    for (c in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
      if (c != null)
      {
        lo = Std.int(Math.min(lo, c.zIndex));
        hi = Std.int(Math.max(hi, c.zIndex));
      }
    return layer == 'front' ? hi + 1 : lo - 1;
  }

  public function spawn(characters:Array<Dynamic>, propList:Array<Dynamic>):Void
  {
    for (d in characters ?? [])
    {
      var id:String = d.id;
      var c = CharacterDataParser.fetchCharacter(id);
      if (c == null)
      {
        trace('[GOLDEN FX] Extra character "$id" not found');
        continue;
      }
      var sc = num(d, 'scale', 1);
      if (sc != 1) c.setScale(c.getBaseScale() * sc);
      c.flipX = d.flipX == true ? !c.flipX : c.flipX;
      c.x = num(d, 'x', 0) - c.width / 2;
      c.y = num(d, 'y', 0) - c.height;
      c.originalPosition.set(c.x, c.y);
      c.zIndex = zFor(d.layer ?? 'behind');
      stage.add(c);
      c.dance(true);
      chars.push({data: d, c: c});
      trace('[GOLDEN FX] Extra character "$id" at ${num(d, 'x', 0)}, ${num(d, 'y', 0)}');
    }
    for (d in propList ?? [])
    {
      var key:String = d.image;
      if (key == null || !Assets.exists(Paths.image(key)))
      {
        trace('[GOLDEN FX] Prop image "$key" not found');
        continue;
      }
      var s = new FlxSprite(num(d, 'x', 0), num(d, 'y', 0)).loadGraphic(Paths.image(key));
      var sc = num(d, 'scale', 1);
      s.scale.set(sc, sc);
      s.updateHitbox();
      s.angle = num(d, 'angle', 0);
      s.alpha = num(d, 'alpha', 1);
      var sf = num(d, 'scroll', 1);
      s.scrollFactor.set(sf, sf);
      s.antialiasing = true;
      s.zIndex = zFor(d.layer ?? 'behind');
      stage.add(s);
      props.push({data: d, s: s});
      trace('[GOLDEN FX] Prop "$key" at ${s.x}, ${s.y}');
    }
    stage.refresh();
  }

  /** Visibility windows (start/end). */
  public function update(songMs:Float):Void
  {
    inline function vis(d:Dynamic):Bool
    {
      var st = num(d, 'start', 0), en = num(d, 'end', -1);
      return songMs >= st && (en < 0 || songMs < en);
    }
    for (e in chars)
      e.c.visible = vis(e.data);
    for (e in props)
      e.s.visible = vis(e.data);
  }

  public function beat():Void
  {
    for (e in chars)
      if (!e.c.isSinging()) e.c.dance();
  }

  /** A note was hit by the player (mustHit) or the opponent. */
  public function sing(mustHit:Bool, dir:Int):Void
  {
    for (e in chars)
    {
      var s:String = e.data.sings ?? 'none';
      if ((s == 'player' && mustHit) || (s == 'opponent' && !mustHit))
      {
        e.c.playSingAnimation(funkin.play.notes.NoteDirection.fromInt(dir), false);
        if (!sang.exists(e.c.characterId))
        {
          sang.set(e.c.characterId, true);
          trace('[GOLDEN FX] Extra character "${e.c.characterId}" sings with the $s');
        }
      }
    }
  }

  /** An extra prop by its image key (or file name). */
  public function propByName(name:String):Null<FlxSprite>
  {
    for (e in props)
    {
      var img:String = e.data.image;
      if (img == name || haxe.io.Path.withoutDirectory(img) == name) return e.s;
    }
    return null;
  }

  public function remove():Void
  {
    for (e in chars)
    {
      stage.remove(e.c, true);
      e.c.destroy();
    }
    for (e in props)
    {
      stage.remove(e.s, true);
      e.s.destroy();
    }
    chars = [];
    props = [];
  }
}
