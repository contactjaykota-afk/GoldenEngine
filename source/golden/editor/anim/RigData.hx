package golden.editor.anim;

import haxe.DynamicAccess;

using StringTools;
using Lambda;

/**
 * Golden Engine Animation Studio — the project model (engine-independent; unit tested).
 *
 * A character is a set of PARTS (one transparent image each, plus optional VARIANT images such as an
 * open mouth or closed eyes). Each part has a pivot (in image pixels) and an optional parent part;
 * a part's transform (x, y, rotation, scale) is relative to its parent's pivot, so rotating an arm also
 * moves its hand. Character space: (0, 0) is between the feet, y grows downwards.
 *
 *  - `rest`   the setup pose (alignment of the imported parts)
 *  - POSES    named full-body transform sets (Idle, Left, Down, ...), editable, shown as thumbnails
 *  - ANIMS    per-part keyframe tracks on a frame timeline (linear interpolation; variant/visibility
 *             switch at the key). An animation exports to one FNF character animation.
 */
typedef PartT =
{
  x:Float,
  y:Float,
  r:Float,
  sx:Float,
  sy:Float,
  a:Float,
  v:Int,
  c:Int,
  /** Shear (skew) applied after scaling: x += k * y. Animate matrices can have it; 0 for most parts. */
  ?k:Float
}

typedef RigPart =
{
  id:String,
  name:String,
  image:String,
  variants:Array<String>,
  pivotX:Float,
  pivotY:Float,
  parent:Null<String>,
  role:String,
  /** Symbol instance: name of the symbol this part belongs to, and its part id inside the symbol. */
  ?sym:String,
  ?symPart:String,
  /** Instance number (parts of one placed instance share it). */
  ?symInst:Int
}

/** One part inside a symbol (local id, parent inside the symbol, setup transform relative to its parent). */
typedef RigSymbolPart =
{
  id:String,
  name:String,
  image:String,
  variants:Array<String>,
  pivotX:Float,
  pivotY:Float,
  parent:Null<String>,
  role:String,
  t:PartT
}

/**
 * A reusable group of parts (like an Animate graphic symbol): made from a part and its children, placed
 * any number of times. Instances are real parts (animatable like any other); "apply to all instances"
 * pushes an edited instance's images, pivots and inner layout to the symbol and to every other instance.
 */
typedef RigSymbol =
{
  name:String,
  parts:Array<RigSymbolPart>
}

typedef RigPose =
{
  name:String,
  folder:String,
  t:DynamicAccess<PartT>
}

typedef RigKey =
{
  f:Int,
  t:PartT,
  /** Tween to the next key: linear (default), quadIn/Out/InOut, cubeIn/Out/InOut, sineIn/Out/InOut,
      backOut, elasticOut, bounceOut, or "hold" (no tween: frame-by-frame step). */
  ?e:String
}

typedef RigAnim =
{
  name:String,
  folder:String,
  fnfName:String,
  fps:Int,
  length:Int,
  loop:Bool,
  tracks:DynamicAccess<Array<RigKey>>
}

typedef RigProject =
{
  version:Int,
  id:String,
  name:String,
  parts:Array<RigPart>,
  rest:DynamicAccess<PartT>,
  poses:Array<RigPose>,
  anims:Array<RigAnim>,
  flipX:Bool,
  scale:Float,
  healthColor:String,
  ?symbols:Array<RigSymbol>
}

/** 2D affine matrix [a c tx; b d ty]. */
class Affine
{
  public var a:Float = 1;
  public var b:Float = 0;
  public var c:Float = 0;
  public var d:Float = 1;
  public var tx:Float = 0;
  public var ty:Float = 0;

  public function new(a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0)
  {
    this.a = a;
    this.b = b;
    this.c = c;
    this.d = d;
    this.tx = tx;
    this.ty = ty;
  }

  /** this * m (apply m first, then this). */
  public function mul(m:Affine):Affine
    return new Affine(a * m.a + c * m.b, b * m.a + d * m.b, a * m.c + c * m.d, b * m.c + d * m.d, a * m.tx + c * m.ty + tx, b * m.tx + d * m.ty + ty);

  public function invert():Affine
  {
    var det = a * d - b * c;
    if (Math.abs(det) < 1e-12) return new Affine();
    var ia = d / det, ib = -b / det, ic = -c / det, id = a / det;
    return new Affine(ia, ib, ic, id, -(ia * tx + ic * ty), -(ib * tx + id * ty));
  }

  public function apply(x:Float, y:Float):{x:Float, y:Float}
    return {x: a * x + c * y + tx, y: b * x + d * y + ty};

  /** Translate * Rotate(deg) * Scale. */
  public static function trs(x:Float, y:Float, rDeg:Float, sx:Float, sy:Float, k:Float = 0):Affine
  {
    // translate * rotate * shear(k) * scale
    var r = rDeg * Math.PI / 180;
    var cs = Math.cos(r), sn = Math.sin(r);
    var c = k * sy;
    return new Affine(cs * sx, sn * sx, cs * c - sn * sy, sn * c + cs * sy, x, y);
  }

  /** Split into translate * rotate * shear * scale (the inverse of `trs`). */
  public function decompose():{x:Float, y:Float, r:Float, sx:Float, sy:Float, k:Float}
  {
    var sx = Math.sqrt(a * a + b * b);
    if (sx == 0) return {x: tx, y: ty, r: 0, sx: 0, sy: 1, k: 0};
    var r = Math.atan2(b, a) * 180 / Math.PI;
    var m = (a * c + b * d) / sx;
    var sy = (a * d - b * c) / sx;
    var k = sy == 0 ? 0 : m / sy;
    return {x: tx, y: ty, r: r, sx: sx, sy: sy, k: k};
  }

