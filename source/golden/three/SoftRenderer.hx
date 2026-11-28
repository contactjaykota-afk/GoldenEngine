package golden.three;

import golden.three.ObjModel.Vec3;
import openfl.display.BitmapData;

/**
 * Golden Engine — draws an ObjModel into a BitmapData on the CPU: flat-shaded triangles with a depth
 * buffer and one directional light. Works on every renderer (no shaders); fine for a few thousand
 * triangles at small sizes. Optional wireframe overlay.
 */
class SoftRenderer
{
  public var width(default, null):Int;
  public var height(default, null):Int;
  public var yaw:Float = 30;
  public var pitch:Float = 20;
  public var distance:Float = 5;
  public var fov:Float = 45;
  public var color:Int = 0xFFC83D;
  public var materialColors:Map<String, Int> = [];
  public var wireframe:Bool = false;
  public var background:Int = 0x00000000;
  public var lastTriangles:Int = 0;

  var depth:haxe.ds.Vector<Float>;

  public function new(w:Int, h:Int)
  {
    width = w;
    height = h;
    depth = new haxe.ds.Vector<Float>(w * h);
  }

  public function render(m:ObjModel, out:BitmapData):Void
  {
    out.lock();
    out.fillRect(out.rect, background);
    for (i in 0...depth.length)
      depth[i] = 1e30;
    var proj:Array<Vec3> = [];
    var rot:Array<Vec3> = [];
    for (v in m.vertices)
    {
      var r = Project3D.rotate(v, yaw, pitch);
      rot.push(r);
      proj.push(Project3D.project(r, distance, fov, width, height));
    }
    var light = {x: -0.4, y: 0.7, z: -0.6};
    var ll = Math.sqrt(light.x * light.x + light.y * light.y + light.z * light.z);
    light = {x: light.x / ll, y: light.y / ll, z: light.z / ll};
    var drawn = 0;
    for (t in 0...m.triangleCount())
    {
      var ia = m.triangles[t * 3], ib = m.triangles[t * 3 + 1], ic = m.triangles[t * 3 + 2];
      var a = proj[ia], b = proj[ib], c = proj[ic];
      if (!Project3D.facing(a, b, c)) continue;
      // light from the rotated face normal
      var ra = rot[ia], rb = rot[ib], rc = rot[ic];
      var ux = rb.x - ra.x, uy = rb.y - ra.y, uz = rb.z - ra.z;
      var vx = rc.x - ra.x, vy = rc.y - ra.y, vz = rc.z - ra.z;
      var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      var nl = Math.sqrt(nx * nx + ny * ny + nz * nz);
      var shade = nl == 0 ? 0.5 : 0.35 + 0.65 * Math.max(0, -(nx * light.x + ny * light.y + nz * light.z) / nl);
      var base = materialColors.get(m.materials[t]) ?? color;
      var col = 0xFF000000 | (Std.int(((base >> 16) & 255) * shade) << 16) | (Std.int(((base >> 8) & 255) * shade) << 8) | Std.int((base & 255) * shade);
      fill(out, a, b, c, col);
      drawn++;
      if (wireframe)
      {
        line(out, a, b);
        line(out, b, c);
        line(out, c, a);
      }
    }
    lastTriangles = drawn;
    out.unlock();
  }

  function fill(out:BitmapData, a:Vec3, b:Vec3, c:Vec3, col:Int):Void
  {
    var minX = Std.int(Math.max(0, Math.floor(Math.min(a.x, Math.min(b.x, c.x)))));
    var maxX = Std.int(Math.min(width - 1, Math.ceil(Math.max(a.x, Math.max(b.x, c.x)))));
    var minY = Std.int(Math.max(0, Math.floor(Math.min(a.y, Math.min(b.y, c.y)))));
    var maxY = Std.int(Math.min(height - 1, Math.ceil(Math.max(a.y, Math.max(b.y, c.y)))));
    var area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
    if (area == 0) return;
    for (y in minY...maxY + 1)
      for (x in minX...maxX + 1)
      {
        var px = x + 0.5, py = y + 0.5;
        var w0 = ((b.x - px) * (c.y - py) - (b.y - py) * (c.x - px)) / area;
        var w1 = ((c.x - px) * (a.y - py) - (c.y - py) * (a.x - px)) / area;
        var w2 = 1 - w0 - w1;
        if (w0 < 0 || w1 < 0 || w2 < 0) continue;
        var z = w0 * a.z + w1 * b.z + w2 * c.z;
        var k = y * width + x;
        if (z >= depth[k]) continue;
        depth[k] = z;
        out.setPixel32(x, y, col);
      }
  }

  function line(out:BitmapData, a:Vec3, b:Vec3):Void
  {
    var n = Std.int(Math.max(Math.abs(b.x - a.x), Math.abs(b.y - a.y))) + 1;
    for (i in 0...n)
    {
      var t = i / n;
      var x = Std.int(a.x + (b.x - a.x) * t), y = Std.int(a.y + (b.y - a.y) * t);
      if (x >= 0 && y >= 0 && x < width && y < height) out.setPixel32(x, y, 0xFF1A1424);
    }
  }
}
