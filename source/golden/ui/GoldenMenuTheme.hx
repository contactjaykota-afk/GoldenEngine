package golden.ui;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
 * Golden Engine — the Golden main menu look: a scene on the left, a dark slanted panel on the right with
 * the Golden Engine logo, slanted menu buttons (the selected one light with a ▶ arrow), and an options
 * gear in the top-right corner. Buttons and gear are drawn here in code; the scene, the BF & GF bench and
 * the logo are pictures in `images/mainmenu/golden/` (background.png, bench.png, logo.png, and optionally
 * options.png for the gear). Missing pictures are simply left out (the FNF menu background is used
 * instead of background.png).
 *
 * `data/golden/mainmenu.json` → `"theme": "classic"` switches back to FNF's own menu layout.
 */
typedef IntroParts =
{
  bg:Null<FlxSprite>,
  layers:Array<FlxSprite>,
  bench:Null<FlxSprite>,
  panel:FlxSprite,
  logoGear:Null<FlxSprite>,
  logo:Null<FlxSprite>,
  buttons:Array<FlxSprite>,
  gear:Null<FlxSprite>
}

class GoldenMenuTheme
{
  /** Layout in game pixels (1280x720), measured from the design mock-up. */
  public static inline var BUTTON_W:Int = 330;

  public static inline var BUTTON_H:Int = 60;
  public static inline var BUTTON_X:Float = 828; // left edge of an unselected button
  public static inline var BUTTON_TOP:Float = 388;
  public static inline var BUTTON_STEP:Float = 66;
  public static inline var SELECTED_SHIFT:Float = -36; // the selected button slides left

  /** Entries shown as buttons by default; options is the gear, credits etc. can be turned on in the Main Menu Editor. */
  public static final DEFAULT_VISIBLE:Array<String> = ['storymode', 'freeplay', 'editors', 'mods'];

  public static final LABELS:Map<String, String> = [
    'storymode' => 'STORY MODE',
    'freeplay' => 'FREEPLAY',
    'editors' => 'EDITOR',
    'mods' => 'MODS',
    'credits' => 'CREDITS',
    'options' => 'OPTIONS',
    'merch' => 'MERCH',
    'upgrade' => 'UPGRADE'
  ];

  /** Set by the title screen just before it opens the main menu, so the menu plays its intro. */
  public static var fromTitle:Bool = false;

  public static function enabled():Bool
  {
    var c:Dynamic = golden.GoldenMainMenu.config;
    return (c?.theme ?? 'golden') != 'classic';
  }

  public static function image(name:String):Null<String>
  {
    var p = Paths.image('mainmenu/golden/$name');
    return Assets.exists(p) ? p : null;
  }

  /**
   * Pictures drawn on a white background (no transparency): make the white around the drawing transparent,
   * filling inwards from the edges (and from the centre too when `centre` is set, for a ring like the logo
   * gear). White parts inside the outline (the letters' fill) stay. Pictures that already have
   * transparency are returned unchanged.
   */
  public static function cutWhite(src:BitmapData, centre:Bool = false):BitmapData
  {
    var w = src.width, h = src.height;
    if ((src.getPixel32(0, 0) >>> 24) < 0xFF || (src.getPixel32(w - 1, h - 1) >>> 24) < 0xFF) return src;
    var b = src.clone();
    var px = b.getVector(b.rect);
    function whiteish(c:UInt):Bool
      return ((c >> 16) & 255) > 228 && ((c >> 8) & 255) > 228 && (c & 255) > 228;
    var seen = new haxe.ds.Vector<Bool>(w * h);
    var stack:Array<Int> = [];
    for (x in 0...w)
    {
      stack.push(x);
      stack.push((h - 1) * w + x);
    }
    for (y in 0...h)
    {
      stack.push(y * w);
      stack.push(y * w + w - 1);
    }
    if (centre) stack.push(Std.int(h / 2) * w + Std.int(w / 2));
    var cleared = 0;
    while (stack.length > 0)
    {
      var i = stack.pop();
      if (seen[i]) continue;
      seen[i] = true;
      if (!whiteish(px[i])) continue;
      px[i] = 0;
      cleared++;
      var x = i % w, y = Std.int(i / w);
      if (x > 0) stack.push(i - 1);
      if (x < w - 1) stack.push(i + 1);
      if (y > 0) stack.push(i - w);
      if (y < h - 1) stack.push(i + w);
    }
    b.setVector(b.rect, px);
    trace('[GOLDEN] Removed the white background of a ${w}x${h} picture (${Math.round(cleared * 100 / (w * h))}% of it)');
    return b;
  }

