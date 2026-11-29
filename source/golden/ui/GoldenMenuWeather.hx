package golden.ui;

import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import openfl.display.BitmapData;
import openfl.display.Shape;

/**
 * Golden Engine — main menu weather: wind-slanted rain, leaves blown across the screen by gusts, and
 * butterflies fluttering around BF & GF's bench. Everything is drawn in code (no pictures needed).
 * `strength` 0..1 scales the amount of rain (Graphics preset Low draws less).
 */
class GoldenMenuWeather extends FlxTypedGroup<FlxSprite>
{
  var drops:Array<FlxSprite> = [];
  var leaves:Array<{s:FlxSprite, vx:Float, vy:Float, spin:Float, phase:Float}> = [];
  var flies:Array<{s:FlxSprite, cx:Float, cy:Float, rx:Float, ry:Float, t:Float, speed:Float}> = [];
  var time:Float = 0;
  var flyMinX:Float = 99999;
  var flyMaxX:Float = -99999;
  var flyMinY:Float = 99999;
  var flyMaxY:Float = -99999;
  var boundsLogged:Bool = false;
  var wind:Float = 1;

  /** Where the butterflies flutter (around the bench). */
  public var flyArea:{x:Float, y:Float, w:Float, h:Float};

  public function new(flyArea:{x:Float, y:Float, w:Float, h:Float}, strength:Float = 1, butterflies:Bool = true)
  {
    super();
    this.flyArea = flyArea;
    var drop = streak();
    var n = Std.int(140 * strength);
    for (i in 0...n)
    {
      var d = new FlxSprite().loadGraphic(drop);
      d.scrollFactor.set();
      d.antialiasing = true;
      resetDrop(d, true);
      drops.push(d);
      add(d);
    }
    var leafB = leafBitmap();
    for (i in 0...7)
    {
      var l = new FlxSprite().loadGraphic(leafB);
      l.scrollFactor.set();
      l.antialiasing = true;
      var o = {s: l, vx: 0.0, vy: 0.0, spin: 0.0, phase: Math.random() * 10};
      resetLeaf(o, true);
      leaves.push(o);
      add(l);
    }
    var sheet = new BitmapData(44, 16, true, 0);
    var o1 = butterfly(false), o2 = butterfly(true);
    sheet.copyPixels(o1, o1.rect, new openfl.geom.Point(0, 0));
    sheet.copyPixels(o2, o2.rect, new openfl.geom.Point(22, 0));
    o1.dispose();
    o2.dispose();
    for (i in 0...(butterflies ? 3 : 0))
    {
      var b = new FlxSprite();
      b.scrollFactor.set();
      b.antialiasing = true;
      b.loadGraphic(sheet, true, 22, 16);
      b.animation.add('flap', [0, 1], 12 + i * 2);
      b.animation.play('flap', true, false, i % 2);
      b.scale.set(1.7, 1.7);
      var f = {
        s: b,
        cx: flyArea.x + flyArea.w * (0.25 + 0.25 * i),
        cy: flyArea.y + flyArea.h * (0.3 + 0.15 * i),
        rx: 40.0 + 25 * i,
        ry: 18.0 + 10 * i,
        t: i * 2.1,
        speed: 0.7 + 0.25 * i
      };
      flies.push(f);
      add(b);
    }
    trace('[GOLDEN] Main menu weather: $n rain drops, ${leaves.length} leaves, ${flies.length} butterflies');
  }

  static function streak():BitmapData
  {
    var b = new BitmapData(4, 26, true, 0);
    for (y in 0...26)
    {
      var a = Std.int(40 + 140 * (y / 26));
      b.setPixel32(1, y, (a << 24) | 0xDCE4EC);
      b.setPixel32(2, y, ((a >> 1) << 24) | 0xDCE4EC);
    }
    return b;
  }

  static function leafBitmap():BitmapData
  {
    var b = new BitmapData(18, 10, true, 0);
    var s = new Shape();
    s.graphics.beginFill(0x161616, 1);
    s.graphics.drawEllipse(1, 1, 16, 8);
    s.graphics.endFill();
    s.graphics.lineStyle(1, 0x3A3A3A, 1);
    s.graphics.moveTo(2, 5);
    s.graphics.lineTo(16, 5);
    b.draw(s, null, null, null, null, true);
    return b;
  }

