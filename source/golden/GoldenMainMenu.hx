package golden;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import openfl.display.BitmapData;

/**
 * Golden Engine — custom main menu (made in the Main Menu Editor), from `data/golden/mainmenu.json`
 * of the enabled mods:
 *
 *   { "version": 1, "background": "menuBG", "backgroundColor": "#FFFFFF", "logo": "", "logoX": 640,
 *     "logoY": 120, "logoScale": 1, "music": "", "spacing": 0, "offsetX": 0,
 *     "items": [ { "id": "storymode", "visible": true }, ... ],
 *     "custom": [ { "label": "PLAY BOPEEBO", "action": "song:bopeebo", "atlas": "" } ] }
 *
 * Built-in entries keep their behaviour; "items" sets their order and visibility. Custom entries open a
 * screen ("state:freeplay|story|options|credits|mods|editors"), start a song ("song:<id>") or open a
 * web page ("url:<address>"). Without an atlas, a button graphic is generated from the label.
 */
class GoldenMainMenu
{
  public static var config(get, never):Null<Dynamic>;
  static var cache:Null<Dynamic> = null;
  static var cacheTried:Bool = false;

  public static function clearCache():Void
  {
    cache = null;
    cacheTried = false;
  }

  static function get_config():Null<Dynamic>
  {
    if (cacheTried) return cache;
    cacheTried = true;
    var p = Paths.json('golden/mainmenu');
    if (!Assets.exists(p)) return null;
    try
    {
      cache = haxe.Json.parse(Assets.getText(p));
      trace('[GOLDEN] Main menu config loaded (${(cache.custom : Array<Dynamic>)?.length ?? 0} custom entries)');
    }
    catch (e:Dynamic)
    {
      trace('[GOLDEN] Invalid $p: $e');
      cache = null;
    }
    return cache;
  }

  public static function applyBackground(bg:FlxSprite):Void
  {
    var c = config;
    if (c == null) return;
    var key:String = c.background ?? '';
    if (key != '' && key != 'menuBG' && Assets.exists(Paths.image(key)))
    {
      bg.loadGraphic(Paths.image(key));
      bg.setGraphicSize(Std.int(FlxG.width * 1.2));
      bg.updateHitbox();
      bg.screenCenter();
    }
    var col:String = c.backgroundColor ?? '';
    if (col != '') bg.color = FlxColor.fromString(col) ?? FlxColor.WHITE;
    // position / size set with the mouse in the editor
    var bs:Float = c.bgScale ?? 1.0;
    if (bs != 1)
    {
      var cx = bg.x + bg.width / 2, cy = bg.y + bg.height / 2;
      bg.scale.set(bg.scale.x * bs, bg.scale.y * bs);
      bg.updateHitbox();
      bg.x = cx - bg.width / 2;
      bg.y = cy - bg.height / 2;
    }
    bg.x += c.bgX ?? 0.0;
    bg.y += c.bgY ?? 0.0;
  }

  /**
   * The flash picture shown when an entry is picked (FNF's magenta flicker), from the editor's
   * "Background Flash image" (`"flash": "<image key>"`). Null = FNF's own menuBGMagenta.
   */
  public static function flashKey():Null<String>
  {
    var key:String = config?.flash ?? '';
    return key != '' && Assets.exists(Paths.image(key)) ? key : null;
  }

  /** Load the editor's flash picture into FNF's flash sprite (no change without one). */
  public static function applyFlash(flash:FlxSprite):Void
  {
    var key = flashKey();
    if (key != null) flash.loadGraphic(Paths.image(key));
  }

  /**
   * Extra images, animated sprites and overlays added in the Main Menu Editor (`"layers": [...]`).
   * Each: {kind: "image" | "sprite" | "overlay", image, x, y (centre), scale, angle, alpha, visible,
   * front (above the entries), anim (Sparrow prefix), fps, blend ("normal" | "add" | "multiply" | "screen")}.
   * `front` false = behind the entries, true = in front of them.
   */
  public static function layers(front:Bool):Array<FlxSprite>
  {
    var out:Array<FlxSprite> = [];
    var list:Array<Dynamic> = config?.layers ?? [];
    for (l in list)
      if ((l.front == true) == front)
      {
        var s = makeLayer(l);
        if (s != null) out.push(s);
      }
    return out;
  }

