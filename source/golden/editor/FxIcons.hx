package golden.editor;

import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import openfl.display.Graphics;
import openfl.display.Shape;
import openfl.geom.Matrix;

/**
 * Golden Engine Event System — icons drawn in code (no image files needed): one recognisable glyph per
 * effect type / browser item kind, plus the category colours shared by the browser tiles, the timeline
 * tracks and the inspector. Glyphs are designed on a 16x16 grid and drawn at any size.
 */
class FxIcons
{
  /** Timeline tracks (top to bottom) with their colours. */
  public static final TRACK_COLORS:Map<String, Int> = [
    'Camera' => 0xFF5CA8FF,
    'Character Animation' => 0xFFFF6B9A,
    'Character Movement' => 0xFFFF9A5C,
    'Screen Effects' => 0xFFB07CFF,
    'Overlays' => 0xFF6FD47A,
    'Text' => 0xFFF5C542,
    'Stage Objects' => 0xFF4FD1C5,
    'Note Layout' => 0xFF5CE1FF,
    'Audio' => 0xFF4ADE80,
    'Scripts' => 0xFF9C9CB4,
    'Player notes' => 0xFF31C8FF,
    'Opponent notes' => 0xFFFF5C8A,
    'Chart events' => 0xFFB98CFF
  ];

  /** Icon for a timeline track header. */
  public static final TRACK_ICONS:Map<String, String> = [
    'Camera' => 'focus', 'Character Animation' => 'anim', 'Character Movement' => 'charMove', 'Screen Effects' => 'flash',
    'Overlays' => 'image', 'Text' => 'text', 'Stage Objects' => 'propMove', 'Note Layout' => 'layout', 'Audio' => 'sound',
    'Scripts' => 'lua', 'Player notes' => 'notes', 'Opponent notes' => 'notes', 'Chart events' => 'event'
  ];

  /** Effects library: category colours and an icon per effect. */
  public static final CATEGORY_COLORS:Map<String, Int> = [
    'Camera Effects' => 0xFF5CA8FF, 'Screen Effects' => 0xFFB07CFF, 'Lighting Effects' => 0xFFFFB347, 'Visual Effects' => 0xFF6FD47A,
    'Transition Effects' => 0xFFFF6B9A
  ];

  public static final LIBRARY_GLYPHS:Map<String, String> = [
    'Camera Shake' => 'shake', 'Camera Zoom' => 'zoom', 'Camera Bounce' => 'bop', 'Camera Rotation' => 'rotate', 'Camera Tilt' => 'rotate',
    'Camera Focus' => 'focus', 'Camera Movement' => 'drift', 'Screen Flash' => 'flash', 'Screen Fade' => 'fade', 'Vignette' => 'vignette',
    'Darkness' => 'moon', 'Blur' => 'blur', 'Chromatic Aberration' => 'glitch', 'Color Grading' => 'color', 'Glitch' => 'glitch',
    'Red Lighting' => 'bulb', 'Blue Lighting' => 'bulb', 'Spotlight' => 'vignette', 'Flickering Lights' => 'bulb', 'Light Pulses' => 'bop',
    'Screen Glow' => 'sun', 'Particles' => 'blur', 'Smoke' => 'smoke', 'Sparks' => 'jumpscare', 'Rain' => 'rain', 'Snow' => 'snow',
    'Distortion' => 'mosaic', 'Static' => 'noise', 'VHS Effect' => 'glitch', 'Fade In' => 'transition', 'Fade Out' => 'transition',
    'Crossfade' => 'transition', 'Glitch Transition' => 'glitch', 'Flash Transition' => 'flash', 'Blackout Transition' => 'moon'
  ];

  public static function trackColor(track:String):Int
    return TRACK_COLORS.get(track) ?? 0xFFC9A040;

  static var cache:Map<String, FlxGraphic> = [];