  /** Rotation of the x axis in degrees. */
  public function rotation():Float
    return Math.atan2(b, a) * 180 / Math.PI;
}

class RigData
{
  public static inline var VERSION:Int = 1;

  public static function t(x:Float = 0, y:Float = 0, r:Float = 0, sx:Float = 1, sy:Float = 1, a:Float = 1, v:Int = 0, c:Int = 0xFFFFFF):PartT
    return {x: x, y: y, r: r, sx: sx, sy: sy, a: a, v: v, c: c};

  public static function copyT(s:PartT):PartT
  {
    var o:PartT = {x: s.x, y: s.y, r: s.r, sx: s.sx, sy: s.sy, a: s.a, v: s.v, c: s.c};
    if (s.k != null && s.k != 0) o.k = s.k;
    return o;
  }

  public static function emptyProject(id:String, name:String):RigProject
    return {version: VERSION, id: id, name: name, parts: [], rest: new DynamicAccess(), poses: [], anims: [], flipX: false, scale: 1, healthColor: '#FFC83D'};

  public static function part(p:RigProject, id:String):Null<RigPart>
  {
    for (x in p.parts)
      if (x.id == id) return x;
    return null;
  }

  public static function uniqueId(p:RigProject, base:String):String
  {
    var b = ~/[^a-z0-9_]+/g.replace(base.toLowerCase(), '_');
    if (b == '') b = 'part';
    var id = b, n = 2;
    while (part(p, id) != null)
      id = b + '_' + n++;
    return id;
  }

  /** Guess a part's role from its name (used by auto-rig and the pose generator). */
  public static function guessRole(name:String):String
  {
    var n = name.toLowerCase();
    var side = (n.indexOf('left') >= 0 || ~/(^|[^a-z])l([^a-z]|$)/.match(n)) ? 'L' : ((n.indexOf('right') >= 0 || ~/(^|[^a-z])r([^a-z]|$)/.match(n)) ? 'R' : '');
    if (n.indexOf('mouth') >= 0 || n.indexOf('lip') >= 0) return 'mouth';
    if (n.indexOf('eye') >= 0 || n.indexOf('brow') >= 0) return 'eyes';
    if (n.indexOf('face') >= 0) return 'face';
    if (n.indexOf('hair') >= 0 || n.indexOf('hat') >= 0 || n.indexOf('cap') >= 0) return 'hair';
    if (n.indexOf('head') >= 0) return 'head';
    if (n.indexOf('hand') >= 0 || n.indexOf('fist') >= 0 || n.indexOf('mic') >= 0) return 'hand' + side;
    if (n.indexOf('arm') >= 0) return 'arm' + side;
    if (n.indexOf('shoe') >= 0 || n.indexOf('foot') >= 0 || n.indexOf('feet') >= 0 || n.indexOf('boot') >= 0) return 'shoe' + side;
    if (n.indexOf('leg') >= 0 || n.indexOf('pant') >= 0) return 'leg' + side;
    if (n.indexOf('body') >= 0 || n.indexOf('torso') >= 0 || n.indexOf('chest') >= 0 || n.indexOf('shirt') >= 0) return 'body';
    return 'other';
  }

  // ---- transforms ----------------------------------------------------------------------------------

  /** Parts in an order where parents come before children (draw order is `parts` order). */
  static function parentFirst(p:RigProject):Array<RigPart>
  {
    var out:Array<RigPart> = [];
    var seen:Map<String, Bool> = [];
    function visit(x:RigPart, depth:Int)
    {
      if (seen.exists(x.id) || depth > 64) return;
      if (x.parent != null)
      {
        var pp = part(p, x.parent);
        if (pp != null) visit(pp, depth + 1);
      }
      seen.set(x.id, true);
      out.push(x);
    }
    for (x in p.parts)
      visit(x, 0);
    return out;
  }

  /** World matrix of each part's pivot space (image drawn with world * translate(-pivot)). */
  public static function world(p:RigProject, tm:DynamicAccess<PartT>):Map<String, Affine>
  {
    var out:Map<String, Affine> = [];
    for (x in parentFirst(p))
    {
      var tt = tm.get(x.id) ?? p.rest.get(x.id) ?? t();
      var local = Affine.trs(tt.x, tt.y, tt.r, tt.sx, tt.sy, tt.k ?? 0.0);
      var par = x.parent != null ? out.get(x.parent) : null;
      out.set(x.id, par != null ? par.mul(local) : local);
    }
    return out;
  }

  /** Matrix that maps image pixels of a part to character space. */
  public static function imageMatrix(x:RigPart, w:Affine):Affine
    return w.mul(new Affine(1, 0, 0, 1, -x.pivotX, -x.pivotY));

  /** Effective alpha/colour (multiplied down the hierarchy). */
  public static function effectiveAlpha(p:RigProject, tm:DynamicAccess<PartT>, id:String):Float
  {
    var a = 1.0, cur = part(p, id), guard = 0;
    while (cur != null && guard++ < 64)
    {
      var tt = tm.get(cur.id) ?? p.rest.get(cur.id);
      if (tt != null) a *= tt.a;
      cur = cur.parent != null ? part(p, cur.parent) : null;
    }
    return a;
  }

