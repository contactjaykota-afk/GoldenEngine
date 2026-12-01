package golden;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxColor;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import openfl.display.BitmapData;

/**
 * Golden Engine — Song Lighting (made in the Song Lighting editor), from `data/golden/lighting/<song>.json`
 * (or `<song>-<variation>.json`) of the enabled mods:
 *
 *   { "darkness": 0.6, "darkColor": "#05050F",
 *     "zones":  [ { "x": 0, "y": 0, "w": 800, "h": 600, "alpha": 0.8, "color": "#000000", "feather": 0.3, "front": false } ],
 *     "lights": [ { "x": 600, "y": 200, "radius": 300, "color": "#FFE9A8", "intensity": 0.8, "flicker": 0.1,
 *                   "follow": "" | "bf" | "dad" | "gf", "offsetX": 0, "offsetY": 0,
 *                   "bulb": { "image": "lightbulb", "anim": "", "fps": 24, "scale": 1, "sway": 12, "swaySpeed": 0.5 } } ],
 *     "shadows": { "bf": { "on": true, "alpha": 0.5, "width": 1, "height": 0.2, "offsetX": 0, "offsetY": 0 } } }
 *
 * - darkness: the whole stage dims (characters included) by this amount, in darkColor.
 * - zones: dark areas (feathered rectangles) — behind the characters (only the background goes dark) or in front.
 * - lights: soft glows (added light) over the darkness; a light can hang from an animated sprite sheet
 *   ("bulb", e.g. a swinging light bulb: the glow follows the bulb's end) or follow a character.
 * - shadows: a soft ellipse under a character's feet that follows them.
 *
 * Everything is added to the stage as normal sprites (sorted by zIndex), so it works with any stage.
 */
class GoldenLighting
{
  public static inline var Z_DARK:Int = 4000;
  public static inline var Z_ZONE_FRONT:Int = 3900;
  public static inline var Z_LIGHT:Int = 5000;
  public static inline var Z_BULB:Int = 5100;

  /** The lighting of a song, or null (no file = the song looks as before). */
  public static function load(songId:Null<String>, ?variation:String):Null<Dynamic>
  {
    if (songId == null) return null;
    var keys = [];
    if (variation != null && variation != '' && variation != 'default') keys.push('$songId-$variation');
    keys.push(songId);
    for (k in keys)
    {
      var p = Paths.json('golden/lighting/$k');
      if (!Assets.exists(p)) continue;
      try
        return haxe.Json.parse(Assets.getText(p))
      catch (e:Dynamic)
        trace('[GOLDEN] Invalid $p: $e');
    }
    return null;
  }

  /** Add the lighting to a stage (characters already added). Returns the sprites, for `detach`. */
  public static function attach(stage:Stage, cfg:Null<Dynamic>):Array<FlxSprite>
  {
    var out:Array<FlxSprite> = [];
    if (stage == null || cfg == null) return out;
    var chars:Map<String, Null<BaseCharacter>> = ['bf' => stage.getBoyfriend(), 'dad' => stage.getDad(), 'gf' => stage.getGirlfriend()];
    var minCharZ = 100000;
    for (c in chars)
      if (c != null && c.zIndex < minCharZ) minCharZ = c.zIndex;
    if (minCharZ == 100000) minCharZ = 100;

    // shadows under the characters
    var sh:Dynamic = cfg.shadows;
    if (sh != null) for (id => c in chars)
    {
      var s:Dynamic = Reflect.field(sh, id);
      if (c == null || s == null || s.on == false) continue;
      var shadow = new CharShadow(c, s);
      out.push(shadow);
    }
    // dark areas
    var zones:Array<Dynamic> = cfg.zones ?? [];
    for (z in zones)
    {
      var f:Float = z.feather ?? 0.3;
      var spr = new FlxSprite().loadGraphic(feathered(f));
      spr.setGraphicSize(Std.int(Math.max(1, z.w ?? 400.0)), Std.int(Math.max(1, z.h ?? 300.0)));
      spr.updateHitbox();
      spr.setPosition(z.x ?? 0.0, z.y ?? 0.0);
      spr.color = FlxColor.fromString(z.color ?? '#000000') ?? FlxColor.BLACK;
      spr.alpha = z.alpha ?? 0.8;
      spr.zIndex = z.front == true ? Z_ZONE_FRONT : minCharZ - 1;
      out.push(spr);
    }
    // the whole stage darker
    var dark:Float = cfg.darkness ?? 0.0;
    if (dark > 0)
    {
      var d = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
      d.origin.set(0, 0);
      d.scale.set(FlxG.width * 6, FlxG.height * 6);
      d.updateHitbox();
      d.setPosition(-FlxG.width * 2.5, -FlxG.height * 2.5);
      d.scrollFactor.set();
      d.color = FlxColor.fromString(cfg.darkColor ?? '#05050F') ?? FlxColor.BLACK;
      d.alpha = Math.min(1, dark);
      d.zIndex = Z_DARK;
      out.push(d);
    }
    // lights (and the sprite sheets they hang from)
    var lights:Array<Dynamic> = cfg.lights ?? [];
    for (l in lights)
    {
      var bulb:Null<LightBulb> = null;
      var b:Dynamic = l.bulb;
      if (b != null && (b.image ?? '') != '' && Assets.exists(Paths.image(b.image)))
      {
        bulb = new LightBulb(l, b);
        out.push(bulb);
      }
      var glow = new LightGlow(l, bulb, chars.get(l.follow ?? ''));
      out.push(glow);
    }
    for (s in out)
      stage.add(s);
    stage.refresh();
    trace('[GOLDEN] Song lighting: darkness $dark, ${zones.length} dark areas, ${lights.length} lights, ${out.filter(s -> Std.isOfType(s, CharShadow)).length} shadows');
    return out;
  }

