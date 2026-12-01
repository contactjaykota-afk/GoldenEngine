package golden.editor;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxInputText;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import openfl.display.BitmapData;
import golden.audio.UISound;

/**
 * Golden Engine editor kit — shared widgets used by every Golden editor (one look, one behaviour).
 *
 * All widgets live on the editor's UI camera. When the environment variable `GOLDEN_UI_MAP=1` is set,
 * every widget logs its screen rectangle as `[GOLDEN UI] <id> @ x,y,w,h`, so automated tests can click
 * buttons and fields by name with real mouse input.
 */
class EditorUI
{
  // Two looks share these widgets (set by the editor before it builds its UI, see `useTheme`):
  // - PSYCH (most editors): the Psych Engine in-game editor look — the game is the workspace, the UI is
  //   compact translucent dark boxes floating over it, light-grey buttons with black pixel text, white
  //   input fields, check boxes.
  // - STUDIO (Event System): the FNF editor identity (black / charcoal / grey, pixel type) as a full editing workspace with gold accents,
  //   rounded controls and no hard borders.
  public static inline var TEXT:FlxColor = 0xFFFFFFFF;
  public static var BG:FlxColor = 0xFF2B2B2B; // workspace behind editors without a stage
  public static var PANEL:FlxColor = 0x99000000; // box / panel background
  public static var PANEL2:FlxColor = 0xCC333333; // tab / section header / folder row
  public static var HEADER:FlxColor = 0x99000000; // top and bottom bars
  public static var ACCENT:FlxColor = 0xFFF5C542; // Golden Engine gold: selected items, important actions
  public static var MUTED:FlxColor = 0xFFC8C8C8;
  public static var FIELD:FlxColor = 0xFFFFFFFF; // input field background
  public static var FIELD_TEXT:FlxColor = 0xFF000000;
  public static var SELECT:FlxColor = 0xFF6B5216; // selected list row (dark gold)
  public static var BUTTON:FlxColor = 0xFFD6D6D6;
  public static var BUTTON_HOVER:FlxColor = 0xFFFFFFFF;
  public static var BUTTON_ON:FlxColor = 0xFFF5C542; // pressed-in toggle button (gold)
  public static var BUTTON_TEXT:FlxColor = 0xFF000000;
  public static var BORDER:FlxColor = 0xFF000000;
  /** Rounded corners for buttons (STUDIO). */
  public static var ROUND:Int = 0;
  public static var theme(default, null):String = 'psych';

  /** Dark-control themes ('studio', 'codename'): dark fields, light text. 'psych' has white fields. */
  public static var dark(get, never):Bool;

  static function get_dark():Bool
    return theme != 'psych';

  /** Purple used by the Golden toolbars and header strips (Codename Engine-inspired look). */
  public static inline var PURPLE_TOP:FlxColor = 0xFF6A45A6;
  public static inline var PURPLE_BOTTOM:FlxColor = 0xFF3B2163;

  public static function useTheme(name:String):Void
  {
    theme = name;
    if (name == 'codename')
    {
      // Golden Engine editor look (user direction 2026-11-29, after the Codename Engine chart editor): the game /
      // artwork stays visible, panels are dark and translucent with a purple tint, purple controls, thin light
      // borders, gold (#F5C542) only for selection and important actions.
      BG = 0xFF14101A;
      PANEL = 0xCC120D19;
      PANEL2 = 0xE02E2045;
      HEADER = 0xF03B2163;
      ACCENT = 0xFFF5C542;
      MUTED = 0xFFB9AFCB;
      FIELD = 0xFF0D0912;
      FIELD_TEXT = 0xFFF4F0FA;
      SELECT = 0xFF5C4614;
      BUTTON = 0xFF3A2858;
      BUTTON_HOVER = 0xFF51387A;
      BUTTON_ON = 0xFF6B5216;
      BUTTON_TEXT = 0xFFF4F0FA;
      BORDER = 0x33FFFFFF;
      ROUND = 3;
    }
    else if (name == 'studio')
    {
      // FNF editor identity: black / charcoal / grey, gold for selected items and important actions
      BG = 0xFF0B0B0B;
      PANEL = 0xFF151515;
      PANEL2 = 0xFF222222;
      HEADER = 0xFF101010;
      ACCENT = 0xFFF5C542;
      MUTED = 0xFFA0A0A0;
      FIELD = 0xFF0A0A0A;
      FIELD_TEXT = 0xFFF2F2F2;
      SELECT = 0xFF4B3A12;
      BUTTON = 0xFF2B2B2B;
      BUTTON_HOVER = 0xFF3C3C3C;
      BUTTON_ON = 0xFF6B5216;
      BUTTON_TEXT = 0xFFF2F2F2;
      BORDER = 0x00000000;
      ROUND = 6;
    }
    else
    {
      BG = 0xFF2B2B2B;
      PANEL = 0x99000000;
      PANEL2 = 0xCC333333;
      HEADER = 0x99000000;
      ACCENT = 0xFFF5C542;
      MUTED = 0xFFC8C8C8;
      FIELD = 0xFFFFFFFF;
      FIELD_TEXT = 0xFF000000;
      SELECT = 0xFF6B5216;
      BUTTON = 0xFFD6D6D6;
      BUTTON_HOVER = 0xFFFFFFFF;
      BUTTON_ON = 0xFFF5C542;
      BUTTON_TEXT = 0xFF000000;
      BORDER = 0xFF000000;
      ROUND = 0;
    }
  }

  static var roundCache:Map<String, flixel.graphics.FlxGraphic> = [];

  /** A white rounded rectangle (tinted with `color`), cached per size. */
  public static function roundRect(x:Float, y:Float, w:Int, h:Int, r:Int, color:FlxColor):FlxSprite
  {
    w = Std.int(Math.max(1, w));
    h = Std.int(Math.max(1, h));
    var key = '$w x $h r $r';
    var g = roundCache.get(key);
    if (g == null || g.bitmap == null)
    {
      var bmp = new BitmapData(w, h, true, 0);
      var sh = new openfl.display.Shape();
      sh.graphics.beginFill(0xFFFFFF, 1);
      sh.graphics.drawRoundRect(0, 0, w, h, r * 2, r * 2);
      sh.graphics.endFill();
      bmp.draw(sh, null, null, null, null, true);
      g = flixel.graphics.FlxGraphic.fromBitmapData(bmp, false, key);
      g.persist = true;
      g.destroyOnNoUse = false;
      roundCache.set(key, g);
    }
    var s = new FlxSprite(x, y).loadGraphic(g);
    s.color = color;
    s.alpha = color.alphaFloat;
    s.scrollFactor.set();
    return s;
  }

