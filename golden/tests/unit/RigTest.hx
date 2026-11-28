using Lambda;
import golden.editor.anim.RigData;
import golden.editor.anim.RigData.RigProject;

/** Unit tests for the Animation Studio model (golden.editor.anim.RigData). */
class RigTest
{
  static var passed = 0;
  static var failed = 0;

  static function check(name:String, ok:Bool, ?detail:Dynamic)
  {
    if (ok) passed++; else failed++;
    Sys.println((ok ? 'PASS  ' : 'FAIL  ') + name + (ok || detail == null ? '' : ' — ' + Std.string(detail)));
  }

  static function near(a:Float, b:Float, e = 0.01) return Math.abs(a - b) < e;

  static function project():RigProject
  {
    var p = RigData.emptyProject('test', 'Test');
    function add(id:String, name:String, px:Float, py:Float, x:Float, y:Float)
    {
      p.parts.push({id: id, name: name, image: '$id.png', variants: [], pivotX: px, pivotY: py, parent: null, role: RigData.guessRole(name)});
      p.rest.set(id, RigData.t(x, y));
    }
    add('legl', 'Left Leg', 10, 0, -20, -100);
    add('legr', 'Right Leg', 10, 0, 20, -100);
    add('body', 'Body', 40, 80, 0, -100);
    add('arml', 'Left Arm', 8, 0, -45, -170);
    add('handl', 'Left Hand', 8, 0, -45, -110);
    add('armr', 'Right Arm', 8, 0, 45, -170);
    add('head', 'Head', 40, 70, 0, -180);
    add('mouth', 'Mouth', 10, 5, 0, -200);
    p.parts[p.parts.length - 1].variants = ['mouth_open.png'];
    return p;
  }