  // ---------------------------------------------------------------- drawing

  /** Slanted plate: a parallelogram leaning right, `slant` px. */
  static function plate(w:Int, h:Int, fill:Int, line:Int, lineW:Float, slant:Float, halftone:Bool):BitmapData
  {
    var pad = 6;
    var b = new BitmapData(w + pad * 2, h + pad * 2, true, 0);
    var s = new Shape();
    var g = s.graphics;
    g.lineStyle(lineW, line, 1, true);
    g.beginFill(fill, 1);
    g.moveTo(pad + slant, pad);
    g.lineTo(pad + w, pad);
    g.lineTo(pad + w - slant, pad + h);
    g.lineTo(pad, pad + h);
    g.lineTo(pad + slant, pad);
    g.endFill();
    b.draw(s, null, null, null, null, true);
    if (halftone)
    {
      // a few lighter dots towards the right end, like printed comic halftone
      var dots = new Shape();
      dots.graphics.beginFill(0xFFFFFF, 0.10);
      var y = 6.0;
      while (y < h - 4)
      {
        var x = w * 0.62;
        while (x < w - slant * (y / h) - 6)
        {
          var r = 1.2 + (x - w * 0.62) / (w * 0.38) * 1.6;
          dots.graphics.drawCircle(pad + x, pad + y, r);
          x += 7;
        }
        y += 7;
      }
      dots.graphics.endFill();
      b.draw(dots, null, null, null, null, true);
    }
    return b;
  }

  /** FNF's bold menu lettering, optionally inverted (dark letters with a white outline), leaning like the plates. */
  static function lettering(text:String, invert:Bool, height:Float):BitmapData
  {
    var src = golden.editor.GameOverAssets.boldText(text);
    if (invert) src.colorTransform(src.rect, new openfl.geom.ColorTransform(-1, -1, -1, 1, 255, 255, 255, 0));
    var k = height / src.height;
    var lean = 0.18;
    var w = Std.int(src.width * k + src.height * k * lean) + 4, h = Std.int(src.height * k) + 4;
    var out = new BitmapData(w, h, true, 0);
    var m = new Matrix(k, 0, -lean * k, k, src.height * k * lean + 2, 2);
    out.draw(src, m, null, null, null, true);
    src.dispose();
    return out;
  }

  static function arrow(size:Int, color:Int):BitmapData
  {
    var b = new BitmapData(size + 4, size + 4, true, 0);
    var s = new Shape();
    s.graphics.beginFill(color, 1);
    s.graphics.moveTo(2, 2);
    s.graphics.lineTo(size + 2, size / 2 + 2);
    s.graphics.lineTo(2, size + 2);
    s.graphics.lineTo(2, 2);
    s.graphics.endFill();
    b.draw(s, null, null, null, null, true);
    return b;
  }

