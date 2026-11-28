package golden.editor;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.ui.AtlasText;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
 * Golden Engine — ready-made Game Over graphics for people who do not want to draw: retry buttons, titles,
 * backgrounds and overlays, generated at runtime (FNF's bold menu font and the VCR font that ship with the
 * game, plus drawn gradients/vignettes). The Game Over Editor writes a chosen one into the mod
 * (images/gameover/library/<id>.png) and uses it in the setup.
 */
typedef GameOverAsset =
{
  id:String,
  kind:String, // retry | title | background | overlay
  label:String,
  make:Void->BitmapData
}

class GameOverAssets
{
  static final RETRY_TEXTS:Array<String> = ['RETRY', 'RETRY?', 'TRY AGAIN', 'PRESS ENTER', 'ONE MORE TIME', 'CONTINUE?'];
  static final TITLE_TEXTS:Array<String> = ['GAME OVER', 'YOU DIED', 'BLUE BALLED', 'DEFEATED', 'FAIL', 'SO CLOSE'];

  public static function all():Array<GameOverAsset>
  {
    var out:Array<GameOverAsset> = [];
    var styles = ['fnf', 'gold', 'red', 'pill', 'neon', 'pixel'];
    for (t in RETRY_TEXTS)
      for (st in styles)
      {
        var text = t, style = st;
        out.push({id: 'retry-' + slug(t) + '-' + st, kind: 'retry', label: '$t ($st)', make: () -> textArt(text, style, 1.0)});
      }
    for (t in TITLE_TEXTS)
      for (st in ['fnf', 'red', 'neon'])
      {
        var text = t, style = st;
        out.push({id: 'title-' + slug(t) + '-' + st, kind: 'title', label: '$t ($st)', make: () -> textArt(text, style, 1.6)});
      }
    var grads:Array<{n:String, a:Int, b:Int, radial:Bool}> = [
      {n: 'blood', a: 0x5A0A12, b: 0x000000, radial: false}, {n: 'night', a: 0x1A1440, b: 0x000000, radial: false},
      {n: 'ocean', a: 0x0A3A5A, b: 0x020814, radial: false}, {n: 'toxic', a: 0x1E4A10, b: 0x020802, radial: false},
      {n: 'sunset', a: 0x5A2A0A, b: 0x1A0418, radial: false}, {n: 'gold', a: 0x5A4410, b: 0x0A0602, radial: false},
      {n: 'spotlight', a: 0x404050, b: 0x000000, radial: true}, {n: 'red spotlight', a: 0x701020, b: 0x000000, radial: true},
      {n: 'purple glow', a: 0x40206A, b: 0x05020A, radial: true}, {n: 'grey', a: 0x303034, b: 0x101012, radial: false}
    ];
    for (g in grads)
    {
      var gg = g;
      out.push({id: 'bg-' + slug(g.n), kind: 'background', label: g.n, make: () -> gradient(gg.a, gg.b, gg.radial)});
    }
    out.push({id: 'overlay-vignette', kind: 'overlay', label: 'vignette', make: () -> vignette(0x000000)});
    out.push({id: 'overlay-red-vignette', kind: 'overlay', label: 'red vignette', make: () -> vignette(0x8A0010)});
    out.push({id: 'overlay-scanlines', kind: 'overlay', label: 'scanlines', make: scanlines});
    out.push({id: 'overlay-grain', kind: 'overlay', label: 'film grain', make: grain});
    out.push({id: 'overlay-bars', kind: 'overlay', label: 'cinema bars', make: bars});
    out.push({id: 'overlay-cracks', kind: 'overlay', label: 'cracked screen', make: cracks});
    return out;
  }

  static function slug(s:String):String
    return ~/[^a-z0-9]+/g.replace(s.toLowerCase(), '-').split('-').filter(x -> x != '').join('-');