  public static function detach(stage:Stage, sprites:Array<FlxSprite>):Void
  {
    for (s in sprites)
    {
      if (stage != null) stage.remove(s, true);
      s.destroy();
    }
    sprites.resize(0);
  }

  // ---- generated pictures (cached)

  static var radialG:Null<FlxGraphic> = null;
  static var featherG:Map<Int, FlxGraphic> = [];

  /** White disc fading to transparent at the edge (glows and shadows). */
  public static function radial():FlxGraphic
  {
    if (radialG != null && radialG.bitmap != null) return radialG;
    var n = 128;
    var bmp = new BitmapData(n, n, true, 0);
    var r = n / 2;
    for (y in 0...n)
      for (x in 0...n)
      {
        var dx = (x + 0.5 - r) / r, dy = (y + 0.5 - r) / r;
        var d = Math.sqrt(dx * dx + dy * dy);
        if (d >= 1) continue;
        var a = 1 - d;
        a = a * a * (3 - 2 * a); // smooth falloff
        bmp.setPixel32(x, y, (Std.int(a * 255) << 24) | 0xFFFFFF);
      }
    radialG = FlxGraphic.fromBitmapData(bmp, false, 'golden-light-radial');
    radialG.persist = true;
    return radialG;
  }

  /** White rectangle whose edges fade out over `feather` (0 = hard, 0.5 = soft to the centre). */
  public static function feathered(feather:Float):FlxGraphic
  {
    var key = Std.int(Math.max(0, Math.min(0.5, feather)) * 100);
    var hit = featherG.get(key);
    if (hit != null && hit.bitmap != null) return hit;
    var n = 64;
    var f = key / 100;
    var bmp = new BitmapData(n, n, true, 0);
    for (y in 0...n)
      for (x in 0...n)
      {
        var u = (x + 0.5) / n, v = (y + 0.5) / n;
        var e = Math.min(Math.min(u, 1 - u), Math.min(v, 1 - v)); // 0 at the edge, 0.5 in the centre
        var a = f <= 0 ? 1.0 : Math.min(1, e / f);
        a = a * a * (3 - 2 * a);
        bmp.setPixel32(x, y, (Std.int(a * 255) << 24) | 0xFFFFFF);
      }
    var g = FlxGraphic.fromBitmapData(bmp, false, 'golden-light-feather$key');
    g.persist = true;
    featherG.set(key, g);
    return g;
  }
}

/** A soft ellipse under a character's feet (follows the character). */
class CharShadow extends FlxSprite
{
  var ch:BaseCharacter;
  var cfg:Dynamic;
  var baseW:Float;

  public function new(ch:BaseCharacter, cfg:Dynamic)
  {
    super();
    this.ch = ch;
    this.cfg = cfg;
    loadGraphic(GoldenLighting.radial());
    color = FlxColor.BLACK;
    alpha = cfg.alpha ?? 0.5;
    baseW = Math.max(40, ch.width);
    var w = baseW * (cfg.width ?? 1.0);
    var h = w * (cfg.height ?? 0.2);
    setGraphicSize(Std.int(Math.max(4, w)), Std.int(Math.max(2, h)));
    updateHitbox();
    zIndex = ch.zIndex - 1;
    scrollFactor.copyFrom(ch.scrollFactor);
    place();
  }