  /**
   * Button frames for a menu entry: "<name> idle" (dark plate, white letters) and "<name> selected"
   * (light plate, dark letters, ▶ arrow). Both frames have the same size so the button does not jump.
   */
  public static function buttonFrames(name:String, label:String):FlxAtlasFrames
  {
    var slant = 22.0;
    var idlePlate = plate(BUTTON_W, BUTTON_H, 0x111114, 0xE8E8E8, 3, slant, true);
    var selPlate = plate(BUTTON_W + 30, BUTTON_H + 6, 0xE4E4E0, 0x101010, 4, slant, false);
    var idleText = lettering(label, false, BUTTON_H * 0.62);
    var selText = lettering(label, true, BUTTON_H * 0.66);
    var arr = arrow(Std.int(BUTTON_H * 0.42), 0x101010);
    var w = selPlate.width + 8, h = selPlate.height + 4;
    var bmp = new BitmapData(w, h * 2, true, 0);
    // idle: plate pushed right by the selection shift so the selected one appears to slide out
    var ix = Std.int(-SELECTED_SHIFT), iy = Std.int((h - idlePlate.height) / 2);
    bmp.copyPixels(idlePlate, idlePlate.rect, new Point(ix, iy), null, null, true);
    bmp.copyPixels(idleText, idleText.rect, new Point(ix + (idlePlate.width - idleText.width) / 2 + 6, iy + (idlePlate.height - idleText.height) / 2),
      null, null, true);
    var sy = h + Std.int((h - selPlate.height) / 2);
    bmp.copyPixels(selPlate, selPlate.rect, new Point(0, sy), null, null, true);
    bmp.copyPixels(arr, arr.rect, new Point(34, sy + (selPlate.height - arr.height) / 2), null, null, true);
    bmp.copyPixels(selText, selText.rect, new Point(34 + arr.width + 14, sy + (selPlate.height - selText.height) / 2), null, null, true);
    for (x in [idlePlate, selPlate, idleText, selText, arr])
      x.dispose();
    var frames = new FlxAtlasFrames(FlxGraphic.fromBitmapData(bmp, false, 'golden-theme-button-$name-$label', false));
    frames.addAtlasFrame(FlxRect.get(0, 0, w, h), FlxPoint.get(w, h), FlxPoint.get(0, 0), '$name idle0000');
    frames.addAtlasFrame(FlxRect.get(0, h, w, h), FlxPoint.get(w, h), FlxPoint.get(0, 0), '$name selected0000');
    return frames;
  }

  /** Options gear (drawn), white outline around a black gear with a ring in the middle. */
  public static function gearGraphic(size:Int, highlight:Bool):BitmapData
  {
    var b = new BitmapData(size, size, true, 0);
    var s = new Shape();
    var g = s.graphics;
    var c = size / 2, rOut = size * 0.46, rIn = size * 0.36, teeth = 8;
    function gearPath(scale:Float, color:Int):Void
    {
      g.beginFill(color, 1);
      var pts = teeth * 4;
      for (i in 0...pts + 1)
      {
        var a = (i / pts) * Math.PI * 2 - Math.PI / 2;
        var r = (i % 4 == 0 || i % 4 == 1) ? rOut : rIn;
        var x = c + Math.cos(a) * r * scale, y = c + Math.sin(a) * r * scale;
        if (i == 0) g.moveTo(x, y) else g.lineTo(x, y);
      }
      g.endFill();
    }
    // selected: colours swap (white gear, black outline), like the selected button
    var outline = highlight ? 0x0E0E0E : 0xFFFFFF, fill = highlight ? 0xF2F2F2 : 0x0E0E0E;
    gearPath(1.0, outline);
    gearPath(0.86, fill);
    g.beginFill(outline, 1);
    g.drawCircle(c, c, size * 0.2);
    g.endFill();
    g.beginFill(fill, 1);
    g.drawCircle(c, c, size * 0.14);
    g.endFill();
    b.draw(s, null, null, null, null, true);
    return b;
  }