  /** Draw FNF's bold menu font (AtlasText) into a bitmap. */
  public static function boldText(text:String):BitmapData
  {
    var t = new AtlasText(0, 0, text, AtlasFont.BOLD);
    var w = Std.int(Math.max(1, t.width)) + 8, h = Std.int(Math.max(1, t.height)) + 8;
    var b = new BitmapData(w, h, true, 0);
    var x0 = t.x, y0 = t.y;
    for (m in t.members)
    {
      if (m == null || !m.visible) continue;
      m.drawFrame(true);
      var fp = m.framePixels;
      if (fp == null) continue;
      var mm = new Matrix();
      mm.translate(m.x - x0 + 4 - m.offset.x, m.y - y0 + 4 - m.offset.y);
      b.draw(fp, mm, null, null, null, true);
    }
    t.destroy();
    return b;
  }

  static function vcrText(text:String, size:Int, fill:Int, outline:Int, border:Float):BitmapData
  {
    var t = new FlxText(0, 0, 0, text, size);
    t.setFormat(Paths.font('vcr.ttf'), size, FlxColor.fromInt(0xFF000000 | fill), CENTER, OUTLINE, FlxColor.fromInt(0xFF000000 | outline));
    t.borderSize = border;
    t.drawFrame(true);
    var b = t.pixels.clone();
    t.destroy();
    return b;
  }

  static function tinted(b:BitmapData, color:Int):BitmapData
    return NoteSkinGenerator.tint(b, color, 0, 1.25);

  static function pad(b:BitmapData, p:Int):BitmapData
  {
    var out = new BitmapData(b.width + p * 2, b.height + p * 2, true, 0);
    out.copyPixels(b, b.rect, new Point(p, p), null, null, true);
    return out;
  }

  static function glowBehind(b:BitmapData, color:Int, radius:Int):BitmapData
  {
    var p = pad(b, radius + 2);
    var out = new BitmapData(p.width, p.height, true, 0);
    // cheap glow: the shape stamped in a ring of offsets, faded
    var steps = 16;
    var ct = new openfl.geom.ColorTransform(0, 0, 0, 0.18, (color >> 16) & 255, (color >> 8) & 255, color & 255, 0);
    for (r in [radius, Std.int(radius * 0.6), Std.int(radius * 0.3)])
      for (i in 0...steps)
      {
        var a = i / steps * Math.PI * 2;
        var m = new Matrix();
        m.translate(Math.cos(a) * r, Math.sin(a) * r);
        out.draw(p, m, ct);
      }
    out.copyPixels(p, p.rect, new Point(), null, null, true);
    return out;
  }

  /** Text art in a style; `k` scales titles up. */
  public static function textArt(text:String, style:String, k:Float):BitmapData
  {
    var base:BitmapData = switch (style)
    {
      case 'fnf': boldText(text);
      case 'gold': tinted(boldText(text), 0xFFC83D);
      case 'red': tinted(boldText(text), 0xFF3040);
      case 'pill':
        var t = vcrText(text, 44, 0xFFFFFF, 0x3A0008, 3);
        var w = t.width + 60, h = t.height + 24;
        var b = new BitmapData(w, h, true, 0);
        var r = h / 2;
        for (y in 0...h)
          for (x in 0...w)
          {
            var cx = x < r ? r : (x > w - r ? w - r : x);
            var d = Math.sqrt((x - cx) * (x - cx) + (y - r) * (y - r));
            if (d <= r) b.setPixel32(x, y, d > r - 4 ? 0xFF3A0008 : (y < h / 2 ? 0xFFE0303C : 0xFFB01828));
          }
        b.copyPixels(t, t.rect, new Point(30, 12), null, null, true);
        b;
      case 'neon': glowBehind(vcrText(text, 48, 0xB8F4FF, 0x0A6A9A, 2), 0x30C8FF, 10);
      case 'pixel':
        var small = vcrText(text, 16, 0xFFFFFF, 0x000000, 1);
        var b = new BitmapData(small.width * 3, small.height * 3, true, 0);
        var m = new Matrix();
        m.scale(3, 3);
        b.draw(small, m, null, null, null, false);
        b;
      default: boldText(text);
    }
    if (k == 1.0) return base;
    var out = new BitmapData(Std.int(base.width * k), Std.int(base.height * k), true, 0);
    var m = new Matrix();
    m.scale(k, k);
    out.draw(base, m, null, null, null, true);
    return out;
  }