  /** White glyph on a transparent square (tint it with the sprite colour). */
  public static function glyph(name:String, size:Int):FlxGraphic
  {
    var key = 'fxglyph:$name:$size';
    var g = cache.get(key);
    if (g != null && g.bitmap != null) return g;
    var bmp = new BitmapData(size, size, true, 0);
    var sh = new Shape();
    draw(sh.graphics, name);
    var m = new Matrix();
    m.scale(size / 16, size / 16);
    bmp.draw(sh, m, null, null, null, true);
    g = FlxGraphic.fromBitmapData(bmp, false, key);
    g.persist = true;
    g.destroyOnNoUse = false;
    cache.set(key, g);
    return g;
  }

  /** The raw glyph bitmap (for drawing into the timeline bitmap). */
  public static function glyphBitmap(name:String, size:Int):BitmapData
    return glyph(name, size).bitmap;

  /** A browser tile picture: rounded card in the category colour with the glyph in white. */
  public static function tile(name:String, color:Int, w:Int, h:Int):FlxGraphic
  {
    var key = 'fxtile:$name:$color:$w:$h';
    var g = cache.get(key);
    if (g != null && g.bitmap != null) return g;
    var bmp = new BitmapData(w, h, true, 0);
    var sh = new Shape();
    var gr = sh.graphics;
    // card: darker base with a coloured gradient-ish top band
    gr.beginFill(darken(color, 0.55), 1);
    gr.drawRoundRect(0, 0, w, h, 14, 14);
    gr.endFill();
    gr.beginFill(color, 0.85);
    gr.drawRoundRect(0, 0, w, h * 0.78, 14, 14);
    gr.endFill();
    gr.beginFill(0xFFFFFF, 0.10);
    gr.drawRoundRect(2, 2, w - 4, h * 0.30, 10, 10);
    gr.endFill();
    bmp.draw(sh, null, null, null, null, true);
    var gs = Std.int(Math.min(w, h) * 0.46);
    var gl = new Shape();
    draw(gl.graphics, name, 0x16101E);
    var m = new Matrix();
    m.scale(gs / 16, gs / 16);
    m.translate((w - gs) / 2, h * 0.39 - gs / 2);
    bmp.draw(gl, m, null, null, null, true);
    g = FlxGraphic.fromBitmapData(bmp, false, key);
    g.persist = true;
    g.destroyOnNoUse = false;
    cache.set(key, g);
    return g;
  }

  public static function darken(c:Int, k:Float):Int
  {
    var r = Std.int(((c >> 16) & 0xFF) * k), gg = Std.int(((c >> 8) & 0xFF) * k), b = Std.int((c & 0xFF) * k);
    return (r << 16) | (gg << 8) | b;
  }

  /** Glyph name for an effect type / browser item. */
  public static function forItem(kind:String, ?type:String):String
  {
    return switch (kind)
    {
      case 'fx': switch (type)
        {
          case 'flicker': 'bulb';
          case 'pulse': 'bop';
          case 'glow': 'sun';
          case 'particles': 'snow';
          case 'static': 'noise';
          case null: 'event';
          default: type;
        }
      case 'preset' | 'mypreset': 'preset';
      case 'grade': 'color';
      case 'textstyle': 'text';
      case 'addchar': 'addchar';
      case 'addprop': 'image';
      case 'script' | 'newlua': 'lua';
      case 'haxe' | 'newhaxe': 'code';
      case 'scripteditor': 'code';
      default: 'event';
    }
  }

  // ---- glyphs (16x16 design grid) -----------------------------------------------------------------