  /** The dark slanted panel on the right with halftone dots and white streaks. */
  public static function panelGraphic():BitmapData
  {
    var W = FlxG.width, H = FlxG.height;
    var b = new BitmapData(W, H, true, 0);
    var s = new Shape();
    var g = s.graphics;
    var leftTop = W * 0.70, leftBottom = W * 0.50;
    g.beginFill(0x0C0C0E, 0.62); // see-through, so the scene shows under the panel
    g.moveTo(leftTop, 0);
    g.lineTo(W, 0);
    g.lineTo(W, H);
    g.lineTo(leftBottom, H);
    g.lineTo(leftTop, 0);
    g.endFill();
    // halftone along the panel's left edge
    g.beginFill(0xFFFFFF, 0.12);
    var y = 0.0;
    while (y < H)
    {
      var edge = leftTop + (leftBottom - leftTop) * (y / H);
      for (i in 0...9)
      {
        var r = 2.6 - i * 0.26;
        if (r > 0.3) g.drawCircle(edge + 10 + i * 9, y, r);
      }
      y += 9;
    }
    g.endFill();
    // white streaks (like the lightning slashes of the mock-up)
    g.lineStyle(3, 0xFFFFFF, 0.55);
    for (st in [[0.72, 0.08, 0.80, 0.02], [0.93, 0.30, 0.99, 0.22], [0.60, 0.94, 0.70, 0.86], [0.95, 0.80, 1.00, 0.74]])
    {
      g.moveTo(W * st[0], H * st[1]);
      g.lineTo(W * st[2], H * st[3]);
    }
    g.lineStyle();
    b.draw(s, null, null, null, null, true);
    return b;
  }

  /** Background until background.png is added: a soft grey glow on black (the design is black and white). */
  public static function fallbackBackground():BitmapData
  {
    var w = FlxG.width, h = FlxG.height;
    var b = new BitmapData(w, h, false, 0);
    var cx = w * 0.22, cy = h * 0.5;
    for (y in 0...Std.int(h / 4))
      for (x in 0...Std.int(w / 4))
      {
        var d = Math.sqrt(Math.pow((x * 4 - cx) / (w * 0.6), 2) + Math.pow((y * 4 - cy) / (h * 0.7), 2));
        var v = Std.int(Math.max(0, 1 - d) * 120 + 12);
        b.fillRect(new Rectangle(x * 4, y * 4, 4, 4), (v << 16) | (v << 8) | v);
      }
    return b;
  }

  /** Logo fallback when no logo.png was added: "GOLDEN ENGINE" in FNF's bold lettering. */
  public static function logoFallback():BitmapData
  {
    var a = lettering('GOLDEN', false, 78), e = lettering('ENGINE', false, 78);
    var w = Std.int(Math.max(a.width, e.width + 40)), h = a.height + e.height - 6;
    var b = new BitmapData(w, h, true, 0);
    b.copyPixels(a, a.rect, new Point(0, 0), null, null, true);
    b.copyPixels(e, e.rect, new Point(40, a.height - 6), null, null, true);
    a.dispose();
    e.dispose();
    return b;
  }

  // ---------------------------------------------------------------- intro animation

  /**
   * Smooth entrance (used when coming from the title screen; a shorter one otherwise): the scene fades in
   * from white and settles from a slight zoom, the panel slides in from the right, the logo drops in, the
   * buttons slide in one after another and the gear spins in.
   */
  static var introTargets:Map<FlxSprite, {x:Float, y:Float, sx:Float, sy:Float, angle:Float}> = [];

  static function all(p:IntroParts):Array<FlxSprite>
  {
    var out:Array<FlxSprite> = [];
    for (s in ([p.bg, p.bench, p.panel, p.logoGear, p.logo, p.gear] : Array<Null<FlxSprite>>).concat(p.layers).concat(p.buttons))
      if (s != null) out.push(s);
    return out;
  }

  /** Remember where everything belongs and hide it, right after the menu is built. */
  public static function prepareIntro(p:IntroParts):Void
  {
    introTargets = [];
    for (s in all(p))
    {
      introTargets.set(s, {x: s.x, y: s.y, sx: s.scale.x, sy: s.scale.y, angle: s.angle});
      s.alpha = 0;
    }
  }