  static function gradient(a:Int, b:Int, radial:Bool):BitmapData
  {
    var w = 640, h = 360;
    var out = new BitmapData(w, h, false, 0);
    for (y in 0...h)
      for (x in 0...w)
      {
        var t = radial ? Math.min(1, Math.sqrt(Math.pow((x - w / 2) / (w / 2), 2) + Math.pow((y - h * 0.6) / (h * 0.7), 2))) : y / h;
        var r = Std.int(((a >> 16) & 255) * (1 - t) + ((b >> 16) & 255) * t);
        var g = Std.int(((a >> 8) & 255) * (1 - t) + ((b >> 8) & 255) * t);
        var bl = Std.int((a & 255) * (1 - t) + (b & 255) * t);
        out.setPixel(x, y, (r << 16) | (g << 8) | bl);
      }
    return out;
  }

  static function vignette(color:Int):BitmapData
  {
    var w = 640, h = 360;
    var out = new BitmapData(w, h, true, 0);
    for (y in 0...h)
      for (x in 0...w)
      {
        var d = Math.sqrt(Math.pow((x - w / 2) / (w / 2), 2) + Math.pow((y - h / 2) / (h / 2), 2));
        var al = Std.int(Math.max(0, Math.min(1, (d - 0.55) / 0.6)) * 235);
        if (al > 0) out.setPixel32(x, y, (al << 24) | color);
      }
    return out;
  }

  static function scanlines():BitmapData
  {
    var out = new BitmapData(640, 360, true, 0);
    var y = 0;
    while (y < 360)
    {
      out.fillRect(new Rectangle(0, y, 640, 1), 0x55000000);
      y += 3;
    }
    return out;
  }

  static function grain():BitmapData
  {
    var out = new BitmapData(640, 360, true, 0);
    var seed = 12345;
    for (y in 0...360)
      for (x in 0...640)
      {
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
        var v = seed % 255;
        if (v < 40) out.setPixel32(x, y, 0x30000000);
        else if (v > 225) out.setPixel32(x, y, 0x22FFFFFF);
      }
    return out;
  }

  static function bars():BitmapData
  {
    var out = new BitmapData(640, 360, true, 0);
    out.fillRect(new Rectangle(0, 0, 640, 44), 0xFF000000);
    out.fillRect(new Rectangle(0, 316, 640, 44), 0xFF000000);
    return out;
  }

  static function cracks():BitmapData
  {
    var out = new BitmapData(640, 360, true, 0);
    var seed = 777;
    inline function rnd():Float
    {
      seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
      return (seed % 10000) / 10000;
    }
    var cx = 420.0, cy = 140.0;
    for (i in 0...14)
    {
      var a = rnd() * Math.PI * 2;
      var x = cx, y = cy;
      var len = 80 + rnd() * 300;
      var st = 0.0;
      while (st < len)
      {
        a += (rnd() - 0.5) * 0.5;
        x += Math.cos(a) * 2;
        y += Math.sin(a) * 2;
        st += 2;
        if (x < 1 || y < 1 || x > 638 || y > 358) break;
        out.fillRect(new Rectangle(x, y, 2, 2), 0xDDFFFFFF);
        out.fillRect(new Rectangle(x + 1, y + 1, 1, 1), 0x99000000);
      }
    }
    return out;
  }

  /** Small thumbnail (fits in `size` x `size`). */
  public static function thumb(b:BitmapData, size:Int):BitmapData
  {
    var k = Math.min(size / b.width, size / b.height);
    var out = new BitmapData(size, size, true, 0xFF15121C);
    var m = new Matrix();
    m.scale(k, k);
    m.translate((size - b.width * k) / 2, (size - b.height * k) / 2);
    out.draw(b, m, null, null, null, true);
    return out;
  }
}