  static function draw(g:Graphics, name:String, col:Int = 0xFFFFFF):Void
  {
    inline function fill()
      g.beginFill(col, 1);
    inline function line(w:Float = 1.6)
      g.lineStyle(w, col, 1, true);
    switch (name)
    {
      case 'focus': // camera body + lens
        fill();
        g.drawRoundRect(1, 4, 10, 8, 3, 3);
        g.endFill();
        fill();
        g.moveTo(11, 7);
        g.lineTo(15, 4.5);
        g.lineTo(15, 11.5);
        g.lineTo(11, 9);
        g.endFill();
      case 'zoom': // magnifier with +
        line(1.8);
        g.drawCircle(6.5, 6.5, 4.5);
        g.moveTo(10, 10);
        g.lineTo(14.5, 14.5);
        g.moveTo(4.5, 6.5);
        g.lineTo(8.5, 6.5);
        g.moveTo(6.5, 4.5);
        g.lineTo(6.5, 8.5);
      case 'bop': // pulse rings
        line(1.6);
        g.drawCircle(8, 8, 2);
        g.drawCircle(8, 8, 5);
        line(1);
        g.drawCircle(8, 8, 7.2);
      case 'rotate': // circular arrow
        line(1.8);
        g.moveTo(13, 8);
        g.curveTo(13, 13, 8, 13);
        g.curveTo(3, 13, 3, 8);
        g.curveTo(3, 3, 8, 3);
        g.lineStyle(0, 0, 0);
        fill();
        g.moveTo(8, 0.5);
        g.lineTo(11.5, 3);
        g.lineTo(8, 5.5);
        g.endFill();
      case 'drift': // wavy arrow
        line(1.6);
        g.moveTo(1, 10);
        g.curveTo(4, 5, 7, 9);
        g.curveTo(10, 13, 12.5, 7.5);
        g.lineStyle(0, 0, 0);
        fill();
        g.moveTo(15, 5);
        g.lineTo(13.8, 9.6);
        g.lineTo(10.6, 6.4);
        g.endFill();
      case 'shake': // zigzag
        line(1.8);
        g.moveTo(1, 8);
        g.lineTo(4, 3);
        g.lineTo(7, 13);
        g.lineTo(10, 3);
        g.lineTo(13, 13);
        g.lineTo(15, 8);
      case 'flash': // lightning bolt
        fill();
        g.moveTo(9.5, 0.5);
        g.lineTo(3, 9);
        g.lineTo(7.5, 9);
        g.lineTo(6, 15.5);
        g.lineTo(13, 6.5);
        g.lineTo(8.5, 6.5);
        g.endFill();
      case 'fade': // half-filled circle
        line(1.4);
        g.drawCircle(8, 8, 6);
        g.lineStyle(0, 0, 0);
        fill();
        g.moveTo(8, 2);
        g.curveTo(14, 2, 14, 8);
        g.curveTo(14, 14, 8, 14);
        g.lineTo(8, 2);
        g.endFill();
      case 'color': // palette dots
        line(1.3);
        g.drawCircle(8, 8, 6.5);
        g.lineStyle(0, 0, 0);
        fill();
        g.drawCircle(5.5, 6, 1.5);
        g.drawCircle(9, 4.6, 1.5);
        g.drawCircle(11.6, 7.6, 1.5);
        g.drawCircle(9.6, 11.2, 1.7);
        g.endFill();
      case 'vignette': // frame with dark corners
        line(1.4);
        g.drawRoundRect(1, 2, 14, 12, 3, 3);
        g.lineStyle(0, 0, 0);
        fill();
        g.drawEllipse(4, 5, 8, 6);
        g.endFill();
      case 'bars': // letterbox
        fill();
        g.drawRect(1, 2, 14, 3);
        g.drawRect(1, 11, 14, 3);
        g.endFill();
        line(1);
        g.drawRect(1.5, 6, 13, 4);
      case 'blur': // soft dots
        fill();
        for (i in 0...3)
          for (j in 0...3)
            g.drawCircle(3.5 + i * 4.5, 3.5 + j * 4.5, 1.2 + ((i + j) % 2) * 0.6);
        g.endFill();
      case 'glitch': // offset slices
        fill();
        g.drawRect(1, 2, 10, 3);
        g.drawRect(5, 6.5, 10, 3);
        g.drawRect(2, 11, 9, 3);
        g.endFill();
      case 'mosaic': // pixel grid
        fill();
        for (i in 0...4)
          for (j in 0...4)
            if ((i + j) % 2 == 0) g.drawRect(1 + i * 3.6, 1 + j * 3.6, 3.2, 3.2);
        g.endFill();
      case 'image': // picture frame with mountain and sun
        line(1.4);
        g.drawRoundRect(1, 2, 14, 12, 3, 3);
        g.lineStyle(0, 0, 0);
        fill();
        g.moveTo(2.5, 12.5);
        g.lineTo(6.5, 7);
        g.lineTo(9, 10);
        g.lineTo(10.5, 8.5);
        g.lineTo(13.5, 12.5);
        g.endFill();
        fill();
        g.drawCircle(11, 5.5, 1.4);
        g.endFill();
      case 'text': // a bold T
        fill();
        g.drawRect(2, 2, 12, 3);
        g.drawRect(6.5, 2, 3, 12);
        g.endFill();
      case 'jumpscare': // exclamation in a burst
        fill();
        g.moveTo(8, 0.5);
        g.lineTo(10, 5);
        g.lineTo(15, 5);
        g.lineTo(11, 9);
        g.lineTo(13, 15);
        g.lineTo(8, 11.5);
        g.lineTo(3, 15);
        g.lineTo(5, 9);
        g.lineTo(1, 5);
        g.lineTo(6, 5);
        g.endFill();
      case 'anim' | 'addchar': // figure with raised arm (a pose)
        fill();
        g.drawCircle(8, 3.2, 2.4);
        g.endFill();
        line(2);
        g.moveTo(8, 6);
        g.lineTo(8, 10.5);
        g.moveTo(8, 7);
        g.lineTo(12.5, 3.5);
        g.moveTo(8, 7);
        g.lineTo(3.5, 9);
        g.moveTo(8, 10.5);
        g.lineTo(5, 15);
        g.moveTo(8, 10.5);
        g.lineTo(11, 15);
        if (name == 'addchar')
        {
          line(1.6);
          g.moveTo(12.5, 10);
          g.lineTo(12.5, 15);
          g.moveTo(10, 12.5);
          g.lineTo(15, 12.5);
        }
      case 'charMove': // figure with motion arrow
        fill();
        g.drawCircle(5.5, 3.2, 2.3);
        g.endFill();
        line(2);
        g.moveTo(5.5, 6);
        g.lineTo(5.5, 11);
        g.moveTo(5.5, 11);
        g.lineTo(3, 15);
        g.moveTo(5.5, 11);
        g.lineTo(8, 15);
        line(1.6);
        g.moveTo(9, 8);
        g.lineTo(14.5, 8);
        g.moveTo(12, 5.5);
        g.lineTo(14.5, 8);
        g.lineTo(12, 10.5);
      case 'propMove': // box with arrows
        line(1.5);
        g.drawRect(2, 5, 8, 8);
        g.moveTo(10, 3);
        g.lineTo(14.5, 3);
        g.lineTo(14.5, 7.5);
        g.moveTo(9, 8);
        g.lineTo(14.5, 3);
      case 'layout' | 'notes': // four note arrows
        fill();
        // left
        g.moveTo(0.5, 8);
        g.lineTo(4, 4.5);
        g.lineTo(4, 11.5);
        g.endFill();
        fill();
        g.moveTo(6, 4);
        g.lineTo(9.5, 4);
        g.lineTo(7.75, 0.8);
        g.endFill();
        fill();
        g.moveTo(6, 12);
        g.lineTo(9.5, 12);
        g.lineTo(7.75, 15.2);
        g.endFill();
        fill();
        g.moveTo(15.5, 8);
        g.lineTo(12, 4.5);
        g.lineTo(12, 11.5);
        g.endFill();
      case 'speed': // gauge
        line(1.6);
        g.moveTo(2, 12);
        g.curveTo(2, 3, 8, 3);
        g.curveTo(14, 3, 14, 12);
        g.moveTo(8, 11);
        g.lineTo(11.5, 6);
        g.lineStyle(0, 0, 0);
        fill();
        g.drawCircle(8, 11, 1.6);
        g.endFill();
      case 'sound': // speaker with waves
        fill();
        g.moveTo(1, 6);
        g.lineTo(4, 6);
        g.lineTo(8, 2.5);
        g.lineTo(8, 13.5);
        g.lineTo(4, 10);
        g.lineTo(1, 10);
        g.endFill();
        line(1.4);
        g.moveTo(10.5, 5.5);
        g.curveTo(12, 8, 10.5, 10.5);
        g.moveTo(12.5, 3.5);
        g.curveTo(15.5, 8, 12.5, 12.5);
      case 'lua' | 'code' | 'event': // < / > brackets (event = diamond)
        if (name == 'event')
        {
          fill();
          g.moveTo(8, 1);
          g.lineTo(15, 8);
          g.lineTo(8, 15);
          g.lineTo(1, 8);
          g.endFill();
        }
        else
        {
          line(1.8);
          g.moveTo(5, 3.5);
          g.lineTo(1.5, 8);
          g.lineTo(5, 12.5);
          g.moveTo(11, 3.5);
          g.lineTo(14.5, 8);
          g.lineTo(11, 12.5);
          g.moveTo(9.5, 2.5);
          g.lineTo(6.5, 13.5);
        }
      case 'preset': // star
        fill();
        var pts = [];
        for (i in 0...10)
        {
          var a = -Math.PI / 2 + i * Math.PI / 5;
          var r = i % 2 == 0 ? 7.5 : 3.2;
          pts.push({x: 8 + Math.cos(a) * r, y: 8.5 + Math.sin(a) * r});
        }
        g.moveTo(pts[0].x, pts[0].y);
        for (p in pts)
          g.lineTo(p.x, p.y);
        g.endFill();
      case 'rain': // slanted streaks
        line(1.4);
        for (i in 0...4)
        {
          g.moveTo(3 + i * 3.5, 2 + (i % 2) * 3);
          g.lineTo(1 + i * 3.5, 8 + (i % 2) * 3);
          g.moveTo(4 + i * 3.5, 9 + (i % 2) * 2);
          g.lineTo(2.5 + i * 3.5, 14);
        }
      case 'snow': // snowflake
        line(1.5);
        for (i in 0...3)
        {
          var a = i * Math.PI / 3;
          g.moveTo(8 + Math.cos(a) * 6.5, 8 + Math.sin(a) * 6.5);
          g.lineTo(8 - Math.cos(a) * 6.5, 8 - Math.sin(a) * 6.5);
        }
      case 'smoke': // puffs
        fill();
        g.drawCircle(5, 10, 3.5);
        g.drawCircle(9, 8, 4);
        g.drawCircle(11.5, 11, 3);
        g.drawCircle(7, 4.5, 2.5);
        g.endFill();
      case 'bulb': // light bulb
        fill();
        g.drawCircle(8, 6.5, 5);
        g.drawRect(5.5, 10, 5, 3);
        g.drawRect(6.5, 13.5, 3, 1.5);
        g.endFill();
      case 'sun': // glow: circle with rays
        fill();
        g.drawCircle(8, 8, 3.5);
        g.endFill();
        line(1.4);
        for (i in 0...8)
        {
          var a = i * Math.PI / 4;
          g.moveTo(8 + Math.cos(a) * 5.2, 8 + Math.sin(a) * 5.2);
          g.lineTo(8 + Math.cos(a) * 7.4, 8 + Math.sin(a) * 7.4);
        }
      case 'moon': // darkness: crescent
        fill();
        g.moveTo(10, 1.5);
        g.curveTo(1, 1.5, 1, 8);
        g.curveTo(1, 14.5, 10, 14.5);
        g.curveTo(5, 12, 5, 8);
        g.curveTo(5, 4, 10, 1.5);
        g.endFill();
      case 'noise': // TV static
        fill();
        var seeds = [3, 7, 1, 12, 5, 9, 14, 2, 11, 6, 0, 13, 8, 4, 10, 15];
        for (i in 0...16)
          g.drawRect((seeds[i] % 4) * 3.6 + 1 + (i % 4) * 0.2, Std.int(i / 4) * 3.6 + 1, 2.4 + (i % 3) * 0.6, 2.4);
        g.endFill();
      case 'transition': // a split screen sliding
        fill();
        g.moveTo(1, 2);
        g.lineTo(9, 2);
        g.lineTo(6, 14);
        g.lineTo(1, 14);
        g.endFill();
        line(1.4);
        g.moveTo(10.5, 2);
        g.lineTo(15, 2);
        g.lineTo(15, 14);
        g.lineTo(7.5, 14);
        g.lineTo(10.5, 2);
      default: // dot
        fill();
        g.drawCircle(8, 8, 4);
        g.endFill();
    }
    g.lineStyle(0, 0, 0);
  }
}