  /** One editor layer as a sprite (null when its picture is missing). Shared with the editor preview. */
  public static function makeLayer(l:Dynamic):Null<FlxSprite>
  {
    var key:String = l?.image ?? '';
    if (key == '' || !Assets.exists(Paths.image(key))) return null;
    var kind:String = l.kind ?? 'image';
    var s = new FlxSprite();
    if (kind == 'sprite' && Assets.exists(Paths.file('images/$key.xml')))
    {
      s.frames = Paths.getSparrowAtlas(key);
      var prefix:String = l.anim ?? '';
      var fps:Float = l.fps ?? 24.0;
      s.animation.addByPrefix('idle', prefix, fps, true);
      if (s.animation.getByName('idle') == null || s.animation.getByName('idle').numFrames == 0)
      {
        // unknown prefix: play every frame of the sheet
        s.animation.remove('idle');
        s.animation.addByPrefix('idle', '', fps, true);
      }
      s.animation.play('idle');
    }
    else
      s.loadGraphic(Paths.image(key));
    if (kind == 'overlay')
    {
      s.setGraphicSize(FlxG.width, FlxG.height);
      s.updateHitbox();
    }
    var sc:Float = l.scale ?? 1.0;
    s.scale.set(s.scale.x * sc, s.scale.y * sc);
    s.updateHitbox();
    s.x = (l.x ?? FlxG.width / 2) - s.width / 2;
    s.y = (l.y ?? FlxG.height / 2) - s.height / 2;
    s.angle = l.angle ?? 0.0;
    s.alpha = l.alpha ?? 1.0;
    s.visible = l.visible != false;
    s.scrollFactor.set();
    s.blend = switch ((l.blend ?? 'normal' : String).toLowerCase())
    {
      case 'add': openfl.display.BlendMode.ADD;
      case 'multiply': openfl.display.BlendMode.MULTIPLY;
      case 'screen': openfl.display.BlendMode.SCREEN;
      default: null;
    };
    return s;
  }

  /** Per-entry style from the editor: {dx, dy, scale, color}. */
  public static function styleFor(name:String):Null<Dynamic>
  {
    var c = config;
    if (c == null || c.styles == null) return null;
    return Reflect.field(c.styles, name);
  }

  /** Apply an entry's moved position, size and colour (entry already placed at its normal spot, centred). */
  public static function styleItem(item:FlxSprite, name:String):Void
  {
    var st = styleFor(name);
    if (st == null) return;
    // renamed built-in entry: generated button art with the new label
    var label:String = st.label ?? '';
    var ami0 = Std.downcast(item, funkin.ui.AtlasMenuList.AtlasMenuItem);
    if (label != '' && ami0 != null)
    {
      ami0.frames = labelFrames(name, label, st.textColor, st.selectedColor, st.outlineColor);
      ami0.animation.addByPrefix('idle', '$name idle', 24);
      ami0.animation.addByPrefix('selected', '$name selected', 24);
      ami0.changeAnim('idle');
      trace('[GOLDEN] Menu entry $name renamed to "$label"');
    }
    item.x += st.dx ?? 0.0;
    item.y += st.dy ?? 0.0;
    var sc:Float = st.scale ?? 1.0;
    if (sc != 1)
    {
      item.scale.set(sc, sc);
      item.updateHitbox();
      // FNF menu items are drawn centred on x/y (offset = origin): keep that after resizing
      var ami = Std.downcast(item, funkin.ui.AtlasMenuList.AtlasMenuItem);
      if (ami != null && ami.centered)
      {
        ami.centerOrigin();
        ami.offset.copyFrom(ami.origin);
      }
    }
    var col:String = st.color ?? '';
    if (col != '') item.color = FlxColor.fromString(col) ?? FlxColor.WHITE;
    trace('[GOLDEN] Menu entry $name: moved ${st.dx ?? 0}, ${st.dy ?? 0}, size $sc, colour ${col == '' ? 'original' : col}');
  }

  public static function logo():Null<FlxSprite>
  {
    var c = config;
    if (c == null || c.logo == null || c.logo == '' || !Assets.exists(Paths.image(c.logo))) return null;
    var s = new FlxSprite().loadGraphic(Paths.image(c.logo));
    var sc:Float = c.logoScale ?? 1.0;
    s.scale.set(sc, sc);
    s.updateHitbox();
    s.x = (c.logoX ?? FlxG.width / 2) - s.width / 2;
    s.y = (c.logoY ?? 100.0) - s.height / 2;
    s.scrollFactor.set();
    return s;
  }