  /**
   * The entrance (full length when coming from the title screen, quicker otherwise):
   * left side: the landscape glides in from the left out of the title's white flash and settles from a
   * slight zoom, the light layers fade up, BF & GF rise onto their bench;
   * right side: the dark panel sweeps in from the side, the big gear rolls in from the right (spinning as it
   * travels), the logo slams in after it, the buttons follow one by one and the options gear spins into
   * its corner.
   */
  public static function playIntro(p:IntroParts, long:Bool):Void
  {
    var t = long ? 1.0 : 0.6;
    var t0 = haxe.Timer.stamp();
    inline function at(s:FlxSprite)
      return introTargets.get(s);
    function tw(s:FlxSprite, props:Dynamic, dur:Float, ease:Float->Float, delay:Float, ?done:Void->Void):Void
      FlxTween.tween(s, props, dur * t, {ease: ease, startDelay: delay * t, onComplete: done == null ? null : _ -> done()});

    // ---- left side
    if (p.bg != null)
    {
      var o = at(p.bg);
      p.bg.x = o.x - 90;
      p.bg.scale.set(o.sx * 1.1, o.sy * 1.1);
      tw(p.bg, {alpha: 1, x: o.x}, 0.9, FlxEase.quartOut, 0);
      FlxTween.tween(p.bg.scale, {x: o.sx, y: o.sy}, 1.6 * t, {ease: FlxEase.quartOut});
    }
    for (l in p.layers)
      tw(l, {alpha: 1}, 1.0, FlxEase.quadInOut, 0.3);
    if (p.bench != null)
    {
      var o = at(p.bench);
      p.bench.y = o.y + 70;
      tw(p.bench, {alpha: 1, y: o.y}, 0.9, FlxEase.backOut, 0.45);
    }

    // ---- right side, everything coming in from the right edge
    var po = at(p.panel);
    p.panel.x = po.x + FlxG.width * 0.6;
    p.panel.alpha = 1;
    tw(p.panel, {x: po.x}, 0.65, FlxEase.expoOut, 0.15);
    if (p.logoGear != null)
    {
      var o = at(p.logoGear);
      var dist = 700.0;
      p.logoGear.x = o.x + dist;
      // rolling: the angle turned matches the distance travelled
      p.logoGear.angle = o.angle + dist / (p.logoGear.width / 2) * 180 / Math.PI;
      tw(p.logoGear, {x: o.x, angle: o.angle, alpha: 1}, 0.9, FlxEase.quartOut, 0.3);
    }
    if (p.logo != null)
    {
      var o = at(p.logo);
      p.logo.x = o.x + 620;
      p.logo.scale.set(o.sx * 1.25, o.sy * 1.25);
      tw(p.logo, {x: o.x, alpha: 1}, 0.6, FlxEase.backOut, 0.5);
      FlxTween.tween(p.logo.scale, {x: o.sx, y: o.sy}, 0.6 * t, {ease: FlxEase.backOut, startDelay: 0.5 * t});
    }
    for (i in 0...p.buttons.length)
    {
      var b = p.buttons[i];
      var o = at(b);
      b.x = o.x + 560;
      tw(b, {x: o.x, alpha: 1}, 0.55, FlxEase.expoOut, 0.65 + i * 0.09);
    }
    if (p.gear != null)
    {
      var o = at(p.gear);
      p.gear.x = o.x + 120;
      p.gear.angle = o.angle + 240;
      tw(p.gear, {alpha: 1, x: o.x, angle: o.angle}, 0.6, FlxEase.quartOut, 0.85,
        () -> trace('[GOLDEN] Main menu intro finished after ${Math.round((haxe.Timer.stamp() - t0) * 100) / 100} s'));
    }
    trace('[GOLDEN] Main menu intro (${long ? "from the title screen" : "short"})');
  }


}