  static function butterfly(closed:Bool):BitmapData
  {
    var b = new BitmapData(22, 16, true, 0);
    var s = new Shape();
    var g = s.graphics;
    var wing = closed ? 3.0 : 9.0;
    g.lineStyle(1, 0x101010, 1);
    g.beginFill(0xF2F2F2, 1);
    g.drawEllipse(11 - wing, 1, wing, 8); // upper left
    g.drawEllipse(11, 1, wing, 8); // upper right
    g.endFill();
    g.beginFill(0xC8C8C8, 1);
    g.drawEllipse(11 - wing * 0.8, 8, wing * 0.8, 6);
    g.drawEllipse(11, 8, wing * 0.8, 6);
    g.endFill();
    g.lineStyle(2, 0x101010, 1);
    g.moveTo(11, 3);
    g.lineTo(11, 14);
    b.draw(s, null, null, null, null, true);
    return b;
  }

  function resetDrop(d:FlxSprite, anywhere:Bool):Void
  {
    d.x = Math.random() * (FlxG.width + 300) - 150;
    d.y = anywhere ? Math.random() * FlxG.height : -30 - Math.random() * 80;
    var depth = 0.5 + Math.random() * 0.5;
    d.alpha = 0.18 + 0.32 * depth;
    d.scale.set(depth, depth);
    d.velocity.y = 700 + 500 * depth;
  }

  function resetLeaf(o:{s:FlxSprite, vx:Float, vy:Float, spin:Float, phase:Float}, anywhere:Bool):Void
  {
    o.s.x = anywhere ? Math.random() * FlxG.width : -30 - Math.random() * 300;
    o.s.y = Math.random() * FlxG.height * 0.8;
    o.vx = 160 + Math.random() * 160;
    o.vy = 20 + Math.random() * 40;
    o.spin = 90 + Math.random() * 240;
    o.s.alpha = 0.7;
  }

  override function update(elapsed:Float):Void
  {
    time += elapsed;
    // gusts: the wind rises and falls
    wind = 0.75 + 0.45 * Math.sin(time * 0.6) + 0.2 * Math.sin(time * 1.7);
    var slant = 0.28 * wind; // rain leans with the wind
    for (d in drops)
    {
      d.velocity.x = d.velocity.y * slant;
      d.angle = -Math.atan(slant) * 180 / Math.PI;
      if (d.y > FlxG.height + 30 || d.x > FlxG.width + 160) resetDrop(d, false);
    }
    for (o in leaves)
    {
      o.s.x += o.vx * wind * elapsed;
      o.s.y += (o.vy + Math.sin(time * 2 + o.phase) * 60) * elapsed;
      o.s.angle += o.spin * elapsed;
      if (o.s.x > FlxG.width + 40 || o.s.y > FlxG.height + 30) resetLeaf(o, false);
    }
    for (f in flies)
    {
      f.t += elapsed * f.speed;
      // a wandering loop around the bench, pushed a little by the wind
      var x = f.cx + Math.cos(f.t) * f.rx + Math.sin(f.t * 2.3) * 12 + wind * 6;
      var y = f.cy + Math.sin(f.t * 1.3) * f.ry + Math.cos(f.t * 3.1) * 6;
      f.s.flipX = Math.sin(f.t) > 0; // face the way it flies
      f.s.setPosition(x, y);
      flyMinX = Math.min(flyMinX, x);
      flyMaxX = Math.max(flyMaxX, x + f.s.width);
      flyMinY = Math.min(flyMinY, y);
      flyMaxY = Math.max(flyMaxY, y + f.s.height);
    }
    if (!boundsLogged && time > 12)
    {
      boundsLogged = true;
      trace('[GOLDEN] Main menu weather: butterflies stayed within x ${Math.round(flyMinX)}..${Math.round(flyMaxX)}, y ${Math.round(flyMinY)}..${Math.round(flyMaxY)} (12 s)');
    }
    super.update(elapsed);
  }
}