  public static function musicKey():Null<String>
  {
    var c = config;
    var k:String = c?.music ?? '';
    if (k == '') return null;
    return Assets.exists(Paths.music('$k/$k')) ? k : null;
  }

  /** Button frames ("<name> idle" / "<name> selected") generated from a label. */
  public static function labelFrames(name:String, label:String, ?textColor:String, ?selectedColor:String, ?outlineColor:String):FlxAtlasFrames
  {
    inline function col(s:Null<String>, def:FlxColor):FlxColor
      return (s == null || s == '') ? def : (FlxColor.fromString(s) ?? def);
    // FNF's bold menu lettering (the same font as the real menu buttons), tinted
    var bold = golden.editor.GameOverAssets.boldText(label.toUpperCase());
    var tc = col(textColor, FlxColor.WHITE);
    var idle = (tc & 0xFFFFFF) == 0xFFFFFF ? bold.clone() : golden.editor.NoteSkinGenerator.tint(bold, tc & 0xFFFFFF, 0, 1.2);
    var sel = golden.editor.NoteSkinGenerator.tint(bold, col(selectedColor, 0xFFFFC83D) & 0xFFFFFF, 0, 1.25);
    bold.dispose();
    // scale up to menu size (the bold font is ~70 px tall; FNF menu items are ~120-150 px)
    function up(b:BitmapData):BitmapData
    {
      var k = 1.5;
      var o = new BitmapData(Std.int(b.width * k), Std.int(b.height * k), true, 0);
      var m = new openfl.geom.Matrix();
      m.scale(k, k);
      o.draw(b, m, null, null, null, true);
      b.dispose();
      return o;
    }
    idle = up(idle);
    sel = up(sel);
    var w = Std.int(Math.max(idle.width, sel.width)) + 20, h = Std.int(Math.max(idle.height, sel.height)) + 10;
    var bmp = new BitmapData(w, h * 2, true, 0);
    bmp.copyPixels(idle, idle.rect, new openfl.geom.Point(10, 5));
    bmp.copyPixels(sel, sel.rect, new openfl.geom.Point(10, h + 5));
    idle.dispose();
    sel.dispose();
    // unique key per look, so a recoloured label is not served from the graphics cache
    var key = 'golden-menu-$name-' + haxe.crypto.Md5.encode('$label|$textColor|$selectedColor|$outlineColor');
    var frames = new FlxAtlasFrames(FlxGraphic.fromBitmapData(bmp, false, key, false));
    frames.addAtlasFrame(FlxRect.get(0, 0, w, h), FlxPoint.get(w, h), FlxPoint.get(0, 0), '$name idle0000');
    frames.addAtlasFrame(FlxRect.get(0, h, w, h), FlxPoint.get(w, h), FlxPoint.get(0, 0), '$name selected0000');
    return frames;
  }

  /** Callback for a custom entry's action. */
  public static function actionFor(action:String):Void->Void
  {
    var parts = (action ?? '').split(':');
    var kind = parts.shift();
    var arg = parts.join(':');
    return () ->
    {
      trace('[GOLDEN] Custom menu entry: $action');
      switch (kind)
      {
        case 'song':
          var err = golden.studio.GoldenStudio.playSong(arg, 'normal');
          if (err != null) trace('[GOLDEN] $err');
        case 'url':
          FlxG.openURL(arg);
        case 'state':
          switch (arg)
          {
            case 'freeplay': FlxG.switchState(() -> new funkin.ui.freeplay.FreeplayState());
            case 'story': FlxG.switchState(() -> new funkin.ui.story.StoryMenuState());
            case 'options': FlxG.switchState(() -> new funkin.ui.options.OptionsState());
            case 'credits': FlxG.switchState(() -> new funkin.ui.credits.CreditsState());
            case 'mods': FlxG.switchState(() -> new golden.ui.ModManagerState());
            case 'editors': FlxG.switchState(() -> new golden.editor.EditorHubState());
            default: trace('[GOLDEN] Unknown screen "$arg"');
          }
        default:
          trace('[GOLDEN] Unknown menu action "$action"');
      }
    };
  }
}