  static function main()
  {
    check('role: Left Arm', RigData.guessRole('Left Arm') == 'armL');
    check('role: RightShoe.png', RigData.guessRole('RightShoe') == 'shoeR', RigData.guessRole('RightShoe'));
    check('role: Face', RigData.guessRole('Face') == 'face');
    check('role: Hair', RigData.guessRole('Hair') == 'hair');

    var p = project();
    var w0 = RigData.world(p, p.rest).get('handl');
    var n = RigData.autoRig(p);
    check('auto-rig links parts', n >= 5, n);
    check('hand parented to left arm', RigData.part(p, 'handl').parent == 'arml', RigData.part(p, 'handl').parent);
    check('arm parented to body', RigData.part(p, 'arml').parent == 'body');
    check('mouth parented to head', RigData.part(p, 'mouth').parent == 'head');
    check('legs stay unparented', RigData.part(p, 'legl').parent == null);
    var w1 = RigData.world(p, p.rest).get('handl');
    check('re-parenting keeps the hand in place', near(w0.tx, w1.tx) && near(w0.ty, w1.ty), [w0.tx, w0.ty, w1.tx, w1.ty]);

    // rotating the arm moves the hand (hierarchy)
    var tm = RigData.fill(p, p.rest);
    tm.get('arml').r += 90;
    var w2 = RigData.world(p, tm).get('handl');
    check('rotating the arm 90 deg swings the hand around the shoulder', near(w2.tx, -45 - 60) && near(w2.ty, -170), [w2.tx, w2.ty]);

    var made = RigData.generate(p);
    check('generator makes poses and animations', p.poses.length >= 10 && p.anims.length >= 10, made);
    var names = [for (a in p.anims) a.fnfName];
    for (req in ['idle', 'singLEFT', 'singDOWN', 'singUP', 'singRIGHT', 'singLEFTmiss', 'hey'])
      check('animation $req generated', names.contains(req));
    var left = p.poses.filter(x -> x.name == 'Sing LEFT')[0];
    var rest = RigData.fill(p, p.rest);
    check('Left pose raises the screen-left arm', left.t.get('arml').r > rest.get('arml').r + 45, left.t.get('arml').r);
    check('Left pose uses the open-mouth variant', left.t.get('mouth').v == 1);
    var miss = p.poses.filter(x -> x.name == 'Sing LEFT Miss')[0];
    check('miss pose is tinted', miss.t.get('body').c != 0xFFFFFF);

    // non-destructive generation keeps edited poses
    var edited = p.poses.filter(x -> x.name == 'Sing LEFT')[0];
    edited.t.get('arml').r = 123;
    var before = p.poses.length;
    RigData.generate(p, false);
    check('Generate (fill missing) keeps existing poses untouched', p.poses.filter(x -> x.name == 'Sing LEFT')[0].t.get('arml').r == 123 && p.poses.length == before);
    RigData.generate(p, true);
    check('Regenerate (replace) restores generated poses', p.poses.filter(x -> x.name == 'Sing LEFT')[0].t.get('arml').r != 123);

    // interpolation
    var an = RigData.newAnim('t', 'Animations', 't', 10);
    RigData.setKey(an, 'body', 0, RigData.t(0, 0, 0));
    RigData.setKey(an, 'body', 10, RigData.t(100, 0, 90));
    var s = RigData.sample(p, an, 5).get('body');
    check('linear interpolation halfway', near(s.x, 50) && near(s.r, 45), s);
    check('length grows to include keys', an.length == 11);
    RigData.setKeyEase(an, 'body', 0, 'quadOut');
    check('quadOut easing at the midpoint', near(RigData.sample(p, an, 5).get('body').x, 75), RigData.sample(p, an, 5).get('body').x);
    RigData.setKeyEase(an, 'body', 0, 'hold');
    check('hold easing keeps the first key until the next one', near(RigData.sample(p, an, 9).get('body').x, 0));
    RigData.setKeyEase(an, 'body', 0, 'linear');
    check('easing curves end at 1', [for (e in RigData.EASES) if (e != 'hold') Math.abs(RigData.ease(e, 1) - 1) < 1e-6].indexOf(false) < 0);
    check('move key', RigData.moveKey(an, 'body', 10, 12) && RigData.keyAt(an, 'body', 12) != null);
    check('move key refuses collisions', !RigData.moveKey(an, 'body', 0, 12));
    check('remove key', RigData.removeKey(an, 'body', 0) && RigData.keyAt(an, 'body', 0) == null);
    check('untracked part uses rest', near(RigData.sample(p, an, 3).get('head').y, rest.get('head').y));

    // JSON round trip
    var j = RigData.toJson(p);
    var q = RigData.fromJson(j);
    check('JSON round trip keeps parts/poses/anims', q.parts.length == p.parts.length && q.poses.length == p.poses.length && q.anims.length == p.anims.length);
    check('JSON round trip keeps keys', RigData.sortedKeys(q.anims[1], 'arml').length == RigData.sortedKeys(p.anims[1], 'arml').length);
    var bad = try { RigData.fromJson('{"x":1}'); false; } catch (e:Dynamic) true;
    check('invalid project rejected with a message', bad);
    var cyc = RigData.part(p, 'body');
    RigData.setParent(p, 'body', 'handl');
    check('parent cycles refused', cyc.parent == null);

    var inv = golden.editor.anim.RigData.Affine.trs(10, 20, 30, 2, 3);
    var pt = inv.apply(5, 7);
    var back = inv.invert().apply(pt.x, pt.y);
    check('matrix inverse', near(back.x, 5) && near(back.y, 7));

    // ---- symbols
    var sp = project();
    RigData.autoRig(sp);
    var symHead = RigData.part(sp, 'head');
    check('symbol: needs a name', RigData.makeSymbol(sp, 'head', '  ') != null);
    check('symbol: made from head + children', RigData.makeSymbol(sp, 'head', 'Head') == null);
    var sym = RigData.symbol(sp, 'Head');
    check('symbol: contains head and mouth', sym != null && sym.parts.length == 2 && sym.parts[0].parent == null && sym.parts[1].parent == 'head', sym);
    check('symbol: source parts become instance 1', symHead.sym == 'Head' && RigData.part(sp, 'mouth').symInst == symHead.symInst);
    check('symbol: duplicate name refused', RigData.makeSymbol(sp, 'arml', 'Head') != null);
    var before = sp.parts.length;
    var root2 = RigData.insertSymbol(sp, 'Head', 'body', 100, -50);
    check('symbol: instance adds 2 parts', sp.parts.length == before + 2 && root2 != null, sp.parts.length);
    var r2 = RigData.part(sp, root2);
    check('symbol: instance root under the chosen parent at x/y', r2.parent == 'body' && sp.rest.get(root2).x == 100 && sp.rest.get(root2).y == -50);
    var m2 = sp.parts.find(x -> x.symInst == r2.symInst && x.symPart == 'mouth');
    check('symbol: inner part parented inside the instance', m2 != null && m2.parent == root2 && m2.variants.length == 1);
    check('symbol: inner layout copied', m2 != null && near(sp.rest.get(m2.id).x, sp.rest.get('mouth').x) && near(sp.rest.get(m2.id).y, sp.rest.get('mouth').y));
    // edit instance 1 then apply to all
    RigData.part(sp, 'mouth').image = 'mouth_new.png';
    sp.rest.get('mouth').x += 7;
    var n2 = RigData.applySymbol(sp, 'mouth');
    check('symbol: apply updates the other instance', n2 == 1 && m2.image == 'mouth_new.png', [n2, m2.image]);
    check('symbol: apply copies inner layout', near(sp.rest.get(m2.id).x, sp.rest.get('mouth').x));
    check('symbol: apply keeps instance placement', sp.rest.get(root2).x == 100 && r2.parent == 'body');
    check('symbol: instance root found from inner part', RigData.instanceRoot(sp, m2.id).id == root2);
    var sj = RigData.fromJson(RigData.toJson(sp));
    check('symbol: survives save/load', RigData.symbol(sj, 'Head') != null && RigData.part(sj, root2).sym == 'Head');
    check('symbol: delete keeps parts', RigData.deleteSymbol(sp, 'Head') && RigData.part(sp, root2) != null && RigData.part(sp, root2).sym == null && sp.symbols.length == 0);

    // ---- skew (Animate matrices can be sheared)
    var sk = new golden.editor.anim.RigData.Affine(1.2, 0.3, 0.9, 1.1, 10, -4);
    var dc = sk.decompose();
    var back = golden.editor.anim.RigData.Affine.trs(dc.x, dc.y, dc.r, dc.sx, dc.sy, dc.k);
    check('skew: decompose -> trs round trip', near(back.a, sk.a, 1e-6) && near(back.b, sk.b, 1e-6) && near(back.c, sk.c, 1e-6) && near(back.d, sk.d, 1e-6), [back.a, back.b, back.c, back.d]);
    var flip = new golden.editor.anim.RigData.Affine(-1, 0, 0.4, 1, 0, 0).decompose();
    var fb = golden.editor.anim.RigData.Affine.trs(0, 0, flip.r, flip.sx, flip.sy, flip.k);
    check('skew: flipped + sheared round trip', near(fb.a, -1, 1e-6) && near(fb.c, 0.4, 1e-6) && near(fb.d, 1, 1e-6), [fb.a, fb.b, fb.c, fb.d]);
    var sp2 = project();
    sp2.rest.get('arml').sx = 2.0; // non-uniform parent scale: a rotated child needs shear to stay in place
    sp2.rest.get('arml').r = 30;
    sp2.rest.get('handl').r = 40;
    var before2 = golden.editor.anim.RigData.RigData.world(sp2, sp2.rest).get('handl');
    golden.editor.anim.RigData.RigData.setParent(sp2, 'handl', 'arml');
    var after2 = golden.editor.anim.RigData.RigData.world(sp2, sp2.rest).get('handl');
    check('skew: re-parenting under a non-uniformly scaled parent keeps the part exactly in place',
      near(before2.a, after2.a, 1e-6) && near(before2.b, after2.b, 1e-6) && near(before2.c, after2.c, 1e-6) && near(before2.d, after2.d, 1e-6) && near(before2.tx, after2.tx, 1e-6),
      [before2.c, after2.c]);

    // ---- generated motions + talk
    var mp = project();
    RigData.autoRig(mp);
    for (kind in RigData.MOTIONS)
    {
      var an = RigData.genMotion(mp, kind);
      check('motion "$kind" generated', an != null && an.length > 0 && an.name == kind);
    }
    var jump = RigData.genMotion(mp, 'jump');
    var up = RigData.sample(mp, jump, 8);
    check('jump: the character is higher at the top of the jump', up.get('body').y < mp.rest.get('body').y - 50, up.get('body').y);
    var nod = RigData.genMotion(mp, 'nod');
    check('nod: only the head rotates', RigData.sample(mp, nod, 3).get('head').r > mp.rest.get('head').r + 5 && RigData.sample(mp, nod, 3).get('body').r == mp.rest.get('body').r);
    check('wave needs an arm (null without one)', RigData.genMotion(RigData.emptyProject('e', 'e'), 'wave') == null);
    var talk = RigData.talkAnim(mp, 'mouth', 1);
    check('talk: mouth open at frame 3, closed at 0 and 6', RigData.sample(mp, talk, 3).get('mouth').v == 1 && RigData.sample(mp, talk, 0).get('mouth').v == 0 && RigData.sample(mp, talk, 6).get('mouth').v == 0);
    check('talk: holds (no in-between drawing)', RigData.sample(mp, talk, 4).get('mouth').v == 1);

    Sys.println('\n$passed passed, $failed failed');
    Sys.exit(failed == 0 ? 0 : 1);
  }
}