  function place():Void
  {
    var o = ch.characterOrigin;
    x = ch.x + o.x - width / 2 + (cfg.offsetX ?? 0.0);
    y = ch.y + o.y - height / 2 + (cfg.offsetY ?? 0.0);
    visible = ch.visible;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    place();
  }
}

/** An animated sprite sheet a light hangs from (e.g. a light bulb), with an optional pendulum sway. */
class LightBulb extends FlxSprite
{
  var sway:Float;
  var swaySpeed:Float;
  var t:Float = 0;
  var px:Float;
  var py:Float;

  public function new(l:Dynamic, b:Dynamic)
  {
    super();
    var key:String = b.image;
    if (Assets.exists(Paths.file('images/$key.xml')))
    {
      frames = Paths.getSparrowAtlas(key);
      var fps:Float = b.fps ?? 24.0;
      animation.addByPrefix('idle', b.anim ?? '', fps, true);
      if (animation.getByName('idle') == null || animation.getByName('idle').numFrames == 0)
      {
        animation.remove('idle');
        animation.addByPrefix('idle', '', fps, true);
      }
      animation.play('idle');
    }
    else
      loadGraphic(Paths.image(key));
    var sc:Float = b.scale ?? 1.0;
    scale.set(sc, sc);
    updateHitbox();
    // hangs from its top centre (the pivot is the light's x / y)
    origin.set(frameWidth / 2, 0);
    offset.set(0, 0);
    px = l.x ?? 0.0;
    py = l.y ?? 0.0;
    x = px - frameWidth / 2;
    y = py;
    sway = b.sway ?? 0.0;
    swaySpeed = b.swaySpeed ?? 0.5;
    zIndex = GoldenLighting.Z_BULB;
  }

  /** World position of the bulb's lower end (where the glow sits). */
  public function tip(extraY:Float):{x:Float, y:Float}
  {
    var len = frameHeight * scale.y * 0.8 + extraY;
    var a = angle * Math.PI / 180;
    return {x: px - Math.sin(a) * len, y: py + Math.cos(a) * len};
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    t += elapsed;
    angle = sway == 0 ? 0 : sway * Math.sin(t * swaySpeed * Math.PI * 2);
  }
}

/** A soft additive glow; follows a light bulb's end or a character, and can flicker. */
class LightGlow extends FlxSprite
{
  var cfg:Dynamic;
  var bulb:Null<LightBulb>;
  var ch:Null<BaseCharacter>;
  var baseAlpha:Float;
  var flicker:Float;
  var flickT:Float = 0;

  public function new(l:Dynamic, bulb:Null<LightBulb>, ch:Null<BaseCharacter>)
  {
    super();
    cfg = l;
    this.bulb = bulb;
    this.ch = ch;
    loadGraphic(GoldenLighting.radial());
    var r:Float = Math.max(8, l.radius ?? 300.0);
    setGraphicSize(Std.int(r * 2), Std.int(r * 2));
    updateHitbox();
    color = FlxColor.fromString(l.color ?? '#FFE9A8') ?? FlxColor.WHITE;
    baseAlpha = Math.max(0, Math.min(1, l.intensity ?? 0.8));
    alpha = baseAlpha;
    flicker = Math.max(0, Math.min(1, l.flicker ?? 0.0));
    blend = openfl.display.BlendMode.ADD;
    zIndex = GoldenLighting.Z_LIGHT;
    if (ch != null) scrollFactor.copyFrom(ch.scrollFactor);
    place();
  }

  function place():Void
  {
    var ox:Float = cfg.offsetX ?? 0.0, oy:Float = cfg.offsetY ?? 0.0;
    var cx:Float, cy:Float;
    if (bulb != null)
    {
      var p = bulb.tip(oy);
      cx = p.x + ox;
      cy = p.y;
    }
    else if (ch != null)
    {
      var f = ch.cameraFocusPoint;
      cx = f.x + ox;
      cy = f.y + oy;
    }
    else
    {
      cx = (cfg.x ?? 0.0) + ox;
      cy = (cfg.y ?? 0.0) + oy;
    }
    x = cx - width / 2;
    y = cy - height / 2;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    place();
    if (flicker > 0)
    {
      flickT -= elapsed;
      if (flickT <= 0)
      {
        flickT = 0.04 + FlxG.random.float(0, 0.08);
        alpha = baseAlpha * (1 - flicker * FlxG.random.float(0, 1));
      }
    }
  }
}
