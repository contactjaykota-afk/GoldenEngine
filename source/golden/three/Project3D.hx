package golden.three;

import golden.three.ObjModel.Vec3;

/** Golden Engine — 3D camera maths for the software renderer (rotation, perspective, back faces). */
class Project3D
{
  /** Rotate around Y (yaw) then X (pitch), degrees. */
  public static function rotate(v:Vec3, yawDeg:Float, pitchDeg:Float):Vec3
  {
    var y = yawDeg * Math.PI / 180, p = pitchDeg * Math.PI / 180;
    var cy = Math.cos(y), sy = Math.sin(y), cp = Math.cos(p), sp = Math.sin(p);
    var x1 = v.x * cy + v.z * sy;
    var z1 = -v.x * sy + v.z * cy;
    var y2 = v.y * cp - z1 * sp;
    var z2 = v.y * sp + z1 * cp;
    return {x: x1, y: y2, z: z2};
  }

  /**
   * Perspective projection to a w x h image (camera at distance `dist` looking at the origin, +y up on
   * screen). z of the result = depth (bigger = further away).
   */
  public static function project(v:Vec3, dist:Float, fovDeg:Float, w:Float, h:Float):Vec3
  {
    var z = v.z + dist;
    var f = (h / 2) / Math.tan(fovDeg * Math.PI / 360);
    var s = z <= 0.001 ? f / 0.001 : f / z;
    return {x: w / 2 + v.x * s, y: h / 2 - v.y * s, z: z};
  }

  /** Screen-space winding: true when the triangle faces the camera (counter-clockwise on screen). */
  public static function facing(a:Vec3, b:Vec3, c:Vec3):Bool
    return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) < 0;
}
