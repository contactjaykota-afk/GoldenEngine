package golden.editor;

import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
 * Golden Engine — makes a complete FNF note skin from ONE note image:
 *
 *  - the four directions (the image is rotated from the direction it points in),
 *  - coloured notes (the image's brightness times each direction's colour, so outlines stay dark),
 *  - receptors: static (grey-blue like FNF's), pressed (darker, smaller) and a 4-frame confirm glow,
 *  - hold pieces and hold ends for each direction (FNF's 8-column hold strip).
 *
 * Every piece is a separate image ("part") that the Note Skin Editor can show, repaint and erase before it
 * is packed into the Sparrow sheets the game uses (see `pack`).
 */
class NoteSkinGenerator
{
  public static final DIRS:Array<String> = ['left', 'down', 'up', 'right'];
  public static final FNF_COLORS:Array<Int> = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F];

  /** Size of one note / receptor frame (FNF's are ~157 px, shown at scale 0.7). */
  public static inline var CELL:Int = 160;

  /** FNF hold strip: 8 columns (piece + end per direction), 52 x 87 px each. */
  public static inline var HOLD_W:Int = 52;

  public static inline var HOLD_H:Int = 87;

  /** Note splash frames: 260 x 260, 4 frames, 2 variants per direction. */
  public static inline var SPLASH:Int = 260;

  public static inline var SPLASH_FRAMES:Int = 4;

  static final ANGLE:Map<String, Int> = ['up' => 0, 'right' => 90, 'down' => 180, 'left' => 270];

  /** All part keys, in packing order. */
  public static function partKeys():Array<String>
  {
    var out:Array<String> = [];
    for (d in DIRS)
    {
      out.push('note-$d');
      out.push('static-$d');
      out.push('press-$d');
      for (i in 0...4)
        out.push('confirm-$d-$i');
      out.push('hold-$d');
      out.push('end-$d');
      for (v in 0...2)
        for (f in 0...SPLASH_FRAMES)
          out.push('splash-$d-$v-$f');
    }
    return out;
  }

  /** Fit the source note in a CELL x CELL frame (keeps proportions, ~150 px). */
  static function fit(src:BitmapData):BitmapData
  {
    var out = new BitmapData(CELL, CELL, true, 0);
    var k = Math.min(150 / src.width, 150 / src.height);
    var m = new Matrix();
    m.scale(k, k);
    m.translate((CELL - src.width * k) / 2, (CELL - src.height * k) / 2);
    out.draw(src, m, null, null, null, true);
    return out;
  }

  /** Rotate a square frame by a multiple of 90 degrees around its centre. */
  static function rotate(b:BitmapData, deg:Int):BitmapData
  {
    var out = new BitmapData(b.width, b.height, true, 0);
    var m = new Matrix();
    m.translate(-b.width / 2, -b.height / 2);
    m.rotate(deg * Math.PI / 180);
    m.translate(b.width / 2, b.height / 2);
    out.draw(b, m, null, null, null, false);
    return out;
  }

  /** Brightness of every pixel times a colour (alpha kept). mix = how much white is added (0..1). */
  public static function tint(b:BitmapData, color:Int, mix:Float = 0, mul:Float = 1):BitmapData
  {
    var out = b.clone();
    var cr = (color >> 16) & 255, cg = (color >> 8) & 255, cb = color & 255;
    for (y in 0...out.height)
      for (x in 0...out.width)
      {
        var p = out.getPixel32(x, y);
        var a = (p >>> 24) & 255;
        if (a == 0) continue;
        var l = (0.3 * ((p >> 16) & 255) + 0.59 * ((p >> 8) & 255) + 0.11 * (p & 255)) / 255 * mul;
        var r = Std.int(Math.min(255, (cr * l) * (1 - mix) + 255 * l * mix));
        var g = Std.int(Math.min(255, (cg * l) * (1 - mix) + 255 * l * mix));
        var bl = Std.int(Math.min(255, (cb * l) * (1 - mix) + 255 * l * mix));
        out.setPixel32(x, y, (a << 24) | (r << 16) | (g << 8) | bl);
      }
    return out;
  }

  /** Scale a frame around its centre (same frame size). */
  static function scaled(b:BitmapData, k:Float):BitmapData
  {
    var out = new BitmapData(b.width, b.height, true, 0);
    var m = new Matrix();
    m.translate(-b.width / 2, -b.height / 2);
    m.scale(k, k);
    m.translate(b.width / 2, b.height / 2);
    out.draw(b, m, null, null, null, true);
    return out;
  }

  /** Soft glow around the opaque pixels (box-blurred alpha mask in a colour), drawn behind `b`. */
  static function glow(b:BitmapData, color:Int, radius:Int, strength:Float):BitmapData
  {
    var w = b.width, h = b.height;
    var a = new haxe.ds.Vector<Float>(w * h);
    for (y in 0...h)
      for (x in 0...w)
        a[y * w + x] = ((b.getPixel32(x, y) >>> 24) & 255) / 255;
    // two passes of a separable box blur
    var tmp = new haxe.ds.Vector<Float>(w * h);
    for (pass in 0...2)
    {
      for (y in 0...h)
      {
        var sum = 0.0;
        for (x in -radius...radius + 1)
          sum += a[y * w + Std.int(Math.max(0, Math.min(w - 1, x)))];
        for (x in 0...w)
        {
          tmp[y * w + x] = sum / (radius * 2 + 1);
          sum += a[y * w + Std.int(Math.min(w - 1, x + radius + 1))] - a[y * w + Std.int(Math.max(0, x - radius))];
        }
      }
      for (x in 0...w)
      {
        var sum = 0.0;
        for (y in -radius...radius + 1)
          sum += tmp[Std.int(Math.max(0, Math.min(h - 1, y))) * w + x];
        for (y in 0...h)
        {
          a[y * w + x] = sum / (radius * 2 + 1);
          sum += tmp[Std.int(Math.min(h - 1, y + radius + 1)) * w + x] - tmp[Std.int(Math.max(0, y - radius)) * w + x];
        }
      }
    }
    var out = new BitmapData(w, h, true, 0);
    var lc = lighten(color, 0.45);
    for (y in 0...h)
      for (x in 0...w)
      {
        var al = Std.int(Math.min(255, a[y * w + x] * 255 * strength * 1.6));
        if (al > 0) out.setPixel32(x, y, (al << 24) | lc);
      }
    out.copyPixels(b, b.rect, new Point(), null, null, true);
    return out;
  }

  static function lighten(c:Int, k:Float):Int
  {
    var r = (c >> 16) & 255, g = (c >> 8) & 255, b = c & 255;
    return (Std.int(r + (255 - r) * k) << 16) | (Std.int(g + (255 - g) * k) << 8) | Std.int(b + (255 - b) * k);
  }

  static function darken(c:Int, k:Float):Int
    return (Std.int(((c >> 16) & 255) * k) << 16) | (Std.int(((c >> 8) & 255) * k) << 8) | Std.int((c & 255) * k);

  /** Hold piece (tileable bar) or end (bar with a rounded bottom), in a direction's colour. */
  static function holdPart(color:Int, end:Bool):BitmapData
  {
    var b = new BitmapData(HOLD_W, HOLD_H, true, 0);
    var bw = 30.0, x0 = (HOLD_W - bw) / 2, outline = 4.0;
    var dark = 0xFF000000 | darken(color, 0.35);
    var fill = 0xFF000000 | color;
    var light = 0xFF000000 | lighten(color, 0.35);
    var bottom = end ? HOLD_H - bw / 2 - 2 : HOLD_H;
    b.fillRect(new Rectangle(x0, 0, bw, bottom), dark);
    b.fillRect(new Rectangle(x0 + outline, 0, bw - outline * 2, bottom), fill);
    b.fillRect(new Rectangle(x0 + outline + 3, 0, 4, bottom), light); // shine
    if (end)
    {
      var cx = HOLD_W / 2, cy = bottom, r = bw / 2;
      for (y in Std.int(cy)...HOLD_H)
        for (x in 0...HOLD_W)
        {
          var d = Math.sqrt((x + 0.5 - cx) * (x + 0.5 - cx) + (y + 0.5 - cy) * (y + 0.5 - cy));
          if (d <= r) b.setPixel32(x, y, d <= r - outline ? fill : dark);
        }
    }
    return b;
  }

  /** One frame of a splash: an expanding ring and droplets in the direction's colour, fading out. */
  static function splashFrame(color:Int, variant:Int, frame:Int):BitmapData
  {
    var b = new BitmapData(SPLASH, SPLASH, true, 0);
    var cx = SPLASH / 2, cy = SPLASH / 2;
    var t = (frame + 1) / SPLASH_FRAMES;
    var r = 30 + t * 85;
    var thick = 18 * (1 - t) + 4;
    var a = Std.int(255 * (1 - t * 0.75));
    var light = lighten(color, 0.35);
    var col = (a << 24) | light;
    var r2o = r * r, r2i = Math.max(0, r - thick) * Math.max(0, r - thick);
    for (y in 0...SPLASH)
      for (x in 0...SPLASH)
      {
        var dx = x + 0.5 - cx, dy = y + 0.5 - cy;
        var d2 = dx * dx + dy * dy;
        if (d2 <= r2o && d2 >= r2i) b.setPixel32(x, y, col);
      }
    // droplets flying out
    var n = 8;
    for (i in 0...n)
    {
      var ang = (i / n) * Math.PI * 2 + (variant == 1 ? Math.PI / n : 0);
      var dist = r + 14 + t * 20;
      var px = cx + Math.cos(ang) * dist, py = cy + Math.sin(ang) * dist;
      var pr = 9 * (1 - t) + 3;
      var dcol = (a << 24) | (variant == 1 ? 0xFFFFFF : light);
      for (y in Std.int(py - pr)...Std.int(py + pr) + 1)
        for (x in Std.int(px - pr)...Std.int(px + pr) + 1)
          if (x >= 0 && y >= 0 && x < SPLASH && y < SPLASH && (x - px) * (x - px) + (y - py) * (y - py) <= pr * pr) b.setPixel32(x, y, dcol);
    }
    return b;
  }

  /**
   * Generate all parts. `pointsTo` = the direction the source image's arrow points in. `colors` = the four
   * direction colours (0xRRGGBB); with `keepColors` the notes keep the image's own colours (only rotated).
   */
  public static function generate(src:BitmapData, pointsTo:String, colors:Array<Int>, keepColors:Bool = false, glowStrength:Float = 1.0):Map<String, BitmapData>
  {
    var parts:Map<String, BitmapData> = [];
    var base = fit(src);
    var srcAngle = ANGLE.get(pointsTo) ?? 0;
    for (i in 0...4)
    {
      var d = DIRS[i];
      var c = colors[i] & 0xFFFFFF;
      var rot = rotate(base, ((ANGLE.get(d) - srcAngle) + 360) % 360);
      var note = keepColors ? rot.clone() : tint(rot, c);
      parts.set('note-$d', note);
      parts.set('static-$d', tint(rot, 0x87A3AD));
      parts.set('press-$d', scaled(tint(rot, darken(c, 0.75), 0.15, 0.85), 0.9));
      for (f in 0...4)
      {
        var k = 1.1 - f * 0.033;
        var bright = keepColors ? rot.clone() : tint(rot, c, 0.3, 1.15);
        parts.set('confirm-$d-$f', glow(scaled(bright, k), c, 10, glowStrength * (1 - f * 0.2)));
      }
      parts.set('hold-$d', holdPart(c, false));
      parts.set('end-$d', holdPart(c, true));
      for (v in 0...2)
        for (f in 0...SPLASH_FRAMES)
          parts.set('splash-$d-$v-$f', splashFrame(c, v, f));
    }
    return parts;
  }

  static function cap(s:String):String
    return s.charAt(0).toUpperCase() + s.substr(1);

  /**
   * Pack parts into FNF assets: notes sheet + XML (noteLeft0000...), receptor sheet + XML (staticLeft0000,
   * pressLeft0000, confirmLeft0000-0003...) and the 8-column hold strip.
   */
  public static function pack(parts:Map<String, BitmapData>):{notes:BitmapData, notesXml:String, strum:BitmapData, strumXml:String, hold:BitmapData,
    splash:BitmapData, splashXml:String}
  {
    // notes: 4 frames in a row
    var notes = new BitmapData(CELL * 4, CELL, true, 0);
    var nx = new StringBuf();
    nx.add('<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas imagePath="notes.png">\n');
    for (i in 0...4)
    {
      var d = DIRS[i];
      notes.copyPixels(parts.get('note-$d'), new Rectangle(0, 0, CELL, CELL), new Point(i * CELL, 0));
      nx.add('  <SubTexture name="note${cap(d)}0000" x="${i * CELL}" y="0" width="$CELL" height="$CELL"/>\n');
    }
    nx.add('</TextureAtlas>\n');
    // receptors: one row per direction: static, press, confirm x4
    var strum = new BitmapData(CELL * 6, CELL * 4, true, 0);
    var sx = new StringBuf();
    sx.add('<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas imagePath="strumline.png">\n');
    for (i in 0...4)
    {
      var d = DIRS[i];
      var row:Array<{key:String, name:String}> = [
        {key: 'static-$d', name: 'static${cap(d)}0000'}, {key: 'press-$d', name: 'press${cap(d)}0000'}];
      for (f in 0...4)
        row.push({key: 'confirm-$d-$f', name: 'confirm${cap(d)}000$f'});
      for (j in 0...row.length)
      {
        strum.copyPixels(parts.get(row[j].key), new Rectangle(0, 0, CELL, CELL), new Point(j * CELL, i * CELL));
        sx.add('  <SubTexture name="${row[j].name}" x="${j * CELL}" y="${i * CELL}" width="$CELL" height="$CELL"/>\n');
      }
    }
    sx.add('</TextureAtlas>\n');
    // hold strip: piece, end per direction
    var hold = new BitmapData(HOLD_W * 8, HOLD_H, true, 0);
    for (i in 0...4)
    {
      hold.copyPixels(parts.get('hold-${DIRS[i]}'), new Rectangle(0, 0, HOLD_W, HOLD_H), new Point(i * 2 * HOLD_W, 0));
      hold.copyPixels(parts.get('end-${DIRS[i]}'), new Rectangle(0, 0, HOLD_W, HOLD_H), new Point((i * 2 + 1) * HOLD_W, 0));
    }
    // splashes: one row per direction, 2 variants x 4 frames ("splash1 left0000"...)
    var splash = new BitmapData(SPLASH * 2 * SPLASH_FRAMES, SPLASH * 4, true, 0);
    var px = new StringBuf();
    px.add('<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas imagePath="splashes.png">\n');
    for (i in 0...4)
      for (v in 0...2)
        for (f in 0...SPLASH_FRAMES)
        {
          var bmp = parts.get('splash-${DIRS[i]}-$v-$f');
          if (bmp == null) continue;
          var x = (v * SPLASH_FRAMES + f) * SPLASH, y = i * SPLASH;
          splash.copyPixels(bmp, new Rectangle(0, 0, SPLASH, SPLASH), new Point(x, y));
          px.add('  <SubTexture name="splash${v + 1} ${DIRS[i]}000$f" x="$x" y="$y" width="$SPLASH" height="$SPLASH"/>\n');
        }
    px.add('</TextureAtlas>\n');
    return {notes: notes, notesXml: nx.toString(), strum: strum, strumXml: sx.toString(), hold: hold, splash: splash, splashXml: px.toString()};
  }

  /** Note-style JSON parts pointing at packed assets in images/<dir>/. */
  public static function applyToStyle(style:Dynamic, dir:String):Void
  {
    if (style.assets == null) style.assets = {};
    var nd:Dynamic = {};
    for (d in DIRS)
      Reflect.setField(nd, d, {prefix: 'note${cap(d)}'});
    style.assets.note = {assetPath: '$dir/notes', scale: 0.7, data: nd};
    var sd:Dynamic = {};
    for (d in DIRS)
    {
      Reflect.setField(sd, '${d}Static', {prefix: 'static${cap(d)}0'});
      Reflect.setField(sd, '${d}Press', {prefix: 'press${cap(d)}0'});
      Reflect.setField(sd, '${d}Confirm', {prefix: 'confirm${cap(d)}0'});
      Reflect.setField(sd, '${d}ConfirmHold', {prefix: 'confirm${cap(d)}0'});
    }
    style.assets.noteStrumline = {assetPath: '$dir/strumline', scale: 0.7, offsets: [0, 0], data: sd};
    style.assets.holdNote = {assetPath: '$dir/hold', scale: 0.7, data: {}};
    var spd:Dynamic = {enabled: true};
    for (d in DIRS)
      Reflect.setField(spd, '${d}Splashes', [{prefix: 'splash1 ${d}0'}, {prefix: 'splash2 ${d}0'}]);
    style.assets.noteSplash = {assetPath: '$dir/splashes', alpha: 0.85, offsets: [-25, -25], data: spd};
  }
}
