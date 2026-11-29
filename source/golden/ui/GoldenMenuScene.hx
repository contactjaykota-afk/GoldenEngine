package golden.ui;

import flixel.FlxBasic;
import flixel.FlxSprite;
import openfl.display.BitmapData;

typedef GoldenMenuParts =
{
  /** Picture layers and the weather, back to front (buttons and the options gear always come after). */
  ordered:Array<{id:String, obj:FlxBasic}>,
  sprites:Map<String, FlxSprite>,
  weather:Null<GoldenMenuWeather>,
  bgPicture:Bool,
  benchPicture:Bool,
  logoPicture:Bool,
  logoGearPicture:Bool,
  lightLayers:Int
}

/**
 * Golden Engine — the Golden main menu's scene, built in ONE place for both the real main menu
 * (funkin.ui.mainmenu.MainMenuState) and the Main Menu Editor, from the same settings
 * (data/golden/mainmenu.json, "golden" block). Defaults are the designed layout; every element can be
 * moved, resized, rotated, made transparent, hidden, given another picture and re-layered:
 *
 *   "golden": {
 *     "order": ["background", "bench", "weather", "panel", "logoGear", "logo"],
 *     "elements": { "<id>": {"x": centreX, "y": centreY, "scale": 1, "angle": 0, "alpha": 1,
 *                            "visible": true, "image": "mainmenu/golden/mybench"} },
 *     "weather": {"rain": 1, "butterflies": true},
 *     "buttons": {"dx": 0, "dy": 0},           // the whole button column
 *     "gear": {"x": centreX, "y": centreY, "scale": 1}
 *   }
 */
class GoldenMenuScene
{
  public static final LAYERS:Array<String> = ['background', 'bench', 'weather', 'panel', 'logoGear', 'logo'];

  public static final NAMES:Map<String, String> = [
    'background' => 'Background',
    'bench' => 'BF & GF bench',
    'weather' => 'Weather',
    'panel' => 'Dark panel',
    'logoGear' => 'Logo gear',
    'logo' => 'Logo',
    'buttons' => 'Buttons column',
    'gear' => 'Options gear'
  ];

  /**
   * Processed pictures (the combined background, pictures with their white cut away) are made once and
   * reused, so rebuilding the menu (the editor does it after every change; the game when you come back)
   * does not redo the expensive work. Kept as persistent graphics (about 20 MB for the default menu).
   */
  static var graphics:Map<String, flixel.graphics.FlxGraphic> = [];

  static function cached(key:String, make:Void->BitmapData):flixel.graphics.FlxGraphic
  {
    var g = graphics.get(key);
    if (g != null && g.bitmap != null) return g;
    g = flixel.graphics.FlxGraphic.fromBitmapData(make(), false, 'golden-menu:' + key, false);
    g.persist = true;
    g.destroyOnNoUse = false;
    graphics.set(key, g);
    return g;
  }

  public static function gcfg(cfg:Dynamic):Dynamic
    return cfg?.golden ?? {};

  /** Saved settings of one element (or null). */
  public static function el(cfg:Dynamic, id:String):Dynamic
  {
    var els:Dynamic = gcfg(cfg).elements;
    return els == null ? null : Reflect.field(els, id);
  }

  /** Layer order, back to front (saved order first, missing layers in the designed order). */
  public static function order(cfg:Dynamic):Array<String>
  {
    var saved:Array<Dynamic> = gcfg(cfg).order ?? [];
    var out:Array<String> = [];
    for (s in saved)
      if (LAYERS.contains(Std.string(s)) && !out.contains(Std.string(s))) out.push(Std.string(s));
    for (l in LAYERS)
      if (!out.contains(l)) out.push(l);
    return out;
  }

  static function picture(cfg:Dynamic, id:String, file:String):Null<String>
  {
    var custom:String = el(cfg, id)?.image ?? '';
    if (custom != '' && Assets.exists(Paths.image(custom))) return Paths.image(custom);
    return GoldenMenuTheme.image(file);
  }

  /**
   * Apply an element's saved transform to a sprite that was first placed at its designed spot.
   * (x, y) is the centre; scale multiplies the designed size; angle in degrees.
   */
  public static function applyTransform(s:FlxSprite, cfg:Dynamic, id:String):Void
  {
    var e:Dynamic = el(cfg, id);
    if (e == null) return;
    var cx = s.x + s.width / 2, cy = s.y + s.height / 2;
    var k:Float = e.scale ?? 1.0;
    if (k != 1)
    {
      s.scale.set(s.scale.x * k, s.scale.y * k);
      s.updateHitbox();
    }
    var nx:Float = e.x ?? cx, ny:Float = e.y ?? cy;
    s.setPosition(nx - s.width / 2, ny - s.height / 2);
    s.angle = e.angle ?? 0.0;
    s.alpha = e.alpha ?? 1.0;
    s.visible = e.visible != false;
  }

