package golden.editor.anim;

import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

/**
 * Golden Engine Animation Studio — draws an "open mouth" version of a part so a character can talk,
 * without the user drawing it (they can repaint it afterwards with the brush/eraser):
 *  - a mouth part: an open mouth (dark inside, tongue, teeth) sized to the original mouth;
 *  - a face/head part: the same drawing with an open mouth painted on its lower middle.
 */
class MouthGen
{
  static function bounds(b:BitmapData):Rectangle
  {
    var r = b.getColorBoundsRect(0xFF000000, 0x00000000, false);
    return (r.width <= 0 || r.height <= 0) ? new Rectangle(0, 0, b.width, b.height) : r;
  }

  static function drawOpen(s:Shape, cx:Float, cy:Float, w:Float, h:Float, outline:Float):Void
  {
    var g = s.graphics;
    g.lineStyle(outline, 0x1A1424);
    g.beginFill(0x5A0A1E);
    g.drawEllipse(cx - w / 2, cy - h / 2, w, h);
    g.endFill();
    g.lineStyle(0, 0, 0);
    // teeth
    g.beginFill(0xFFFFFF);
    g.drawRect(cx - w * 0.3, cy - h / 2 + outline * 0.6, w * 0.6, Math.max(2, h * 0.16));
    g.endFill();
    // tongue
    g.beginFill(0xE0506E);
    g.drawEllipse(cx - w * 0.28, cy + h * 0.05, w * 0.56, h * 0.36);
    g.endFill();
  }

  /** `role`: mouth | face | head (anything else is treated like a head). */
  public static function openMouth(src:BitmapData, role:String):BitmapData
  {
    var r = bounds(src);
    var s = new Shape();
    var out:BitmapData;
    if (role == 'mouth')
    {
      // taller canvas so the open mouth fits; keep the width (and the pivot's x)
      var h = Std.int(Math.max(src.height, r.height * 2.4 + 8));
      out = new BitmapData(src.width, h, true, 0);
      var w = Math.max(10, r.width * 0.9), mh = Math.max(10, r.height * 2.2);
      drawOpen(s, r.x + r.width / 2, r.y + r.height / 2 + mh * 0.25, w, mh, Math.max(2, r.width * 0.06));
    }
    else
    {
      out = src.clone();
      var w = r.width * 0.26, mh = r.height * 0.15;
      drawOpen(s, r.x + r.width / 2, r.y + r.height * 0.74, w, mh, Math.max(2, r.width * 0.02));
    }
    out.draw(s, new Matrix(), null, null, null, true);
    return out;
  }
}