  static var mapEnabled:Null<Bool> = null;

  public static function uiMapOn():Bool
  {
    if (mapEnabled == null) mapEnabled = #if sys Sys.getEnv('GOLDEN_UI_MAP') == '1' #else false #end;
    return mapEnabled;
  }

  public static function mapLog(id:String, x:Float, y:Float, w:Float, h:Float):Void
  {
    if (mapEnabled == null) mapEnabled = #if sys Sys.getEnv('GOLDEN_UI_MAP') == '1' #else false #end;
    if (mapEnabled) trace('[GOLDEN UI] $id @ ${Std.int(x)},${Std.int(y)},${Std.int(w)},${Std.int(h)}');
  }

  public static function text(x:Float, y:Float, w:Float, str:String, size:Int = 14, color:FlxColor = TEXT):FlxText
  {
    var t = new FlxText(x, y, w, str, size);
    t.setFormat(Paths.font('vcr.ttf'), size, color, LEFT);
    t.scrollFactor.set();
    return t;
  }

  public static function rect(x:Float, y:Float, w:Int, h:Int, color:FlxColor):FlxSprite
  {
    var s = new FlxSprite(x, y).makeGraphic(Std.int(Math.max(1, w)), Std.int(Math.max(1, h)), FlxColor.WHITE);
    s.color = color;
    s.alpha = color.alphaFloat;
    s.scrollFactor.set();
    return s;
  }

  /** Mouse position on a camera's screen (UI coordinates). */
  public static function mouseOver(cam:FlxCamera, x:Float, y:Float, w:Float, h:Float):Bool
  {
    if (!FlxG.mouse.visible) return false;
    var p = FlxG.mouse.getViewPosition(cam);
    var r = p.x >= x && p.x < x + w && p.y >= y && p.y < y + h;
    p.put();
    return r;
  }
}

/** Button with hover/press feedback, optional toggle state and tooltip. */
class EButton extends FlxSpriteGroup
{
  public var onClick:Null<Void->Void>;
  public var tooltip:String = '';
  public var toggled(default, set):Bool = false;
  public var enabled(default, set):Bool = true;
  public var caption(default, null):String;
  public var bw:Int;
  public var bh:Int;

  var bg:FlxSprite;
  var border:FlxSprite;
  var label:FlxText;
  var hovered:Bool = false;

  /** A fixed background colour (colour swatches). */
  public var fixedColor(default, set):Null<FlxColor> = null;

  function set_fixedColor(v:Null<FlxColor>):Null<FlxColor>
  {
    fixedColor = v;
    refreshColor();
    return v;
  }

  /** Drawn as a check box (white square, black X when on) instead of a button. */
  public var checkbox(default, set):Bool = false;
  var pressT:Float = 0;

  public function new(x:Float, y:Float, w:Int, h:Int, caption:String, ?onClick:Void->Void, ?tooltip:String)
  {
    super(x, y);
    this.caption = caption;
    this.onClick = onClick;
    this.tooltip = tooltip ?? '';
    bw = w;
    bh = h;
    border = EditorUI.rect(-1, -1, w + 2, h + 2, EditorUI.BORDER);
    border.visible = EditorUI.BORDER.alpha > 0;
    add(border);
    bg = EditorUI.ROUND > 0 ? EditorUI.roundRect(0, 0, w, h, EditorUI.ROUND, EditorUI.BUTTON) : EditorUI.rect(0, 0, w, h, EditorUI.BUTTON);
    add(bg);
    label = new FlxText(0, 0, w, caption, 13);
    label.setFormat(Paths.font('vcr.ttf'), 13, EditorUI.BUTTON_TEXT, CENTER);
    label.y = Std.int((h - label.height) / 2);
    add(label);
    scrollFactor.set();
    if (!suppressLog) EditorUI.mapLog('button:$caption', x, y, w, h);
  }

  /** Set while building rows whose positions are logged later by their container (Inspector). */
  public static var suppressLog:Bool = false;

  public function setCaption(c:String):Void
  {
    caption = c;
    label.text = c;
  }

  /** Caption colour (e.g. white text on a red Psych "Load Template" button). Kept across hover. */
  var textColor:Null<FlxColor> = null;

  public function setTextColor(c:FlxColor):Void
  {
    textColor = c;
    label.color = c;
  }

  /** Log the current position again (after the button was moved). */
  public function relog():Void
    EditorUI.mapLog('button:$caption', x, y, bw, bh);

  function set_toggled(v:Bool):Bool
  {
    toggled = v;
    refreshColor();
    return v;
  }

  function set_enabled(v:Bool):Bool
  {
    enabled = v;
    alpha = v ? 1 : 0.4;
    return v;
  }

  function set_checkbox(v:Bool):Bool
  {
    checkbox = v;
    refreshColor();
    return v;
  }

  function refreshColor():Void
  {
    if (bg == null) return;
    if (fixedColor != null)
    {
      bg.color = fixedColor;
      bg.alpha = hovered ? 0.8 : 1;
      if (textColor != null) label.color = textColor;
      return;
    }
    if (checkbox)
    {
      bg.color = EditorUI.dark ? (toggled ? EditorUI.ACCENT : (hovered ? EditorUI.BUTTON_HOVER : EditorUI.BUTTON)) : (hovered ? 0xFFEFF6FF : EditorUI.FIELD);
      label.color = EditorUI.dark ? 0xFF14101B : EditorUI.BUTTON_TEXT;
      return;
    }
    bg.color = toggled ? EditorUI.BUTTON_ON : (hovered ? EditorUI.BUTTON_HOVER : EditorUI.BUTTON);
    label.color = toggled && EditorUI.dark ? EditorUI.ACCENT : EditorUI.BUTTON_TEXT;
  }

  public function isHovered():Bool
    return hovered;

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible || !exists) return;
    if (pressT > 0)
    {
      pressT -= elapsed;
      var s = pressT > 0 ? 0.96 : 1.0;
      bg.scale.set(s, s);
    }
    var over = enabled && EditorUI.mouseOver(camera, x, y, bw, bh);
    if (over != hovered)
    {
      hovered = over;
      refreshColor();
      if (over) UISound.play(Hover);
      if (over && tooltip != '') EditorTooltip.show(tooltip);
      else if (!over) EditorTooltip.hide(tooltip);
    }
    if (over && FlxG.mouse.justReleased && onClick != null)
    {
      pressT = 0.08;
      UISound.play(Click);
      onClick();
    }
  }
}

/** Status-bar tooltip channel (the editor's status bar reads it). */
class EditorTooltip
{
  public static var current:String = '';

  public static function show(t:String):Void
    current = t;