  /** Build every picture layer and the weather. Sprites are not added anywhere; the caller does that. */
  public static function build(cfg:Dynamic, ?lowGraphics:Bool):GoldenMenuParts
  {
    var T = GoldenMenuTheme;
    var sprites:Map<String, FlxSprite> = [];
    var W = FlxG.width, H = FlxG.height;

    // background: landscape + light layers combined into one screen-sized picture (one full-screen blend)
    var bgKey = picture(cfg, 'background', 'background');
    var lightLayers = 0;
    for (i in 1...6)
      if (T.image('texture$i') != null) lightLayers++;
    var blendKey = haxe.Json.stringify(cfg?.textureBlend ?? {});
    var sceneG = cached('scene|$bgKey|$blendKey|${W}x$H', () ->
    {
      var sceneBmp = new BitmapData(W, H, false, 0xFF000000);
      var srcBg = bgKey != null ? openfl.Assets.getBitmapData(bgKey) : T.fallbackBackground();
      var fit = new openfl.geom.Matrix();
      fit.scale(W / srcBg.width, H / srcBg.height);
      sceneBmp.draw(srcBg, fit, null, null, null, true);
      for (i in 1...6)
      {
        var key = T.image('texture$i');
        if (key == null) continue;
        var tex = openfl.Assets.getBitmapData(key);
        var tm = new openfl.geom.Matrix();
        tm.scale(W / tex.width, H / tex.height);
        var mode:String = Reflect.field(cfg?.textureBlend ?? {}, 'texture$i') ?? 'normal';
        var blendMode = switch (mode)
        {
          case 'add': openfl.display.BlendMode.ADD;
          case 'screen': openfl.display.BlendMode.SCREEN;
          case 'overlay': openfl.display.BlendMode.OVERLAY;
          case 'multiply': openfl.display.BlendMode.MULTIPLY;
          default: openfl.display.BlendMode.NORMAL;
        }
        sceneBmp.draw(tex, tm, null, blendMode, null, true);
      }
      return sceneBmp;
    });
    var bg = new FlxSprite().loadGraphic(sceneG);
    bg.setGraphicSize(W, H);
    bg.updateHitbox();
    bg.setPosition(0, 0);
    applyTransform(bg, cfg, 'background');
    sprites.set('background', bg);

    // BF & GF on the bench (old setting "bench": {x, y, width} is still read as the designed spot)
    var benchKey = picture(cfg, 'bench', 'bench');
    if (benchKey != null)
    {
      var bench = new FlxSprite().loadGraphic(cached('cut|$benchKey', () -> T.cutWhite(openfl.Assets.getBitmapData(benchKey))));
      bench.antialiasing = true;
      var bc:Dynamic = cfg?.bench;
      bench.setGraphicSize(Std.int(bc?.width ?? 445.0));
      bench.updateHitbox();
      bench.setPosition(bc?.x ?? 130.0, bc?.y ?? 312.0);
      applyTransform(bench, cfg, 'bench');
      sprites.set('bench', bench);
    }

    // weather: rain/leaves everywhere, butterflies around the bench
    var wcfg:Dynamic = gcfg(cfg).weather ?? {};
    var weather:Null<GoldenMenuWeather> = null;
    var wEl:Dynamic = el(cfg, 'weather');
    if (wEl?.visible != false)
    {
      var b = sprites.get('bench');
      var area = b != null ? {x: b.x + b.width * 0.13, y: b.y - 40.0, w: b.width * 0.73, h: 150.0} : {x: 190.0, y: 272.0, w: 325.0, h: 150.0};
      var rain:Float = wcfg.rain ?? 1.0;
      weather = new GoldenMenuWeather(area, (lowGraphics ?? (golden.GoldenSettings.graphicsPreset == 'low')) ? 0.4 * rain : rain, wcfg.butterflies != false);
    }

    var panel = new FlxSprite().loadGraphic(cached('panel', T.panelGraphic));
    applyTransform(panel, cfg, 'panel');
    sprites.set('panel', panel);

    var gearKey = picture(cfg, 'logoGear', 'logo-gear');
    if (gearKey != null)
    {
      var lg = new FlxSprite().loadGraphic(cached('cutc|$gearKey', () -> T.cutWhite(openfl.Assets.getBitmapData(gearKey), true)));
      lg.antialiasing = true;
      lg.setGraphicSize(322);
      lg.updateHitbox();
      lg.setPosition(903 - lg.width / 2, 207 - lg.height / 2);
      applyTransform(lg, cfg, 'logoGear');
      lg.angularVelocity = 6; // turns slowly
      sprites.set('logoGear', lg);
    }

    var logoKey = picture(cfg, 'logo', 'logo');
    var logo = new FlxSprite();
    if (logoKey != null) logo.loadGraphic(cached('cut|$logoKey', () -> T.cutWhite(openfl.Assets.getBitmapData(logoKey)))) else logo.loadGraphic(cached('logofallback', T.logoFallback));
    logo.antialiasing = true;
    var lw:Float = cfg?.themeLogoWidth ?? 490.0;
    logo.setGraphicSize(Std.int(Math.min(lw, logo.frameWidth * 2.0)));
    logo.updateHitbox();
    logo.setPosition(1041 - logo.width / 2, 232 - logo.height / 2);
    applyTransform(logo, cfg, 'logo');
    sprites.set('logo', logo);

    var ordered:Array<{id:String, obj:FlxBasic}> = [];
    for (id in order(cfg))
    {
      if (id == 'weather')
      {
        if (weather != null) ordered.push({id: id, obj: weather});
      }
      else if (sprites.exists(id)) ordered.push({id: id, obj: sprites.get(id)});
    }
    for (s in sprites)
      s.scrollFactor.set();
    return {
      ordered: ordered,
      sprites: sprites,
      weather: weather,
      bgPicture: bgKey != null,
      benchPicture: benchKey != null,
      logoPicture: logoKey != null,
      logoGearPicture: gearKey != null,
      lightLayers: lightLayers
    };
  }