  /**
   * Re-parent a part without moving it on screen: its local transform is recomputed from the
   * world transform in every pose, key and the rest pose.
   */
  public static function setParent(p:RigProject, id:String, parent:Null<String>):Void
  {
    var x = part(p, id);
    if (x == null || parent == id) return;
    // refuse cycles
    var cur = parent != null ? part(p, parent) : null;
    var guard = 0;
    while (cur != null && guard++ < 64)
    {
      if (cur.id == id) return;
      cur = cur.parent != null ? part(p, cur.parent) : null;
    }
    function convert(tm:DynamicAccess<PartT>)
    {
      var full = fill(p, tm);
      var before = world(p, full);
      var old = x.parent;
      x.parent = parent;
      var pw = parent != null ? world(p, full).get(parent) : null;
      x.parent = old;
      var w = before.get(id);
      var local = pw != null ? pw.invert().mul(w) : w;
      var tt = full.get(id);
      var dc = local.decompose();
      if (tm.exists(id))
      {
        var nt:PartT = {x: dc.x, y: dc.y, r: dc.r, sx: dc.sx, sy: dc.sy, a: tt.a, v: tt.v, c: tt.c};
        if (Math.abs(dc.k) > 1e-9) nt.k = dc.k;
        tm.set(id, nt);
      }
    }
    convert(p.rest);
    for (pose in p.poses)
      convert(pose.t);
    // Animations: the part's local transform must change wherever it OR any of its old/new parents has a
    // key, so convert it at the union of those frames (values sampled before the change).
    function chain(start:Null<String>):Array<String>
    {
      var out:Array<String> = [];
      var cur = start != null ? part(p, start) : null;
      var g = 0;
      while (cur != null && g++ < 64)
      {
        out.push(cur.id);
        cur = cur.parent != null ? part(p, cur.parent) : null;
      }
      return out;
    }
    var related = chain(parent).concat(chain(x.parent));
    for (an in p.anims)
    {
      var keys = an.tracks.get(id);
      if (keys == null) continue;
      var frames:Array<Int> = [for (k in keys) k.f];
      for (r in related)
        for (k in (an.tracks.get(r) ?? []))
          if (!frames.contains(k.f)) frames.push(k.f);
      frames.sort((a, b) -> a - b);
      var newKeys:Array<RigKey> = [];
      for (f in frames)
      {
        var tm = sample(p, an, f);
        var existing = keyAt(an, id, f);
        if (existing != null) tm.set(id, existing.t);
        convert(tm);
        var nk:RigKey = {f: f, t: tm.get(id)};
        if (existing != null && existing.e != null) nk.e = existing.e;
        else
        {
          // a new key inherits the easing of the key it falls after
          var before:Null<RigKey> = null;
          for (k in keys)
            if (k.f < f && (before == null || k.f > before.f)) before = k;
          if (before != null && before.e != null) nk.e = before.e;
        }
        newKeys.push(nk);
      }
      an.tracks.set(id, newKeys);
    }
    x.parent = parent;
  }

  /** A transform map with every part present (rest values for missing ones). */
  public static function fill(p:RigProject, tm:DynamicAccess<PartT>):DynamicAccess<PartT>
  {
    var out = new DynamicAccess<PartT>();
    for (x in p.parts)
      out.set(x.id, copyT(tm.get(x.id) ?? p.rest.get(x.id) ?? t()));
    return out;
  }

  // ---- animation -----------------------------------------------------------------------------------

  static function lerp(a:Float, b:Float, k:Float):Float
    return a + (b - a) * k;

  static function lerpColor(a:Int, b:Int, k:Float):Int
  {
    var r = Std.int(lerp((a >> 16) & 255, (b >> 16) & 255, k));
    var g = Std.int(lerp((a >> 8) & 255, (b >> 8) & 255, k));
    var bl = Std.int(lerp(a & 255, b & 255, k));
    return (r << 16) | (g << 8) | bl;
  }

  public static function lerpT(a:PartT, b:PartT, k:Float):PartT
    return {
      x: lerp(a.x, b.x, k),
      y: lerp(a.y, b.y, k),
      r: lerp(a.r, b.r, k),
      sx: lerp(a.sx, b.sx, k),
      sy: lerp(a.sy, b.sy, k),
      a: lerp(a.a, b.a, k),
      v: k < 1 ? a.v : b.v,
      c: lerpColor(a.c, b.c, k),
      k: lerp(a.k ?? 0.0, b.k ?? 0.0, k)
    };

  public static final EASES:Array<String> = [
    'linear', 'hold', 'quadIn', 'quadOut', 'quadInOut', 'cubeIn', 'cubeOut', 'cubeInOut', 'sineIn', 'sineOut', 'sineInOut', 'backOut', 'elasticOut', 'bounceOut'
  ];

