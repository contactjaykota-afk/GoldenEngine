package golden.three;

/**
 * Golden Engine — Wavefront OBJ model (the common text 3D format exported by Blender and most tools).
 *
 * Supported: vertices (v), faces (f) with any number of corners (fanned into triangles), negative
 * indices, v/vt/vn index forms (texture coordinates and normals are read but only positions are used),
 * per-face colours from `usemtl` names when a matching colour is given in `colors`. Not supported:
 * textures, curves, multiple objects as separate meshes (they are merged).
 */
typedef Vec3 =
{
  x:Float,
  y:Float,
  z:Float
}

class ObjModel
{
  public var vertices:Array<Vec3> = [];
  /** Triangles as vertex indices (3 per triangle). */
  public var triangles:Array<Int> = [];
  /** Material name per triangle ('' when none). */
  public var materials:Array<String> = [];
  public var warnings:Array<String> = [];

  public function new() {}

  /** Parse OBJ text. Throws a readable message when there is no geometry. */
  public static function parse(text:String):ObjModel
  {
    var m = new ObjModel();
    var mat = '';
    var lineNo = 0;
    for (raw in text.split('\n'))
    {
      lineNo++;
      var line = StringTools.trim(raw);
      if (line == '' || line.charAt(0) == '#') continue;
      var parts = ~/\s+/g.split(line);
      switch (parts[0])
      {
        case 'v':
          if (parts.length < 4)
          {
            m.warnings.push('line $lineNo: vertex needs x y z');
            continue;
          }
          m.vertices.push({x: Std.parseFloat(parts[1]), y: Std.parseFloat(parts[2]), z: Std.parseFloat(parts[3])});
        case 'f':
          var idx:Array<Int> = [];
          for (i in 1...parts.length)
          {
            var n = Std.parseInt(parts[i].split('/')[0]);
            if (n == null)
            {
              m.warnings.push('line $lineNo: bad face index "${parts[i]}"');
              continue;
            }
            // OBJ indices are 1-based; negative = relative to the end
            idx.push(n < 0 ? m.vertices.length + n : n - 1);
          }
          if (idx.length < 3)
          {
            m.warnings.push('line $lineNo: face with fewer than 3 corners');
            continue;
          }
          for (i in 1...idx.length - 1)
          {
            m.triangles.push(idx[0]);
            m.triangles.push(idx[i]);
            m.triangles.push(idx[i + 1]);
            m.materials.push(mat);
          }
        case 'usemtl':
          mat = parts.length > 1 ? parts[1] : '';
        default: // vt, vn, o, g, s, mtllib...: ignored
      }
    }
    for (t in m.triangles)
      if (t < 0 || t >= m.vertices.length) throw 'Face index out of range (${t + 1} of ${m.vertices.length} vertices).';
    if (m.triangles.length == 0) throw 'No faces in the model.';
    return m;
  }

  public function triangleCount():Int
    return Std.int(triangles.length / 3);

  /** Axis-aligned bounds. */
  public function bounds():{min:Vec3, max:Vec3}
  {
    var mn = {x: 1e30, y: 1e30, z: 1e30}, mx = {x: -1e30, y: -1e30, z: -1e30};
    for (v in vertices)
    {
      mn.x = Math.min(mn.x, v.x);
      mn.y = Math.min(mn.y, v.y);
      mn.z = Math.min(mn.z, v.z);
      mx.x = Math.max(mx.x, v.x);
      mx.y = Math.max(mx.y, v.y);
      mx.z = Math.max(mx.z, v.z);
    }
    return {min: mn, max: mx};
  }

  /** Move the centre to the origin and scale so the largest side is `size`. */
  public function normalize(size:Float = 2):Void
  {
    var b = bounds();
    var cx = (b.min.x + b.max.x) / 2, cy = (b.min.y + b.max.y) / 2, cz = (b.min.z + b.max.z) / 2;
    var side = Math.max(b.max.x - b.min.x, Math.max(b.max.y - b.min.y, b.max.z - b.min.z));
    var k = side > 0 ? size / side : 1;
    for (v in vertices)
    {
      v.x = (v.x - cx) * k;
      v.y = (v.y - cy) * k;
      v.z = (v.z - cz) * k;
    }
  }

  /** Face normal of triangle i (unit length). */
  public function normal(i:Int):Vec3
  {
    var a = vertices[triangles[i * 3]], b = vertices[triangles[i * 3 + 1]], c = vertices[triangles[i * 3 + 2]];
    var ux = b.x - a.x, uy = b.y - a.y, uz = b.z - a.z;
    var vx = c.x - a.x, vy = c.y - a.y, vz = c.z - a.z;
    var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
    var l = Math.sqrt(nx * nx + ny * ny + nz * nz);
    return l == 0 ? {x: 0, y: 0, z: 1} : {x: nx / l, y: ny / l, z: nz / l};
  }

  /** A cube (for tests and as a default model). */
  public static function cube():ObjModel
  {
    return parse('v -1 -1 -1\nv 1 -1 -1\nv 1 1 -1\nv -1 1 -1\nv -1 -1 1\nv 1 -1 1\nv 1 1 1\nv -1 1 1\n'
      + 'f 1 4 3 2\nf 5 6 7 8\nf 1 2 6 5\nf 2 3 7 6\nf 3 4 8 7\nf 4 1 5 8\n');
  }
}