  /** Top-left of the first (selected) button; the column steps down by GoldenMenuTheme.BUTTON_STEP. */
  public static function buttonOrigin(cfg:Dynamic):{x:Float, y:Float}
  {
    var b:Dynamic = gcfg(cfg).buttons ?? {};
    return {x: GoldenMenuTheme.BUTTON_X + GoldenMenuTheme.SELECTED_SHIFT + (b.dx ?? 0.0), y: GoldenMenuTheme.BUTTON_TOP - 6 + (b.dy ?? 0.0)};
  }

  public static inline var GEAR_SIZE:Int = 58;

  /** Options gear: top-left and size. */
  public static function gearPlace(cfg:Dynamic):{x:Float, y:Float, size:Int}
  {
    var g:Dynamic = gcfg(cfg).gear ?? {};
    var size = Std.int(GEAR_SIZE * (g.scale ?? 1.0));
    var cx:Float = g.x ?? (FlxG.width - GEAR_SIZE / 2 - 18), cy:Float = g.y ?? (16 + GEAR_SIZE / 2);
    return {x: cx - size / 2, y: cy - size / 2, size: size};
  }

  /** Options gear frames ("options idle" / "options selected"), drawn or from images/mainmenu/golden/options.png. */
  public static function gearFrames(size:Int):flixel.graphics.frames.FlxAtlasFrames
  {
    var T = GoldenMenuTheme;
    var gKey = T.image('options');
    var idleB = gKey != null ? openfl.Assets.getBitmapData(gKey) : T.gearGraphic(size, false);
    var selB = gKey != null ? idleB : T.gearGraphic(size, true);
    var bmp = new BitmapData(size, size * 2, true, 0);
    var mtx = new openfl.geom.Matrix();
    mtx.scale(size / idleB.width, size / idleB.height);
    bmp.draw(idleB, mtx, null, null, null, true);
    mtx.translate(0, size);
    bmp.draw(selB, mtx, gKey != null ? new openfl.geom.ColorTransform(0.75, 0.75, 0.75) : null, null, null, true);
    var fr = new flixel.graphics.frames.FlxAtlasFrames(flixel.graphics.FlxGraphic.fromBitmapData(bmp, false, 'golden-theme-gear-$size', false));
    fr.addAtlasFrame(flixel.math.FlxRect.get(0, 0, size, size), flixel.math.FlxPoint.get(size, size), flixel.math.FlxPoint.get(), 'options idle0000');
    fr.addAtlasFrame(flixel.math.FlxRect.get(0, size, size, size), flixel.math.FlxPoint.get(size, size), flixel.math.FlxPoint.get(), 'options selected0000');
    return fr;
  }

  /** Entries shown as buttons (ids, in order) — the same rule the real menu uses. */
  public static function buttonIds(cfg:Dynamic, available:Array<String>):Array<String>
  {
    var T = GoldenMenuTheme;
    var listed:Array<Dynamic> = cfg?.items ?? [];
    var shown = available.filter(n -> n != 'options'
      && (T.DEFAULT_VISIBLE.contains(n) || n.indexOf('golden-custom') == 0 || listed.exists(o -> o.id == n && o.visible != false))
      && !listed.exists(o -> o.id == n && o.visible == false));
    if (listed.length == 0)
      shown.sort((a, b) ->
      {
        var ia = T.DEFAULT_VISIBLE.indexOf(a), ib = T.DEFAULT_VISIBLE.indexOf(b);
        return (ia < 0 ? 50 : ia) - (ib < 0 ? 50 : ib);
      });
    else
    {
      var pos = (n:String) ->
      {
        for (i in 0...listed.length)
          if (listed[i].id == n) return i;
        return 999;
      };
      shown.sort((a, b) -> pos(a) - pos(b));
    }
    return shown;
  }

  /** Button label for an entry (renamed labels and custom entries included). */
  public static function buttonLabel(cfg:Dynamic, name:String):String
  {
    var st = golden.GoldenMainMenu.styleFor(name);
    if (st != null && (st.label ?? '') != '') return Std.string(st.label).toUpperCase();
    if (name.indexOf('golden-custom') == 0)
    {
      var e:Dynamic = (cfg?.custom ?? [])[Std.parseInt(name.substr('golden-custom'.length))];
      return Std.string(e?.label ?? 'ENTRY').toUpperCase();
    }
    return GoldenMenuTheme.LABELS.get(name) ?? name.toUpperCase();
  }
}