  public static function hide(t:String):Void
    if (current == t) current = '';
}

/** Single-line text field (Golden style). `onCommit` fires on Enter and when focus is lost. */
class EField extends FlxSpriteGroup
{
  public var input:FlxInputText;
  public var onCommit:Null<String->Void>;
  public var onChange:Null<String->Void>;

  var lastCommitted:String;

  public function new(x:Float, y:Float, w:Int, value:String, ?id:String, size:Int = 14)
  {
    super(x, y);
    input = new FlxInputText(0, 0, w, value, size, EditorUI.FIELD_TEXT, EditorUI.FIELD);
    input.setFormat(Paths.font('vcr.ttf'), size, EditorUI.FIELD_TEXT);
    input.fieldBorderColor = EditorUI.BORDER;
    input.fieldBorderThickness = 1;
    input.caretColor = EditorUI.FIELD_TEXT;
    input.scrollFactor.set();
    add(input);
    lastCommitted = value;
    input.onEnter.add(_ -> commit());
    input.onFocusChange.add(f -> if (!f) commit());
    input.onTextChange.add((t, _) -> if (onChange != null) onChange(t));
    scrollFactor.set();
    if (id != null) EditorUI.mapLog('field:$id', x, y, w, input.height);
  }

  public var text(get, set):String;

  function get_text():String
    return input?.text ?? '';

  function set_text(v:String):String
  {
    if (input != null && !input.hasFocus)
    {
      input.text = v;
      lastCommitted = v;
    }
    return v;
  }

  public function hasFocus():Bool
    return input != null && input.hasFocus;

  /**
   * Flixel 6 crashes when an FlxInputText is destroyed while inside an FlxSpriteGroup (the group moves
   * it after its background sprites are gone), so the input is detached first.
   */
  override function destroy():Void
  {
    if (input != null)
    {
      var i = input;
      input = null;
      i.endFocus();
      remove(i, true);
      i.destroy();
    }
    super.destroy();
  }

  function commit():Void
  {
    if (input == null || input.text == lastCommitted) return;
    lastCommitted = input.text;
    if (onCommit != null) onCommit(input.text);
  }
}

private typedef InspectorRow =
{
  group:FlxSpriteGroup,
  h:Float,
  ?refresh:Void->Void,
  ?id:String,
  ?rel:Array<{dx:Float, dy:Float, w:Float, h:Float, id:String}>,
  /** Section (header title) the row belongs to; headers have `header` set. */
  ?section:String,
  ?header:String,
  /** Tooltip shown when the mouse is over the row's label. */
  ?tip:String,
  ?labelW:Float
}

/**
 * Property inspector: a scrollable column of labelled rows (header, text, number with -/+ steps,
 * toggle, choice, buttons). Values are read through getters on `refresh()` and written through setters,
 * so the inspector never owns data.
 */
class Inspector extends FlxSpriteGroup
{
  public var pw:Int;
  public var ph:Int;

  var rows:Array<InspectorRow> = [];
  var scrollY:Float = 0;
  var contentH:Float = 0;
  var bg:FlxSprite;
  var labelW:Int;

  public function new(x:Float, y:Float, w:Int, h:Int)
  {
    super(x, y);
    pw = w;
    ph = h;
    labelW = Std.int(w * 0.42);
    bg = EditorUI.rect(0, 0, w, h, EditorUI.PANEL);
    add(bg);
    scrollFactor.set();
  }

  /** Floating layout: grow / shrink with the content up to this height (0 = fixed height). */
  public var fitMax:Int = 0;

  var fitting:Bool = false;

  /** Change the panel height (editors with a resizable layout). */
  public function setHeight(h:Int):Void
  {
    ph = h;
    bg.setGraphicSize(pw, h);
    bg.updateHitbox();
    layout();
  }

  public static function fmt(v:Float):String
    return Std.string(Math.round(v * 1000) / 1000);

