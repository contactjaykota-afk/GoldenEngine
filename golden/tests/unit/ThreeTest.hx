import golden.three.ObjModel;
import golden.three.Project3D;

class ThreeTest
{
  static var passed = 0;
  static var failed = 0;

  static function check(name:String, ok:Bool, ?detail:Dynamic)
  {
    if (ok) passed++; else failed++;
    Sys.println((ok ? 'PASS  ' : 'FAIL  ') + name + (ok || detail == null ? '' : ' — ' + Std.string(detail)));
  }

  static function near(a:Float, b:Float, e = 1e-6) return Math.abs(a - b) < e;

  static function main()
  {
    var c = ObjModel.cube();
    check('cube: 8 vertices, 12 triangles (quads fanned)', c.vertices.length == 8 && c.triangleCount() == 12, [c.vertices.length, c.triangleCount()]);
    var m = ObjModel.parse('# comment\nv 0 0 0\nv 4 0 0\nv 0 2 0\nvt 0 0\nvn 0 0 1\nusemtl red\nf 1/1/1 2/1/1 3/1/1\nf -3 -2 -1\n');
    check('v/vt/vn faces and negative indices', m.triangleCount() == 2 && m.triangles[3] == 0 && m.materials[0] == 'red', m.triangles);
    var b = m.bounds();
    check('bounds', b.max.x == 4 && b.max.y == 2 && b.min.x == 0);
    m.normalize(2);
    var b2 = m.bounds();
    check('normalize: centred, largest side = 2', near(b2.max.x - b2.min.x, 2) && near((b2.max.x + b2.min.x) / 2, 0) && near((b2.max.y + b2.min.y) / 2, 0));
    var n = ObjModel.parse('v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n').normal(0);
    check('face normal (+z for counter-clockwise)', near(n.z, 1) && near(n.x, 0));
    var threw = try { ObjModel.parse('v 0 0 0\n'); false; } catch (e:Dynamic) true;
    check('no faces -> readable error', threw);
    var threw2 = try { ObjModel.parse('v 0 0 0\nf 1 2 3\n'); false; } catch (e:Dynamic) true;
    check('out-of-range index -> error', threw2);
    var r = Project3D.rotate({x: 1, y: 0, z: 0}, 90, 0);
    check('yaw 90 turns +x into -z', near(r.x, 0) && near(r.z, -1), r);
    var p = Project3D.project({x: 0, y: 0, z: 0}, 5, 45, 200, 100);
    check('origin projects to the image centre', near(p.x, 100) && near(p.y, 50) && near(p.z, 5));
    var far = Project3D.project({x: 1, y: 0, z: 5}, 5, 45, 200, 100), close = Project3D.project({x: 1, y: 0, z: -2}, 5, 45, 200, 100);
    check('perspective: further points are nearer the centre', far.x - 100 < close.x - 100);
    var up = Project3D.project({x: 0, y: 1, z: 0}, 5, 45, 200, 100);
    check('+y is up on screen', up.y < 50);
    check('back faces: winding test', Project3D.facing({x: 0, y: 0, z: 0}, {x: 10, y: 0, z: 0}, {x: 0, y: -10, z: 0}) != Project3D.facing({x: 0, y: 0, z: 0}, {x: 0, y: -10, z: 0}, {x: 10, y: 0, z: 0}));
    Sys.println('\n$passed passed, $failed failed');
    if (failed > 0) Sys.exit(1);
  }
}