  /** Easing curve (0..1 -> 0..1). */
  public static function ease(name:Null<String>, t:Float):Float
  {
    return switch (name)
    {
      case 'hold': 0;
      case 'quadIn': t * t;
      case 'quadOut': 1 - (1 - t) * (1 - t);
      case 'quadInOut': t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
      case 'cubeIn': t * t * t;
      case 'cubeOut': 1 - Math.pow(1 - t, 3);
      case 'cubeInOut': t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;
      case 'sineIn': 1 - Math.cos(t * Math.PI / 2);
      case 'sineOut': Math.sin(t * Math.PI / 2);
      case 'sineInOut': -(Math.cos(Math.PI * t) - 1) / 2;
      case 'backOut':
        var c1 = 1.70158, c3 = c1 + 1;
        1 + c3 * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2);
      case 'elasticOut':
        t == 0 ? 0 : (t == 1 ? 1 : Math.pow(2, -10 * t) * Math.sin((t * 10 - 0.75) * (2 * Math.PI / 3)) + 1);
      case 'bounceOut':
        var n1 = 7.5625, d1 = 2.75;
        if (t < 1 / d1) n1 * t * t;
        else if (t < 2 / d1) n1 * (t - 1.5 / d1) * (t - 1.5 / d1) + 0.75;
        else if (t < 2.5 / d1) n1 * (t - 2.25 / d1) * (t - 2.25 / d1) + 0.9375;
        else n1 * (t - 2.625 / d1) * (t - 2.625 / d1) + 0.984375;
      default: t;
    };
  }

  /** Set the tween easing of the key a part has at a frame. */
  public static function setKeyEase(an:RigAnim, id:String, f:Int, e:String):Bool
  {
    var k = keyAt(an, id, f);
    if (k == null) return false;
    k.e = e == 'linear' ? null : e;
    return true;
  }

  public static function sortedKeys(an:RigAnim, id:String):Array<RigKey>
  {
    var k = an.tracks.get(id);
    if (k == null) return [];
    k.sort((x, y) -> x.f - y.f);
    return k;
  }

  /** Transform of every part at a frame. */
  public static function sample(p:RigProject, an:RigAnim, frame:Float):DynamicAccess<PartT>
  {
    var out = new DynamicAccess<PartT>();
    for (x in p.parts)
    {
      var keys = sortedKeys(an, x.id);
      var rest = p.rest.get(x.id) ?? t();
      if (keys.length == 0) out.set(x.id, copyT(rest));
      else if (frame <= keys[0].f) out.set(x.id, copyT(keys[0].t));
      else if (frame >= keys[keys.length - 1].f) out.set(x.id, copyT(keys[keys.length - 1].t));
      else
      {
        var i = 0;
        while (i < keys.length - 1 && keys[i + 1].f <= frame)
          i++;
        var k0 = keys[i], k1 = keys[i + 1];
        out.set(x.id, lerpT(k0.t, k1.t, ease(k0.e, (frame - k0.f) / (k1.f - k0.f))));
      }
    }
    return out;
  }

  public static function keyAt(an:RigAnim, id:String, f:Int):Null<RigKey>
  {
    var keys = an.tracks.get(id);
    if (keys == null) return null;
    for (k in keys)
      if (k.f == f) return k;
    return null;
  }

  public static function setKey(an:RigAnim, id:String, f:Int, tt:PartT):Void
  {
    var keys = an.tracks.get(id);
    if (keys == null)
    {
      keys = [];
      an.tracks.set(id, keys);
    }
    var k = keyAt(an, id, f);
    if (k != null) k.t = copyT(tt);
    else keys.push({f: f, t: copyT(tt)});
    keys.sort((x, y) -> x.f - y.f);
    if (f >= an.length) an.length = f + 1;
  }

  public static function removeKey(an:RigAnim, id:String, f:Int):Bool
  {
    var keys = an.tracks.get(id);
    var k = keyAt(an, id, f);
    if (keys == null || k == null) return false;
    keys.remove(k);
    if (keys.length == 0) an.tracks.remove(id);
    return true;
  }

  /** Move a part's key; refuses to land on an existing key. */
  public static function moveKey(an:RigAnim, id:String, from:Int, to:Int):Bool
  {
    if (to < 0 || from == to) return false;
    var k = keyAt(an, id, from);
    if (k == null || keyAt(an, id, to) != null) return false;
    k.f = to;
    if (to >= an.length) an.length = to + 1;
    sortedKeys(an, id);
    return true;
  }

  /** Put a whole pose (all parts) as keys at a frame. */
  public static function poseToKeys(p:RigProject, an:RigAnim, pose:RigPose, f:Int):Void
  {
    var full = fill(p, pose.t);
    for (x in p.parts)
      setKey(an, x.id, f, full.get(x.id));
  }

  public static function framesWithKeys(an:RigAnim):Array<Int>
  {
    var s:Map<Int, Bool> = [];
    for (id in an.tracks.keys())
      for (k in an.tracks.get(id))
        s.set(k.f, true);
    var out = [for (f in s.keys()) f];
    out.sort((a, b) -> a - b);
    return out;
  }

  public static function newAnim(name:String, folder:String, fnfName:String, length:Int = 8, fps:Int = 24, loop:Bool = false):RigAnim
    return {name: name, folder: folder, fnfName: fnfName, fps: fps, length: length, loop: loop, tracks: new DynamicAccess()};

  public static function cloneProject(p:RigProject):RigProject
    return fromJson(toJson(p));

  public static function toJson(p:RigProject):String
    return haxe.Json.stringify(p, null, ' ');

  /** Parse and validate a project; throws a readable message on bad data. */
  public static function fromJson(s:String):RigProject
  {
    var d:Dynamic = haxe.Json.parse(s);
    if (d == null || d.parts == null || !Std.isOfType(d.parts, Array)) throw 'Not an Animation Studio project (no "parts" list).';
    if (d.version != null && d.version > VERSION) throw 'Project version ${d.version} is newer than this Golden Engine (supports $VERSION).';
    var p:RigProject = d;
    if (p.rest == null) p.rest = new DynamicAccess();
    if (p.poses == null) p.poses = [];
    if (p.anims == null) p.anims = [];
    if (!(Reflect.field(d, 'scale') is Float) || Reflect.field(d, 'scale') <= 0) p.scale = 1;
    if (p.healthColor == null) p.healthColor = '#FFC83D';
    if (p.symbols == null) p.symbols = [];
    for (x in p.parts)
    {
      if (x.variants == null) x.variants = [];
      if (x.role == null) x.role = guessRole(x.name);
      if (p.rest.get(x.id) == null) p.rest.set(x.id, t());
    }
    for (pose in p.poses)
      if (pose.t == null) pose.t = new DynamicAccess();
    for (an in p.anims)
    {
      if (an.tracks == null) an.tracks = new DynamicAccess();
      var ad:Dynamic = an;
      if (!(ad.fps is Int) || ad.fps <= 0) an.fps = 24;
      if (!(ad.length is Int) || ad.length <= 0) an.length = 1;
      if (an.fnfName == null) an.fnfName = an.name;
    }
    return p;
  }

  // ---- symbols ------------------------------------------------------------------------------------

  public static function symbol(p:RigProject, name:String):Null<RigSymbol>
  {
    for (s in p.symbols ?? [])
      if (s.name == name) return s;
    return null;
  }

  /** A part and all its descendants, parents first (in layer order). */
  public static function subtree(p:RigProject, rootId:String):Array<RigPart>
  {
    var ids:Map<String, Bool> = [rootId => true];
    var changedAny = true;
    while (changedAny)
    {
      changedAny = false;
      for (x in p.parts)
        if (!ids.exists(x.id) && x.parent != null && ids.exists(x.parent))
        {
          ids.set(x.id, true);
          changedAny = true;
        }
    }
    return [for (x in p.parts) if (ids.exists(x.id)) x];
  }

  static function nextInst(p:RigProject):Int
  {
    var n = 0;
    for (x in p.parts)
      if (x.symInst != null && x.symInst > n) n = x.symInst;
    return n + 1;
  }

  static function symbolPartsFrom(p:RigProject, rootId:String):Array<RigSymbolPart>
  {
    var out:Array<RigSymbolPart> = [];
    var tree = subtree(p, rootId);
    for (x in tree)
    {
      var tt = copyT(p.rest.get(x.id) ?? t());
      if (x.id == rootId)
      {
        // the instance's own placement is not part of the symbol
        tt.x = 0;
        tt.y = 0;
        tt.r = 0;
        tt.sx = 1;
        tt.sy = 1;
      }
      out.push({
        id: x.symPart ?? x.id,
        name: x.name,
        image: x.image,
        variants: x.variants.copy(),
        pivotX: x.pivotX,
        pivotY: x.pivotY,
        parent: x.id == rootId ? null : (part(p, x.parent)?.symPart ?? x.parent),
        role: x.role,
        t: tt
      });
    }
    return out;
  }

  /**
   * Make a symbol from a part and its children. The source parts become the symbol's first instance.
   * Returns null on success or a readable error.
   */
  public static function makeSymbol(p:RigProject, rootId:String, name:String):Null<String>
  {
    name = StringTools.trim(name);
    if (name == '') return 'Give the symbol a name.';
    if (symbol(p, name) != null) return 'A symbol named "$name" already exists.';
    var root = part(p, rootId);
    if (root == null) return 'Select a part first.';
    if (p.symbols == null) p.symbols = [];
    var tree = subtree(p, rootId);
    for (x in tree)
      if (x.sym != null && x.id != rootId) return 'Part "${x.name}" already belongs to symbol "${x.sym}".';
    var inst = nextInst(p);
    for (x in tree)
    {
      x.symPart = x.id;
      x.sym = name;
      x.symInst = inst;
    }
    p.symbols.push({name: name, parts: symbolPartsFrom(p, rootId)});
    return null;
  }

  /** Place a new instance of a symbol (under `parent`, at x/y in the parent's space). Returns the new root part id. */
  public static function insertSymbol(p:RigProject, name:String, parent:Null<String>, x:Float, y:Float):Null<String>
  {
    var sym = symbol(p, name);
    if (sym == null || sym.parts.length == 0) return null;
    var inst = nextInst(p);
    var ids:Map<String, String> = [];
    for (sp in sym.parts)
      ids.set(sp.id, uniqueId(p, sp.id + '_' + inst));
    var rootId:Null<String> = null;
    for (sp in sym.parts)
    {
      var nid = ids.get(sp.id);
      var isRoot = sp.parent == null;
      if (isRoot && rootId == null) rootId = nid;
      p.parts.push({
        id: nid,
        name: '${sp.name} ($name ${inst})',
        image: sp.image,
        variants: sp.variants.copy(),
        pivotX: sp.pivotX,
        pivotY: sp.pivotY,
        parent: isRoot ? parent : ids.get(sp.parent),
        role: sp.role,
        sym: name,
        symPart: sp.id,
        symInst: inst
      });
      var tt = copyT(sp.t);
      if (isRoot)
      {
        tt.x = x;
        tt.y = y;
      }
      p.rest.set(nid, tt);
    }
    return rootId;
  }

  /** Root part of the instance a part belongs to. */
  public static function instanceRoot(p:RigProject, id:String):Null<RigPart>
  {
    var x = part(p, id);
    if (x == null || x.sym == null) return null;
    var guard = 0;
    while (x.parent != null && guard++ < 64)
    {
      var par = part(p, x.parent);
      if (par == null || par.sym != x.sym || par.symInst != x.symInst) break;
      x = par;
    }
    return x;
  }

  /**
   * Update a symbol from one of its instances (images, variants, pivots, names and the setup layout of its
   * inner parts), then apply it to every other instance. Instance placement and animation keys are kept.
   * Returns how many other instances were updated.
   */
  public static function applySymbol(p:RigProject, fromId:String):Int
  {
    var root = instanceRoot(p, fromId);
    if (root == null) return 0;
    var sym = symbol(p, root.sym);
    if (sym == null) return 0;
    sym.parts = symbolPartsFrom(p, root.id);
    var n = 0;
    var seen:Map<Int, Bool> = [root.symInst => true];
    for (x in p.parts.copy())
    {
      if (x.sym != sym.name || seen.exists(x.symInst)) continue;
      seen.set(x.symInst, true);
      n++;
      var inst = x.symInst;
      for (sp in sym.parts)
      {
        var target = p.parts.find(q -> q.sym == sym.name && q.symInst == inst && q.symPart == sp.id);
        if (target == null) continue; // part deleted from this instance: leave it out
        target.image = sp.image;
        target.variants = sp.variants.copy();
        target.pivotX = sp.pivotX;
        target.pivotY = sp.pivotY;
        target.role = sp.role;
        if (sp.parent != null) p.rest.set(target.id, copyT(sp.t));
      }
    }
    return n;
  }

  /** Delete a symbol from the library (placed instances stay as normal parts). */
  public static function deleteSymbol(p:RigProject, name:String):Bool
  {
    var sym = symbol(p, name);
    if (sym == null) return false;
    p.symbols.remove(sym);
    for (x in p.parts)
      if (x.sym == name)
      {
        x.sym = null;
        x.symPart = null;
        x.symInst = null;
      }
    return true;
  }

  // ---- generated motions --------------------------------------------------------------------------

  public static final MOTIONS:Array<String> = ['bounce', 'nod', 'wave', 'jump', 'shake', 'breathe'];

  static function roots(p:RigProject):Array<RigPart>
    return [for (x in p.parts) if (x.parent == null) x];

  /**
   * A ready-made animation built from the parts' roles (editable afterwards): bounce, nod (head), wave
   * (an arm), jump, shake, breathe (body). Returns null when the needed part is missing.
   */
  public static function genMotion(p:RigProject, kind:String):Null<RigAnim>
  {
    var rest = fill(p, p.rest);
    var len = switch (kind)
    {
      case 'jump': 16;
      case 'breathe': 24;
      default: 12;
    };
    var an = newAnim(kind, 'Animations/Generated', kind, len, 24, kind != 'jump');
    for (x in p.parts)
      setKey(an, x.id, 0, copyT(rest.get(x.id)));
    function keyRoots(f:Int, fn:PartT->Void)
      for (x in roots(p))
      {
        var t = copyT(rest.get(x.id));
        fn(t);
        setKey(an, x.id, f, t);
      }
    function keyRole(roleNames:Array<String>, f:Int, fn:PartT->Void):Bool
    {
      var x = p.parts.find(q -> roleNames.contains(q.role));
      if (x == null) return false;
      var t = copyT(rest.get(x.id));
      fn(t);
      setKey(an, x.id, f, t);
      return true;
    }
    switch (kind)
    {
      case 'bounce':
        keyRoots(3, t -> t.y += 14);
        keyRoots(6, t -> {});
        keyRoots(9, t -> t.y -= 6);
        keyRoots(11, t -> {});
      case 'jump':
        keyRoots(3, t ->
        {
          t.y += 12;
          t.sy *= 0.93;
        });
        keyRoots(8, t -> t.y -= 90);
        keyRoots(13, t ->
        {
          t.y += 8;
          t.sy *= 0.95;
        });
        keyRoots(15, t -> {});
      case 'shake':
        for (f in 1...len)
          keyRoots(f, t -> t.x += (f % 2 == 0 ? 6 : -6));
        keyRoots(len - 1, t -> {});
      case 'nod':
        if (!keyRole(['head'], 3, t -> t.r += 9)) return null;
        keyRole(['head'], 6, t -> t.r -= 3);
        keyRole(['head'], 9, t -> t.r += 6);
        keyRole(['head'], 11, t -> {});
      case 'wave':
        var arm = ['armR', 'arm', 'armL'];
        if (!keyRole(arm, 2, t -> t.r -= 150)) return null;
        keyRole(arm, 5, t -> t.r -= 120);
        keyRole(arm, 8, t -> t.r -= 160);
        keyRole(arm, 11, t -> t.r -= 120);
      case 'breathe':
        if (!keyRole(['body'], 12, t -> t.sy *= 1.03)) return null;
        keyRole(['body'], 23, t -> {});
      default:
        return null;
    }
    for (x in p.parts)
      for (k in (an.tracks.get(x.id) ?? []))
        if (k.e == null) k.e = 'sineInOut';
    return an;
  }

  /** Talking: the part swaps between its normal drawing and variant `openV` (mouth open / closed). */
  public static function talkAnim(p:RigProject, partId:String, openV:Int):RigAnim
  {
    var rest = fill(p, p.rest);
    var an = newAnim('talk', 'Animations/Face', 'talk', 12, 24, true);
    for (x in p.parts)
      setKey(an, x.id, 0, copyT(rest.get(x.id)));
    var closed = copyT(rest.get(partId));
    closed.v = 0;
    var open = copyT(closed);
    open.v = openV;
    for (f in [0, 6])
      setKey(an, partId, f, copyT(closed));
    for (f in [3, 9])
      setKey(an, partId, f, copyT(open));
    for (k in an.tracks.get(partId))
      k.e = 'hold';
    return an;
  }

  // ---- auto-rig and pose generation ----------------------------------------------------------------

  /** Parent rules: role -> list of candidate parent roles. */
  static final PARENTS:Map<String, Array<String>> = [
    'head' => ['body'], 'hair' => ['head'], 'face' => ['head'], 'eyes' => ['face', 'head'], 'mouth' => ['face', 'head'],
    'armL' => ['body'], 'armR' => ['body'], 'arm' => ['body'],
    'handL' => ['armL', 'arm'], 'handR' => ['armR', 'arm'], 'hand' => ['arm', 'armL', 'armR'],
    'shoeL' => ['legL', 'leg'], 'shoeR' => ['legR', 'leg'], 'shoe' => ['leg', 'legL', 'legR']
  ];

  static function byRole(p:RigProject, role:String):Null<RigPart>
  {
    for (x in p.parts)
      if (x.role == role) return x;
    return null;
  }

  /** Parent parts by role (body -> head/arms, arm -> hand, head -> face/eyes/mouth/hair, leg -> shoe). Returns how many were linked. */
  public static function autoRig(p:RigProject):Int
  {
    var n = 0;
    for (x in p.parts)
    {
      if (x.parent != null) continue;
      var cands = PARENTS.get(x.role);
      if (cands == null) continue;
      for (r in cands)
      {
        var par = byRole(p, r);
        // For sided parts without a matching sided parent, pick the nearest candidate.
        if (par != null && par.id != x.id)
        {
          setParent(p, x.id, par.id);
          n++;
          break;
        }
      }
    }
    return n;
  }

  /** World x of a part's pivot in the rest pose. */
  static function restX(p:RigProject, id:String):Float
  {
    var w = world(p, p.rest).get(id);
    return w == null ? 0 : w.tx;
  }

  /** The arm drawn on the screen-left / screen-right side (by position, not by name). */
  static function arms(p:RigProject):{left:Null<RigPart>, right:Null<RigPart>}
  {
    var list = p.parts.filter(x -> x.role.startsWith('arm'));
    if (list.length == 0) return {left: null, right: null};
    list.sort((a, b) -> restX(p, a.id) < restX(p, b.id) ? -1 : 1);
    return {left: list[0], right: list.length > 1 ? list[list.length - 1] : null};
  }

  static function mod(p:RigProject, tm:DynamicAccess<PartT>, part:Null<RigPart>, f:PartT->Void):Void
  {
    if (part == null) return;
    var tt = tm.get(part.id);
    if (tt == null) return;
    f(tt);
  }

  static function openMouth(p:RigProject, tm:DynamicAccess<PartT>):Void
  {
    var m = byRole(p, 'mouth');
    mod(p, tm, m, tt -> if (m.variants.length > 0) tt.v = 1 else tt.sy *= 1.5);
  }

  static function closeEyes(p:RigProject, tm:DynamicAccess<PartT>):Void
  {
    var e = byRole(p, 'eyes');
    mod(p, tm, e, tt -> if (e.variants.length > 0) tt.v = Std.int(Math.min(e.variants.length, 1)) else tt.sy *= 0.25);
  }

  /** Build one named generated pose from the rest pose. */
  public static function generatedPose(p:RigProject, kind:String):DynamicAccess<PartT>
  {
    var tm = fill(p, p.rest);
    var body = byRole(p, 'body');
    var head = byRole(p, 'head');
    var a = arms(p);
    var legs = p.parts.filter(x -> x.role.startsWith('leg'));
    switch (kind)
    {
      case 'idle':
      case 'dance':
        mod(p, tm, body, tt -> { tt.y += 6; tt.sy *= 0.98; });
        mod(p, tm, head, tt -> tt.r += 2);
      case 'left':
        mod(p, tm, body, tt -> { tt.x -= 10; tt.r -= 3; });
        mod(p, tm, head, tt -> { tt.r -= 9; tt.x -= 4; });
        mod(p, tm, a.left, tt -> tt.r += 75);
        mod(p, tm, a.right, tt -> tt.r += 12);
        openMouth(p, tm);
      case 'right':
        mod(p, tm, body, tt -> { tt.x += 10; tt.r += 3; });
        mod(p, tm, head, tt -> { tt.r += 9; tt.x += 4; });
        mod(p, tm, a.right, tt -> tt.r -= 75);
        mod(p, tm, a.left, tt -> tt.r -= 12);
        openMouth(p, tm);
      case 'up':
        mod(p, tm, body, tt -> { tt.y -= 8; tt.sy *= 1.04; });
        mod(p, tm, head, tt -> { tt.y -= 6; tt.r -= 4; });
        mod(p, tm, a.right ?? a.left, tt -> tt.r += (a.right != null ? -155 : 155));
        openMouth(p, tm);
      case 'down':
        mod(p, tm, body, tt -> { tt.y += 16; tt.sy *= 0.94; });
        mod(p, tm, head, tt -> { tt.y += 8; tt.r += 4; });
        mod(p, tm, a.left, tt -> tt.r += 18);
        mod(p, tm, a.right, tt -> tt.r -= 18);
        for (l in legs)
          mod(p, tm, l, tt -> tt.sy *= 0.94);
        openMouth(p, tm);
      case 'dead':
        mod(p, tm, body, tt -> { tt.y += 10; tt.r -= 6; });
        mod(p, tm, head, tt -> { tt.y += 6; tt.r -= 18; });
        mod(p, tm, a.left, tt -> tt.r += 35);
        mod(p, tm, a.right, tt -> tt.r -= 35);
        closeEyes(p, tm);
      case 'hey':
        mod(p, tm, a.left, tt -> tt.r += 150);
        mod(p, tm, a.right, tt -> tt.r -= 150);
        mod(p, tm, head, tt -> tt.y -= 4);
        openMouth(p, tm);
      default:
    }
    return tm;
  }

  /** Purple miss tint + closed eyes applied to a pose. */
  public static function missOf(p:RigProject, src:DynamicAccess<PartT>):DynamicAccess<PartT>
  {
    var tm = fill(p, src);
    for (id in tm.keys())
      tm.get(id).c = 0x8E7DE0;
    closeEyes(p, tm);
    var m = byRole(p, 'mouth');
    mod(p, tm, m, tt -> tt.v = 0);
    return tm;
  }

  static function over(p:RigProject, pose:DynamicAccess<PartT>, k:Float):DynamicAccess<PartT>
  {
    var rest = fill(p, p.rest);
    var out = new DynamicAccess<PartT>();
    for (id in pose.keys())
    {
      var a = rest.get(id) ?? pose.get(id);
      var b = pose.get(id);
      var r = lerpT(a, b, k);
      r.v = b.v;
      r.c = b.c;
      out.set(id, r);
    }
    return out;
  }

  /**
   * Generate editable starting poses and FNF animations from the parts' rest pose.
   * Existing poses/animations with the same names are replaced; others are kept.
   * Returns the names generated. This is a starting point: results depend on how the parts were
   * drawn and rigged, and are meant to be adjusted by hand.
   */
  public static function generate(p:RigProject, replace:Bool = true):Array<String>
  {
    var made = [];
    function putPose(name:String, folder:String, tm:DynamicAccess<PartT>)
    {
      if (!replace && p.poses.exists(x -> x.name == name)) return;
      p.poses = p.poses.filter(x -> !(x.name == name && x.folder == folder));
      p.poses.push({name: name, folder: folder, t: tm});
      made.push('$folder/$name');
    }
    function putAnim(an:RigAnim)
    {
      if (!replace && p.anims.exists(x -> x.fnfName == an.fnfName)) return;
      p.anims = p.anims.filter(x -> x.fnfName != an.fnfName);
      p.anims.push(an);
      made.push('${an.folder}/${an.name}');
    }
    var idle = generatedPose(p, 'idle');
    var dance = generatedPose(p, 'dance');
    putPose('Idle', 'Poses/Idle', idle);
    putPose('Dance', 'Poses/Dance', dance);
    var dirs = [['Left', 'left', 'singLEFT'], ['Down', 'down', 'singDOWN'], ['Up', 'up', 'singUP'], ['Right', 'right', 'singRIGHT']];
    var poseOf:Map<String, DynamicAccess<PartT>> = [];
    for (d in dirs)
    {
      var tm = generatedPose(p, d[1]);
      poseOf.set(d[2], tm);
      var up = d[0].toUpperCase();
      putPose('Sing $up', 'Poses/Sing $up', tm);
      putPose('Sing $up Miss', 'Poses/Miss', missOf(p, tm));
    }
    var hey = generatedPose(p, 'hey');
    putPose('Hey', 'Poses/Special', hey);

    // Animations (24 fps). Idle: bob down and back. Sing: hit with a small overshoot, then hold.
    var an = newAnim('Idle', 'Animations', 'idle', 12);
    for (id in idle.keys())
    {
      setKey(an, id, 0, idle.get(id));
      setKey(an, id, 4, dance.get(id));
      setKey(an, id, 11, idle.get(id));
    }
    putAnim(an);
    for (d in dirs)
    {
      var tm = poseOf.get(d[2]);
      var a1 = newAnim(d[2], 'Animations/Sing', d[2], 8);
      var hit = over(p, tm, 1.15);
      for (id in tm.keys())
      {
        setKey(a1, id, 0, hit.get(id));
        setKey(a1, id, 3, tm.get(id));
        setKey(a1, id, 7, tm.get(id));
      }
      putAnim(a1);
      var miss = missOf(p, tm);
      var a2 = newAnim(d[2] + 'miss', 'Animations/Miss', d[2] + 'miss', 8);
      for (id in miss.keys())
      {
        setKey(a2, id, 0, over(p, miss, 1.1).get(id));
        setKey(a2, id, 7, miss.get(id));
      }
      putAnim(a2);
    }
    var ah = newAnim('hey', 'Animations/Special', 'hey', 12);
    for (id in hey.keys())
    {
      setKey(ah, id, 0, idle.get(id));
      setKey(ah, id, 3, over(p, hey, 1.1).get(id));
      setKey(ah, id, 11, hey.get(id));
    }
    putAnim(ah);

    // Game Over animations (used when this character is the player).
    var dead = generatedPose(p, 'dead');
    putPose('Dead', 'Poses/Special', dead);
    var d1 = newAnim('firstDeath', 'Animations/Death', 'firstDeath', 24);
    var d2 = newAnim('deathLoop', 'Animations/Death', 'deathLoop', 12, 24, true);
    var d3 = newAnim('deathConfirm', 'Animations/Death', 'deathConfirm', 24);
    for (id in dead.keys())
    {
      setKey(d1, id, 0, idle.get(id));
      setKey(d1, id, 8, over(p, dead, 1.2).get(id));
      setKey(d1, id, 23, dead.get(id));
      setKey(d2, id, 0, dead.get(id));
      setKey(d2, id, 6, over(p, dead, 1.06).get(id));
      setKey(d2, id, 11, dead.get(id));
      setKey(d3, id, 0, dead.get(id));
      setKey(d3, id, 5, hey.get(id));
      setKey(d3, id, 23, hey.get(id));
    }
    putAnim(d1);
    putAnim(d2);
    putAnim(d3);
    return made;
  }
}