  /**
   * Plain-language names for technical labels (the technical name stays in the tooltip, and in the UI map
   * ids, so nothing that refers to a control changes).
   */
  static final FRIENDLY:Array<{r:EReg, to:String, why:String}> = [
    {r: ~/^(.*)\bAlpha\b(.*)$/, to: '$1Transparency$2', why: 'how see-through it is (0 = invisible, 1 = solid)'},
    {r: ~/^(.*)\bScroll ([XY])$/, to: '$1Background movement $2', why: 'how much it moves when the camera moves (0 = stays still, 1 = normal, less = far away)'},
    {r: ~/^(#\d+ )Scroll$/, to: '$1Background movement', why: 'how much it moves with the camera (scroll factor)'},
    {r: ~/^Pivot ([XY])$/, to: 'Rotation point $1', why: 'the point it turns and scales around (pivot)'},
    {r: ~/^Tween \(key at frame\)$/, to: 'Smooth animation (from this key)', why: 'how it moves to the next key: linear, ease in/out, bounce... or hold (tween / easing)'},
    {r: ~/^Easing$/, to: 'Motion style (easing)', why: 'how the movement speeds up and slows down'},
    {r: ~/^Anim offset ([XY])$/, to: 'Animation position fix $1', why: 'moves this animation so it lines up with the others (animation offset)'},
    {r: ~/^Offset ([XY])$/, to: 'Position fix $1', why: 'moves the whole character (offset)'},
    {r: ~/^FPS$/, to: 'Speed (frames per second)', why: 'frames per second'},
    {r: ~/^Frame indices$/, to: 'Frames to use', why: 'frame indices, e.g. 0,1,2,3 (empty = all frames)'},
    {r: ~/^Prefix$/, to: 'Frame name (prefix)', why: 'the frame name in the sprite sheet XML, without its number (prefix)'},
    {r: ~/^Blend$/, to: 'Mix mode (blend)', why: 'how it mixes with what is behind it (blend mode)'},
    {r: ~/^Sing time$/, to: 'Sing hold time', why: 'how long the sing pose holds before going back to idle (steps)'},
    {r: ~/^Pixel(.*)$/, to: 'Pixel art$1', why: 'turns off smoothing (antialiasing) for pixel art'}
  ];

  public static function friendly(label:String):{text:String, tip:Null<String>}
  {
    for (f in FRIENDLY)
      if (f.r.match(label)) return {text: f.r.replace(label, f.to), tip: '$label: ${f.why}'};
    return {text: label, tip: null};
  }

  /** Collapsed sections, remembered while the game runs (by header title). */
  static var collapsed:Map<String, Bool> = [];

  var currentSection:Null<String> = null;
  var hoverTip:Null<String> = null;

  /** Label of a row: friendly name, wraps if long (the row grows to fit). */
  function labelRow(g:FlxSpriteGroup, text:String):{h:Float, tip:Null<String>}
  {
    var f = friendly(text);
    var t = EditorUI.text(8, 4, labelW - 8, f.text, 13, EditorUI.TEXT);
    g.add(t);
    return {h: Math.max(26, t.height + 8), tip: f.tip};
  }

  public function clearRows():Void
  {
    EditorUI.mapLog('inspector:cleared', 0, 0, 0, 0);
    closeDropdown();
    choices = [];
    sliders = [];
    sliderDrag = null;
    for (r in rows)
    {
      remove(r.group, true);
      r.group.destroy();
    }
    rows = [];
    contentH = 0;
    currentSection = null;
    // (scroll position is kept across rebuilds; clamped in update() once the rows exist)
  }

  function addRow(g:FlxSpriteGroup, h:Float, ?refresh:Void->Void, ?rel:Array<{dx:Float, dy:Float, w:Float, h:Float, id:String}>, ?tip:String,
      ?header:String):Void
  {
    EButton.suppressLog = false;
    g.scrollFactor.set();
    rows.push({group: g, h: h, refresh: refresh, rel: rel, section: header != null ? null : currentSection, header: header, tip: tip, labelW: labelW});
    add(g);
    g.cameras = cameras;
    contentH += h;
    layout();
  }

  /**
   * Section header; click it to fold / unfold the section. `startFolded`: an advanced section that starts
   * folded the first time it is shown.
   */
  public function addHeader(title:String, startFolded:Bool = false):Void
  {
    // (automated UI runs, GOLDEN_UI_MAP=1, start everything unfolded so tests reach every control)
    if (startFolded && !collapsed.exists(title) && (!EditorUI.uiMapOn() #if sys || Sys.getEnv('GOLDEN_UI_FOLD') == '1' #end)) collapsed.set(title, true);
    var g = new FlxSpriteGroup();
    g.add(EditorUI.rect(0, 2, pw, 22, EditorUI.PANEL2));
    var folded = collapsed.get(title) == true;
    g.add(EditorUI.text(8, 5, pw - 16, (folded ? '+ ' : '- ') + title, 13, EditorUI.TEXT));
    currentSection = title;
    addRow(g, 28, null, [{dx: 0, dy: 2, w: pw, h: 22, id: 'header:$title'}], folded ? 'Click to show this section' : 'Click to fold this section', title);
  }

  public function addNote(str:String, ?color:FlxColor):FlxText
  {
    if (color == null) color = EditorUI.MUTED;
    var g = new FlxSpriteGroup();
    var t = EditorUI.text(8, 2, pw - 16, str, 13, color);
    g.add(t);
    addRow(g, t.height + 6);
    return t;
  }

  public function addText(label:String, get:Void->String, set:String->Void):EField
  {
    var g = new FlxSpriteGroup();
    var lb = labelRow(g, label);
    var f = new EField(labelW, 1, pw - labelW - 8, get());
    f.onCommit = v -> set(v);
    g.add(f);
    addRow(g, lb.h, () -> f.text = get(), [{dx: labelW, dy: 1, w: pw - labelW - 8, h: 20, id: 'field:$label'}], lb.tip);
    return f;
  }

  public function addNumber(label:String, get:Void->Float, set:Float->Void, step:Float = 1, ?min:Float, ?max:Float):EField
  {
    EButton.suppressLog = true;
    var g = new FlxSpriteGroup();
    var lb = labelRow(g, label);
    var fw = pw - labelW - 8 - 52;
    var f = new EField(labelW, 1, fw, fmt(get()));
    function apply(v:Float)
    {
      if (Math.isNaN(v)) return;
      if (min != null && v < min) v = min;
      if (max != null && v > max) v = max;
      set(v);
      f.text = fmt(get());
    }
    f.onCommit = s -> apply(Std.parseFloat(s));
    var mult = () -> FlxG.keys.pressed.SHIFT ? 10.0 : 1.0;
    var minus = new EButton(labelW + fw + 4, 1, 22, 20, '-', () -> apply(get() - step * mult()));
    var plus = new EButton(labelW + fw + 28, 1, 22, 20, '+', () -> apply(get() + step * mult()));
    g.add(f);
    g.add(minus);
    g.add(plus);
    addRow(g, lb.h, () -> f.text = fmt(get()), [
      {dx: labelW, dy: 1, w: fw, h: 20, id: 'field:$label'},
      {dx: labelW + fw + 4, dy: 1, w: 22, h: 20, id: 'button:$label -'},
      {dx: labelW + fw + 28, dy: 1, w: 22, h: 20, id: 'button:$label +'}
    ], lb.tip);
    return f;
  }

  public function addToggle(label:String, get:Void->Bool, set:Bool->Void):EButton
  {
    EButton.suppressLog = true;
    var g = new FlxSpriteGroup();
    var lb = labelRow(g, label);
    var b:EButton = null;
    // a Psych-style check box: white square, X when on
    b = new EButton(labelW, 1, 20, 20, get() ? 'X' : '', () ->
    {
      set(!get());
      b.setCaption(get() ? 'X' : '');
      b.toggled = get();
    });
    b.checkbox = true;
    b.toggled = get();
    g.add(b);
    addRow(g, lb.h, () ->
    {
      b.setCaption(get() ? 'X' : '');
      b.toggled = get();
    }, [{dx: labelW, dy: 1, w: 20, h: 20, id: 'toggle:$label'}], lb.tip);
    return b;
  }

  /** A value picked from a list: < and > step through `options()`; the middle shows the value. */
  public function addChoice(label:String, options:Void->Array<String>, get:Void->String, set:String->Void):Void
  {
    EButton.suppressLog = true;
    var g = new FlxSpriteGroup();
    var lb = labelRow(g, label);
    var vw = pw - labelW - 8 - 48;
    var valueText = EditorUI.text(labelW + 24, 4, vw, get(), 13, EditorUI.FIELD_TEXT);
    valueText.alignment = CENTER;
    function step(d:Int)
    {
      var o = options();
      if (o.length == 0) return;
      var i = o.indexOf(get());
      i = (i + d + o.length) % o.length;
      set(o[i]);
      valueText.text = get();
      trace('[GOLDEN EDITOR] $label = ${get()}');
    }
    g.add(EditorUI.rect(labelW + 23, 0, vw + 2, 22, EditorUI.BORDER));
    g.add(EditorUI.rect(labelW + 24, 1, vw, 20, EditorUI.FIELD));
    choices.push({g: g, x: labelW + 24, w: vw, label: label, options: options, set: v ->
    {
      set(v);
      valueText.text = get();
      trace('[GOLDEN EDITOR] $label = ${get()}');
    }, get: get});
    g.add(valueText);
    g.add(new EButton(labelW, 1, 22, 20, '<', () -> step(-1)));
    g.add(new EButton(labelW + 26 + vw, 1, 22, 20, '>', () -> step(1)));
    addRow(g, lb.h, () -> valueText.text = get(), [
      {dx: labelW, dy: 1, w: 22, h: 20, id: 'button:$label <'},
      {dx: labelW + 26 + vw, dy: 1, w: 22, h: 20, id: 'button:$label >'},
      {dx: labelW + 24, dy: 1, w: vw, h: 20, id: 'choice:$label'}
    ], lb.tip);
  }

  // ---- drop-down list for choices (click the value) ----
  var choices:Array<{g:FlxSpriteGroup, x:Float, w:Float, label:String, options:Void->Array<String>, set:String->Void, get:Void->String}> = [];
  var dropdown:Null<FlxSpriteGroup> = null;
  var dropItems:Array<{y:Float, v:String}> = [];
  var dropRect:{x:Float, y:Float, w:Float, h:Float} = {x: 0, y: 0, w: 0, h: 0};
  var dropFor:Null<{g:FlxSpriteGroup, x:Float, w:Float, label:String, options:Void->Array<String>, set:String->Void, get:Void->String}> = null;
  var dropScroll:Int = 0;

  function openDropdown(c:{g:FlxSpriteGroup, x:Float, w:Float, label:String, options:Void->Array<String>, set:String->Void, get:Void->String}):Void
  {
    closeDropdown();
    dropFor = c;
    var opts = c.options();
    if (opts.length == 0) return;
    var cur = opts.indexOf(c.get());
    var vis = Std.int(Math.min(10, opts.length));
    dropScroll = Std.int(Math.max(0, Math.min(opts.length - vis, cur - Std.int(vis / 2))));
    buildDropdown();
    for (r in rows)
      r.group.active = false;
    trace('[GOLDEN EDITOR] Drop-down "${c.label}" opened (${opts.length} choices)');
  }

  function buildDropdown():Void
  {
    if (dropdown != null)
    {
      remove(dropdown, true);
      dropdown.destroy();
    }
    var c = dropFor;
    var opts = c.options();
    var vis = Std.int(Math.min(10, opts.length));
    var ih = 20;
    var dx = c.g.x + c.x, dy = c.g.y + 22;
    var h = vis * ih + 4;
    if (dy + h > y + ph) dy = c.g.y - h; // open upwards near the bottom
    var w = Math.max(c.w, 120);
    if (dx + w > x + pw) dx = x + pw - w - 2;
    dropdown = new FlxSpriteGroup();
    dropdown.add(EditorUI.rect(dx - 1, dy - 1, Std.int(w + 2), h + 2, EditorUI.dark ? EditorUI.ACCENT : 0xFF000000));
    dropdown.add(EditorUI.rect(dx, dy, Std.int(w), h, EditorUI.dark ? 0xFF1D1727 : 0xFFF2F2F2));
    dropItems = [];
    dropRect = {x: dx, y: dy, w: w, h: h};
    var cur = c.get();
    for (i in 0...vis)
    {
      var v = opts[i + dropScroll];
      var iy = dy + 2 + i * ih;
      if (v == cur) dropdown.add(EditorUI.rect(dx + 2, iy, Std.int(w - 4), ih, EditorUI.SELECT));
      var tt = EditorUI.text(dx + 8, iy + 3, w - 12, v, 12, EditorUI.dark || v == cur ? EditorUI.TEXT : 0xFF000000);
      tt.wordWrap = false;
      dropdown.add(tt);
      dropItems.push({y: iy, v: v});
      EditorUI.mapLog('dropdown:${c.label}/$v', dx, iy, w, ih);
    }
    if (opts.length > vis) dropdown.add(EditorUI.text(dx + w - 40, dy + h - 14, 36, '${dropScroll + 1}-${dropScroll + vis}/${opts.length}', 9, EditorUI.MUTED));
    dropdown.cameras = cameras;
    dropdown.scrollFactor.set();
    add(dropdown);
    // positions were given in screen space; FlxSpriteGroup.add offset them by the group position
    dropdown.x = dropdown.x - x;
    dropdown.y = dropdown.y - y;
  }

  function closeDropdown():Void
  {
    if (dropdown != null)
    {
      remove(dropdown, true);
      dropdown.destroy();
      dropdown = null;
      dropFor = null;
      layout();
    }
  }

  /** Handles the drop-down list and slider drags; true when it used the mouse this frame. */
  function dropdownAndSliders():Bool
  {
    var m = FlxG.mouse.getViewPosition(camera);
    if (dropdown != null)
    {
      var inside = m.x >= dropRect.x && m.x < dropRect.x + dropRect.w && m.y >= dropRect.y && m.y < dropRect.y + dropRect.h;
      if (inside && FlxG.mouse.wheel != 0)
      {
        var n = dropFor.options().length;
        dropScroll = Std.int(Math.max(0, Math.min(n - Math.min(10, n), dropScroll - FlxG.mouse.wheel)));
        buildDropdown();
      }
      if (FlxG.mouse.justReleased)
      {
        if (inside)
          for (it in dropItems)
            if (m.y >= it.y && m.y < it.y + 20)
            {
              var c = dropFor;
              closeDropdown();
              UISound.play(Click);
              c.set(it.v);
              break;
            }
        if (!inside) closeDropdown();
      }
      m.put();
      return true;
    }
    if (FlxG.mouse.justPressed)
    {
      for (c in choices)
        if (c.g.visible && m.x >= c.g.x + c.x && m.x < c.g.x + c.x + c.w && m.y >= c.g.y + 1 && m.y < c.g.y + 21)
        {
          openDropdown(c);
          m.put();
          return true;
        }
      for (s in sliders)
        if (s.g.visible && m.x >= s.g.x + s.sx - 4 && m.x < s.g.x + s.sx + s.sw + 4 && m.y >= s.g.y + s.sy - 3 && m.y < s.g.y + s.sy + 15)
          sliderDrag = s;
    }
    if (sliderDrag != null)
    {
      var s = sliderDrag;
      var k = Math.max(0, Math.min(1, (m.x - s.g.x - s.sx) / s.sw));
      s.apply(s.min + (s.max - s.min) * k);
      s.show();
      if (!FlxG.mouse.pressed)
      {
        sliderDrag = null;
        trace('[GOLDEN EDITOR] Slider set');
      }
      m.put();
      return true;
    }
    m.put();
    return false;
  }

  /**
   * Title card for the selected thing: a coloured icon tile, the name and a subtitle (e.g. track and time).
   */
  public function addBanner(title:String, subtitle:String, ?icon:flixel.graphics.FlxGraphic, color:FlxColor = 0xFFF5C542):Void
  {
    var g = new FlxSpriteGroup();
    var h = 52;
    g.add(EditorUI.ROUND > 0 ? EditorUI.roundRect(4, 2, pw - 8, h - 4, 10, EditorUI.PANEL2) : EditorUI.rect(4, 2, pw - 8, h - 4, EditorUI.PANEL2));
    g.add(EditorUI.rect(4, 2, 4, h - 4, color));
    var tile = EditorUI.ROUND > 0 ? EditorUI.roundRect(14, 8, 36, 36, 8, color) : EditorUI.rect(14, 8, 36, 36, color);
    g.add(tile);
    if (icon != null)
    {
      var ic = new FlxSprite(22, 16).loadGraphic(icon);
      ic.color = 0xFF16101E;
      g.add(ic);
    }
    g.add(EditorUI.text(58, 8, pw - 66, title, 15, EditorUI.TEXT));
    g.add(EditorUI.text(58, 28, pw - 66, subtitle, 11, EditorUI.MUTED));
    addRow(g, h + 4);
  }

  /**
   * A number with a slider under it (drag the bar), plus the typed field. Same `field:<label>` id as a number
   * row, and `slider:<label>` for the bar.
   */
  public function addSlider(label:String, get:Void->Float, set:Float->Void, min:Float, max:Float, step:Float = 1):EField
  {
    var g = new FlxSpriteGroup();
    var lb = labelRow(g, label);
    var fw = pw - labelW - 8;
    var f = new EField(labelW, 1, fw, fmt(get()));
    function apply(v:Float)
    {
      if (Math.isNaN(v)) return;
      v = Math.max(min, Math.min(max, v));
      if (step > 0) v = Math.round(v / step) * step;
      set(v);
      f.text = fmt(get());
    }
    f.onCommit = s -> apply(Std.parseFloat(s));
    g.add(f);
    var sx = 8, sw = pw - 16, sy = Std.int(lb.h) + 2;
    g.add(EditorUI.ROUND > 0 ? EditorUI.roundRect(sx, sy + 3, sw, 6, 3, 0x55FFFFFF) : EditorUI.rect(sx, sy + 3, sw, 6, 0xFF6A6A6A));
    var fill = EditorUI.rect(sx, sy + 3, 2, 6, EditorUI.ACCENT);
    g.add(fill);
    var knob = EditorUI.ROUND > 0 ? EditorUI.roundRect(sx, sy, 12, 12, 6, EditorUI.TEXT) : EditorUI.rect(sx, sy, 10, 12, 0xFFFFFFFF);
    g.add(knob);
    function show()
    {
      var k = (get() - min) / Math.max(0.000001, max - min);
      k = Math.max(0, Math.min(1, k));
      fill.setGraphicSize(Std.int(Math.max(2, sw * k)), 6);
      fill.updateHitbox();
      fill.x = g.x + sx;
      knob.x = g.x + sx + sw * k - 6;
    }
    show();
    var rowH = lb.h + 18;
    sliders.push({g: g, sx: sx, sy: sy, sw: sw, min: min, apply: v -> apply(v), max: max, show: show});
    addRow(g, rowH, () ->
    {
      f.text = fmt(get());
      show();
    }, [{dx: labelW, dy: 1, w: fw, h: 20, id: 'field:$label'}, {dx: sx, dy: sy - 2, w: sw, h: 16, id: 'slider:$label'}], lb.tip);
    return f;
  }

  var sliders:Array<{g:FlxSpriteGroup, sx:Int, sy:Int, sw:Int, min:Float, max:Float, apply:Float->Void, show:Void->Void}> = [];
  var sliderDrag:Null<{g:FlxSpriteGroup, sx:Int, sy:Int, sw:Int, min:Float, max:Float, apply:Float->Void, show:Void->Void}> = null;

  public static final PALETTE:Array<String> = ['#FFFFFF', '#000000', '#F5C542', '#FF5C5C', '#FF9A5C', '#4ADE80', '#5CA8FF', '#B07CFF', '#FF6B9A', '#4FD1C5'];

  /** A colour: swatch, hex field and a row of quick colours. Same `field:<label>` id as a text row. */
  public function addColor(label:String, get:Void->String, set:String->Void):EField
  {
    var g = new FlxSpriteGroup();
    var lb = labelRow(g, label);
    var fw = pw - labelW - 8 - 28;
    var sw = EditorUI.rect(labelW, 1, 22, 20, 0xFFFFFFFF);
    function paint()
    {
      var c = FlxColor.fromString(get());
      sw.color = c ?? FlxColor.WHITE;
    }
    g.add(EditorUI.rect(labelW - 1, 0, 24, 22, 0xFF000000));
    g.add(sw);
    var f = new EField(labelW + 28, 1, fw, get());
    f.onCommit = v ->
    {
      set(v.trim());
      paint();
    };
    g.add(f);
    paint();
    var py = Std.int(lb.h) + 1;
    var n = PALETTE.length;
    var cw = Std.int((pw - 16 - (n - 1) * 3) / n);
    var rel = [{dx: labelW + 28.0, dy: 1.0, w: fw * 1.0, h: 20.0, id: 'field:$label'}];
    for (i in 0...n)
    {
      var hex = PALETTE[i];
      var b = new EButton(8 + i * (cw + 3), py, cw, 14, '', () ->
      {
        set(hex);
        f.text = hex;
        paint();
      }, 'Use $hex');
      b.fixedColor = FlxColor.fromString(hex);
      g.add(b);
      rel.push({dx: 8.0 + i * (cw + 3), dy: py * 1.0, w: cw * 1.0, h: 14.0, id: 'swatch:$label/$hex'});
    }
    addRow(g, lb.h + 18, () ->
    {
      f.text = get();
      paint();
    }, rel, lb.tip);
    return f;
  }

  /** One or more buttons on a row, sharing the width. */
  public function addButtons(buttons:Array<{caption:String, fn:Void->Void, ?tooltip:String}>):Array<EButton>
  {
    EButton.suppressLog = true;
    var g = new FlxSpriteGroup();
    var n = buttons.length;
    var bw = Std.int((pw - 16 - (n - 1) * 4) / n);
    var made = [];
    var rel = [];
    for (i in 0...n)
    {
      var b = new EButton(8 + i * (bw + 4), 1, bw, 22, buttons[i].caption, buttons[i].fn, buttons[i].tooltip);
      made.push(b);
      g.add(b);
      rel.push({dx: 8.0 + i * (bw + 4), dy: 1.0, w: bw * 1.0, h: 22.0, id: 'button:${buttons[i].caption}'});
    }
    addRow(g, 28, null, rel);
    return made;
  }

  public function refresh():Void
  {
    for (r in rows)
      if (r.refresh != null) r.refresh();
  }

  function layout():Void
  {
    var yy = 4 - scrollY;
    var total = 0.0;
    for (r in rows)
    {
      var folded = r.section != null && collapsed.get(r.section) == true;
      if (folded)
      {
        r.group.visible = false;
        r.group.active = false;
        continue;
      }
      r.group.x = x;
      r.group.y = y + yy;
      var inside = yy >= -2 && yy + r.h <= ph + 2;
      r.group.visible = inside;
      r.group.active = inside;
      if (inside && r.rel != null) for (e in r.rel)
        EditorUI.mapLog(e.id, x + e.dx, y + yy + e.dy, e.w, e.h);
      yy += r.h;
      total += r.h;
    }
    contentH = total;
    // floating Psych box: the panel is only as tall as its rows (up to fitMax), no empty grey space
    if (fitMax > 0)
    {
      var want = Std.int(Math.max(60, Math.min(fitMax, total + 10)));
      if (want != ph && !fitting)
      {
        fitting = true;
        setHeight(want);
        fitting = false;
      }
    }
  }

  /** Fold / unfold a section by its header title. */
  public function toggleSection(title:String):Void
  {
    collapsed.set(title, collapsed.get(title) != true);
    // redraw the header's +/- sign
    for (r in rows)
      if (r.header == title)
        for (m in r.group.members)
          if (Std.isOfType(m, FlxText))
          {
            var t:FlxText = cast m;
            t.text = (collapsed.get(title) ? '+ ' : '- ') + title;
          }
    EditorUI.mapLog('inspector:layout', 0, 0, 0, 0);
    layout();
    trace('[GOLDEN EDITOR] Section "$title" ${collapsed.get(title) ? "folded" : "shown"}');
  }

  override function update(elapsed:Float):Void
  {
    if (dropdownAndSliders())
    {
      super.update(elapsed);
      return;
    }
    var maxScroll = Math.max(0, contentH - ph + 8);
    if (scrollY > maxScroll)
    {
      scrollY = maxScroll;
      EditorUI.mapLog('inspector:layout', 0, 0, 0, 0);
      layout();
    }
    // header click = fold; label hover = tooltip with the technical name
    if (EditorUI.mouseOver(camera, x, y, pw, ph))
    {
      var m = FlxG.mouse.getViewPosition(camera);
      var tip:Null<String> = null;
      for (r in rows)
      {
        if (!r.group.visible) continue;
        var ry = r.group.y;
        if (m.y < ry || m.y >= ry + r.h) continue;
        if (r.header != null)
        {
          if (FlxG.mouse.justPressed)
          {
            toggleSection(r.header);
            break;
          }
          tip = r.tip;
        }
        else if (r.tip != null && m.x < x + (r.labelW ?? labelW)) tip = r.tip;
        break;
      }
      m.put();
      if (tip != hoverTip)
      {
        if (hoverTip != null) EditorTooltip.hide(hoverTip);
        if (tip != null) EditorTooltip.show(tip);
        hoverTip = tip;
      }
    }
    else if (hoverTip != null)
    {
      EditorTooltip.hide(hoverTip);
      hoverTip = null;
    }
    if (FlxG.mouse.wheel != 0 && EditorUI.mouseOver(camera, x, y, pw, ph) && contentH > ph)
    {
      scrollY = Math.max(0, Math.min(contentH - ph + 8, scrollY - FlxG.mouse.wheel * 30));
      EditorUI.mapLog('inspector:layout', 0, 0, 0, 0); // positions logged after this marker are current
      layout();
    }
    super.update(elapsed);
  }
}

typedef BrowserItem =
{
  /** Folder path, e.g. "Poses" or "Animations/Sing". Items with the same path are listed together. */
  folder:String,
  label:String,
  ?thumb:BitmapData,
  ?data:Dynamic
}

/**
 * Browser panel: search box + expandable folders of items, optionally with thumbnails.
 * Click a folder header to expand/collapse it, click an item to select it.
 */
class Browser extends FlxSpriteGroup
{
  public var pw:Int;
  public var ph:Int;
  public var onSelect:Null<BrowserItem->Void>;
  /** Called when an item is pressed in the browser and released outside it (drag and drop). */
  public var onDragOut:Null<BrowserItem->Void>;
  public var selected(default, null):Null<BrowserItem>;
  var pressedItem:Null<BrowserItem> = null;
  public var search:EField;

  var items:Array<BrowserItem> = [];
  var collapsed:Map<String, Bool> = [];
  var rowsGroup:FlxSpriteGroup;
  var rowRects:Array<{y:Float, h:Float, item:Null<BrowserItem>, folder:String}> = [];
  var scrollY:Float = 0;
  var contentH:Float = 0;
  var needsRebuild:Bool = true;
  var thumbSize:Int;

  public function new(x:Float, y:Float, w:Int, h:Int, thumbSize:Int = 0)
  {
    super(x, y);
    pw = w;
    ph = h;
    this.thumbSize = thumbSize;
    add(EditorUI.rect(0, 0, w, h, EditorUI.PANEL));
    search = new EField(6, 6, w - 12, '');
    EditorUI.mapLog('field:browser search', x + 6, y + 6, w - 12, 20);
    search.onChange = _ -> needsRebuild = true;
    add(search);
    add(EditorUI.text(w - 64, 9, 60, 'search', 10, EditorUI.MUTED));
    rowsGroup = new FlxSpriteGroup();
    add(rowsGroup);
    scrollFactor.set();
  }

  /** Floating layout: grow / shrink with the content up to this height (0 = fixed height). */
  public var fitMax:Int = 0;

  /** Change the panel height (floating Psych boxes are shorter than the old full-height sidebar). */
  public function setHeight(h:Int):Void
  {
    ph = h;
    var bg = members[0];
    bg.setGraphicSize(pw, h);
    bg.updateHitbox();
    bg.y = y;
    needsRebuild = true;
  }

  /** Start a folder collapsed (until the user opens it). */
  public function collapse(folder:String):Void
    if (!collapsed.exists(folder)) collapsed.set(folder, true);

  public function setItems(list:Array<BrowserItem>):Void
  {
    items = list;
    if (selected != null) selected = list.find(i -> i.folder == selected.folder && i.label == selected.label);
    needsRebuild = true;
  }

  public function select(item:Null<BrowserItem>, fire:Bool = true):Void
  {
    selected = item;
    needsRebuild = true;
    if (fire && item != null && onSelect != null) onSelect(item);
  }

  public function selectBy(folder:String, label:String, fire:Bool = true):Void
    select(items.find(i -> i.folder == folder && i.label == label), fire);

  function rebuild():Void
  {
    needsRebuild = false;
    rowsGroup.forEach(s -> s.destroy());
    rowsGroup.clear();
    rowRects = [];
    var q = search.text.toLowerCase().trim();
    var folders:Array<String> = [];
    for (i in items)
      if (!folders.contains(i.folder)) folders.push(i.folder);
    var yy:Float = 34;
    var top = 34;
    for (f in folders)
    {
      var visibleItems = items.filter(i -> i.folder == f && (q == '' || i.label.toLowerCase().indexOf(q) >= 0 || f.toLowerCase().indexOf(q) >= 0));
      if (q != '' && visibleItems.length == 0) continue;
      var depth = f.split('/').length - 1;
      var open = !collapsed.get(f) || q != '';
      addRowSprite(yy, 22, null, f, (open ? '- ' : '+ ') + f.split('/').pop() + ' (${visibleItems.length})', depth, true);
      yy += 24;
      if (!open) continue;
      for (it in visibleItems)
      {
        var h = it.thumb != null && thumbSize > 0 ? thumbSize + 6 : 22;
        addRowSprite(yy, h, it, f, it.label, depth + 1, false);
        yy += h + 2;
      }
    }
    contentH = yy - top;
    if (fitMax > 0)
    {
      var want = Std.int(Math.max(80, Math.min(fitMax, contentH + top + 8)));
      if (want != ph) setHeight(want); // rows are laid out again next frame with the new height
    }
  }

  function addRowSprite(yy:Float, h:Int, item:Null<BrowserItem>, folder:String, label:String, depth:Int, isFolder:Bool):Void
  {
    var ry = yy - scrollY;
    rowRects.push({y: yy, h: h, item: item, folder: folder});
    if (ry < 30 || ry + h > ph) return;
    var isSel = item != null && selected != null && item == selected;
    var indent = 6 + depth * 10;
    rowsGroup.add(EditorUI.rect(4, ry, pw - 8, h, isSel ? EditorUI.SELECT : (isFolder ? EditorUI.PANEL2 : 0x55000000)));
    var tx = indent;
    if (item != null && item.thumb != null && thumbSize > 0)
    {
      var s = new FlxSprite(indent, ry + 3).loadGraphic(item.thumb.clone()); // own copy: the sprite's graphic disposes it
      var sc = Math.min(thumbSize / s.frameWidth, thumbSize / s.frameHeight);
      s.setGraphicSize(Std.int(s.frameWidth * sc), Std.int(s.frameHeight * sc));
      s.updateHitbox();
      s.scrollFactor.set();
      rowsGroup.add(EditorUI.rect(indent, ry + 3, thumbSize, thumbSize, 0xFF3C3C3C));
      rowsGroup.add(s);
      tx += thumbSize + 8;
    }
    var t = EditorUI.text(tx, ry + (h - 16) / 2, pw - tx - 8, label, 13, isFolder ? EditorUI.ACCENT : EditorUI.TEXT);
    rowsGroup.add(t);
    rowsGroup.cameras = cameras;
    EditorUI.mapLog(isFolder ? 'folder:$folder' : 'item:$folder/$label', x + 4, y + ry, pw - 8, h);
  }

  function itemAt(viewY:Float):Null<{y:Float, h:Float, item:Null<BrowserItem>, folder:String}>
  {
    var my = viewY - y + scrollY;
    for (r in rowRects)
      if (my >= r.y && my < r.y + r.h) return r;
    return null;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (needsRebuild) rebuild();
    var inside = EditorUI.mouseOver(camera, x, y + 30, pw, ph - 30);
    if (FlxG.mouse.justPressed && inside)
    {
      var p = FlxG.mouse.getViewPosition(camera);
      pressedItem = itemAt(p.y)?.item;
      p.put();
    }
    if (FlxG.mouse.justReleased && pressedItem != null && !inside)
    {
      var it = pressedItem;
      pressedItem = null;
      if (onDragOut != null) onDragOut(it);
      return;
    }
    if (FlxG.mouse.justReleased && !inside) pressedItem = null;
    if (!inside) return;
    if (FlxG.mouse.wheel != 0 && contentH > ph - 34)
    {
      scrollY = Math.max(0, Math.min(contentH - ph + 40, scrollY - FlxG.mouse.wheel * 40));
      needsRebuild = true;
    }
    if (FlxG.mouse.justReleased)
    {
      pressedItem = null;
      var p = FlxG.mouse.getViewPosition(camera);
      var my = p.y - y + scrollY;
      p.put();
      for (r in rowRects)
        if (my >= r.y && my < r.y + r.h)
        {
          if (r.item == null)
          {
            collapsed.set(r.folder, !collapsed.get(r.folder));
            UISound.play(Scroll);
            needsRebuild = true;
          }
          else
          {
            UISound.play(Click);
            select(r.item);
          }
          break;
        }
    }
  }
}

/** Short messages that fade out (bottom right). */
class Toasts extends FlxSpriteGroup
{
  var list:Array<{t:FlxText, bg:FlxSprite, life:Float}> = [];

  /** Bottom-centre instead of bottom-right (editors with a key list in the bottom-right corner). */
  public var centered:Bool = false;

  public function new()
  {
    super();
    scrollFactor.set();
  }

  public function push(msg:String, color:FlxColor):Void
  {
    var t = EditorUI.text(0, 0, 420, msg, 14, color);
    var bg = EditorUI.rect(0, 0, 432, Std.int(t.height + 10), 0xDD000000);
    add(bg);
    add(t);
    list.push({t: t, bg: bg, life: 3.5});
    trace('[GOLDEN EDITOR] $msg');
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    var yy = FlxG.height - 34.0;
    var i = list.length - 1;
    while (i >= 0)
    {
      var e = list[i];
      e.life -= elapsed;
      if (e.life <= 0)
      {
        remove(e.t, true);
        remove(e.bg, true);
        e.t.destroy();
        e.bg.destroy();
        list.splice(i, 1);
      }
      else
      {
        yy -= e.bg.height + 4;
        var bx = centered ? (FlxG.width - 432) / 2 : FlxG.width - 440;
        e.bg.setPosition(bx, yy);
        e.t.setPosition(bx + 6, yy + 5);
        var a = Math.min(1, e.life / 0.4);
        e.t.alpha = e.bg.alpha = a;
      }
      i--;
    }
  }
}
