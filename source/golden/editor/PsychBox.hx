package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import golden.audio.UISound;
import golden.editor.EditorUI;

using StringTools;

private typedef PsychDrop =
{
  page:String,
  x:Float,
  y:Float,
  w:Float,
  ?h:Float,
  id:String,
  options:Void->Array<String>,
  get:Void->String,
  set:String->Void
}

/**
 * Golden Engine — Psych Engine-style floating editor box (user direction 2026-11-30: the non-chart editors
 * look like Psych Engine's in-game editors). A compact grey box with small tabs along its top edge; each
 * tab is a page of absolutely positioned controls (label above the control, like Psych): white text
 * fields, numeric steppers, check boxes, grey buttons and drop-down lists. The game stays visible
 * around it.
 *
 * - Drag a tab to move the box (a click without moving selects the tab); the small `_` at the right end
 *   of the tab strip folds the box to its tabs.
 * - Controls read their values through getters on `refresh()` and write through setters, so the box
 *   never owns data (like `Inspector`).
 * - `containsMouse()` tells the editor the mouse is over the box (or an open drop-down list), so clicks,
 *   drags and the mouse wheel there don't reach the workspace.
 */
class PsychBox extends FlxSpriteGroup
{
  public static inline var TAB_H:Int = 20;
  public static inline var BODY:FlxColor = 0xEE5E5E5E;
  public static inline var EDGE:FlxColor = 0xFF1F1F1F;
  public static inline var TAB_OFF:FlxColor = 0xEE363636;
  public static inline var LABEL:FlxColor = 0xFFFFFFFF;
  public static inline var TAB_ON:FlxColor = 0xFFFFFFFF;

  public var boxId:String;
  public var bw(default, null):Int;
  public var bh(default, null):Int;
  public var tabs(default, null):Array<String>;
  public var selected(default, null):String;
  public var folded(default, null):Bool = false;
  public var onTab:Null<String->Void>;

  var pages:Map<String, FlxSpriteGroup> = [];
  var tabSprites:Array<{name:String, x:Float, w:Float, bg:FlxSprite, label:FlxText}> = [];
  var body:FlxSprite;
  var edge:FlxSprite;
  var foldText:FlxText;
  var refreshers:Array<Void->Void> = [];
  var drops:Array<PsychDrop> = [];
  var dropList:Null<FlxSpriteGroup> = null;
  var dropFor:Null<PsychDrop> = null;
  var dropItems:Array<{y:Float, v:String}> = [];
  var dropRect:{x:Float, y:Float, w:Float, h:Float} = {x: 0, y: 0, w: 0, h: 0};
  var dropScroll:Int = 0;
  var press:Null<{mx:Float, my:Float, bx:Float, by:Float, tab:Null<String>, moved:Bool}> = null;

  static inline var DROP_ROWS:Int = 12;
  static inline var FOLD_W:Int = 18;

  /** No grey body, tabs or border: loose controls over the game (Psych's side buttons, bottom buttons). */
  public var bare(default, null):Bool = false;

  /** Top of the pages: below the tab strip, or 0 for a bare box. */
  var top:Int = TAB_H;

  public function new(id:String, x:Float, y:Float, w:Int, h:Int, tabs:Array<String>, bare:Bool = false)
  {
    super(x, y);
    boxId = id;
    this.bare = bare;
    top = bare ? 0 : TAB_H;
    bw = w;
    bh = h;
    this.tabs = tabs;
    scrollFactor.set();
    edge = EditorUI.rect(-1, -1, w + 2, TAB_H + h + 2, EDGE);
    add(edge);
    body = EditorUI.rect(0, TAB_H, w, h, BODY);
    add(body);
    var tw = (w - FOLD_W) / tabs.length;
    for (i in 0...tabs.length)
    {
      var tx = i * tw;
      var bg = EditorUI.rect(tx, 0, Std.int(tw) - (i < tabs.length - 1 ? 1 : 0), TAB_H, TAB_OFF);
      var lb = EditorUI.text(tx, 3, tw, tabs[i], 13, LABEL);
      lb.alignment = CENTER;
      add(bg);
      add(lb);
      tabSprites.push({name: tabs[i], x: tx, w: tw, bg: bg, label: lb});
      EditorUI.mapLog('tab:$id/' + tabs[i], x + tx, y, tw, TAB_H);
      var page = new FlxSpriteGroup(0, top);
      page.scrollFactor.set();
      add(page);
      pages.set(tabs[i], page);
    }
    add(EditorUI.rect(w - FOLD_W, 0, FOLD_W, TAB_H, TAB_OFF));
    foldText = EditorUI.text(w - FOLD_W, 1, FOLD_W, '_', 13, LABEL);
    foldText.alignment = CENTER;
    add(foldText);
    if (bare)
      for (m in members)
        if (!Std.isOfType(m, FlxSpriteGroup)) m.visible = false;
    selectTab(tabs[0]);
  }

  // ---- building ----------------------------------------------------------------------------------

  function page(tab:String):FlxSpriteGroup
  {
    var p = pages.get(tab);
    if (p == null) throw 'PsychBox $boxId: no tab "$tab"';
    return p;
  }

  /** Screen position of a point in a tab page (for the UI map). */
  function logAt(kind:String, tab:String, x:Float, y:Float, w:Float, h:Float):Void
    EditorUI.mapLog('$kind:$boxId/$tab', this.x + x, this.y + top + y, w, h);

  /** Small white label (Psych puts the label above its control). */
  public function label(tab:String, x:Float, y:Float, text:String, ?color:FlxColor):FlxText
  {
    var t = EditorUI.text(x, y, 0, text, 12, color ?? LABEL);
    t.wordWrap = false;
    t.autoSize = true;
    page(tab).add(t);
    return t;
  }

  /** A label whose text is read on `refresh()`. */
  public function liveLabel(tab:String, x:Float, y:Float, w:Float, get:Void->String, ?color:FlxColor):FlxText
  {
    var t = EditorUI.text(x, y, w, get(), 12, color ?? LABEL);
    page(tab).add(t);
    refreshers.push(() -> t.text = get());
    return t;
  }

  public function field(tab:String, x:Float, y:Float, w:Int, get:Void->String, set:String->Void, ?id:String):EField
  {
    var f = new EField(x, y, w, get(), null, 12);
    f.onCommit = v -> set(v);
    page(tab).add(f);
    refreshers.push(() -> f.text = get());
    logAt('field', '$tab/${id ?? 'field'}', x, y, w, 16);
    return f;
  }

  /** Numeric stepper: a field with + and - buttons (Shift = 10 steps). */
  public function stepper(tab:String, x:Float, y:Float, w:Int, get:Void->Float, set:Float->Void, step:Float = 1, ?min:Float, ?max:Float, ?id:String):EField
  {
    EButton.suppressLog = true;
    var f = new EField(x, y, w, Inspector.fmt(get()), null, 12);
    function apply(v:Float)
    {
      if (Math.isNaN(v)) return;
      if (min != null && v < min) v = min;
      if (max != null && v > max) v = max;
      set(v);
      f.text = Inspector.fmt(get());
    }
    f.onCommit = s -> apply(Std.parseFloat(s));
    var mult = () -> FlxG.keys.pressed.SHIFT ? 10.0 : 1.0;
    var plus = new EButton(x + w + 2, y, 16, 16, '+', () -> apply(get() + step * mult()));
    var minus = new EButton(x + w + 19, y, 16, 16, '-', () -> apply(get() - step * mult()));
    EButton.suppressLog = false;
    var p = page(tab);
    p.add(f);
    p.add(plus);
    p.add(minus);
    refreshers.push(() -> f.text = Inspector.fmt(get()));
    var n = id ?? 'stepper';
    logAt('field', '$tab/$n', x, y, w, 16);
    logAt('button', '$tab/$n +', x + w + 2, y, 16, 16);
    logAt('button', '$tab/$n -', x + w + 19, y, 16, 16);
    return f;
  }

  /** Psych check box: white square with an X, caption to its right. */
  public function check(tab:String, x:Float, y:Float, caption:String, get:Void->Bool, set:Bool->Void):EButton
  {
    EButton.suppressLog = true;
    var b:EButton = null;
    b = new EButton(x, y, 16, 16, get() ? 'X' : '', () ->
    {
      set(!get());
      b.setCaption(get() ? 'X' : '');
      b.toggled = get();
    });
    EButton.suppressLog = false;
    b.checkbox = true;
    b.toggled = get();
    var p = page(tab);
    p.add(b);
    label(tab, x + 21, y + 2, caption);
    refreshers.push(() ->
    {
      b.setCaption(get() ? 'X' : '');
      b.toggled = get();
    });
    logAt('toggle', '$tab/$caption', x, y, 16, 16);
    return b;
  }

  public function button(tab:String, x:Float, y:Float, w:Int, caption:String, fn:Void->Void, ?tooltip:String, ?color:FlxColor):EButton
  {
    EButton.suppressLog = true;
    var b = new EButton(x, y, w, 20, caption, fn, tooltip);
    EButton.suppressLog = false;
    if (color != null)
    {
      b.fixedColor = color;
      b.setTextColor(FlxColor.WHITE);
    }
    page(tab).add(b);
    logAt('button', '$tab/$caption', x, y, w, 20);
    return b;
  }

  /** Psych drop-down: white field showing the value, grey arrow; click to open the list. */
  public function dropdown(tab:String, x:Float, y:Float, w:Int, options:Void->Array<String>, get:Void->String, set:String->Void, id:String):Void
  {
    var p = page(tab);
    p.add(EditorUI.rect(x - 1, y - 1, w + 2, 18, EditorUI.BORDER));
    if (w > 24)
    {
      p.add(EditorUI.rect(x, y, w - 17, 16, EditorUI.FIELD));
      var t = EditorUI.text(x + 3, y + 1, w - 22, get(), 12, EditorUI.FIELD_TEXT);
      t.wordWrap = false;
      p.add(t);
      refreshers.push(() -> t.text = get());
    }
    p.add(EditorUI.rect(x + w - 16, y, 16, 16, EditorUI.BUTTON));
    var ar = EditorUI.text(x + w - 16, y + 1, 16, 'v', 12, EditorUI.BUTTON_TEXT);
    ar.alignment = CENTER;
    p.add(ar);
    drops.push({page: tab, x: x, y: y, w: w, id: id, options: options, get: get, set: set});
    logAt('choice', '$tab/$id', x, y, w, 16);
  }

  /** A button that opens a list of choices (e.g. Psych's "Load Week", the Stage Editor's "New"). */
  public function dropButton(tab:String, x:Float, y:Float, w:Int, caption:String, options:Void->Array<String>, set:String->Void, ?color:FlxColor,
      ?tooltip:String):EButton
  {
    EButton.suppressLog = true;
    var b = new EButton(x, y, w, 20, caption, null, tooltip);
    EButton.suppressLog = false;
    if (color != null)
    {
      b.fixedColor = color;
      b.setTextColor(FlxColor.WHITE);
    }
    page(tab).add(b);
    drops.push({page: tab, x: x, y: y, w: w, h: 20, id: caption, options: options, get: () -> '', set: set});
    logAt('button', '$tab/$caption', x, y, w, 20);
    return b;
  }

  // ---- Psych sprite list (radio buttons) --------------------------------------------------------

  var lists:Array<{page:String, x:Float, y:Float, w:Float, rows:Int, g:FlxSpriteGroup, items:Void->Array<{key:String, label:String}>,
    isOn:String->Bool, pick:(String, Bool)->Void, scroll:Int, keys:Array<String>}> = [];

  static inline var LIST_ROW:Int = 24;

  /**
   * Psych's sprite list: one row per item with a round radio button and white text; click picks an item
   * (Shift+click: `pick(key, true)`), the mouse wheel scrolls when there are more items than rows.
   */
  public function radioList(tab:String, x:Float, y:Float, w:Int, rows:Int, items:Void->Array<{key:String, label:String}>, isOn:String->Bool,
      pick:(String, Bool)->Void):Void
  {
    var g = new FlxSpriteGroup();
    g.scrollFactor.set();
    page(tab).add(g);
    var l = {page: tab, x: x, y: y, w: w + 0.0, rows: rows, g: g, items: items, isOn: isOn, pick: pick, scroll: 0, keys: []};
    lists.push(l);
    refreshers.push(() -> buildList(l));
    buildList(l);
  }

  static var radioOff:Null<flixel.graphics.FlxGraphic> = null;
  static var radioOn:Null<flixel.graphics.FlxGraphic> = null;

  static function radio(on:Bool):flixel.graphics.FlxGraphic
  {
    var g = on ? radioOn : radioOff;
    if (g != null && g.bitmap != null) return g;
    var bmp = new openfl.display.BitmapData(14, 14, true, 0);
    var sh = new openfl.display.Shape();
    sh.graphics.beginFill(0xFFFFFF, 1);
    sh.graphics.drawCircle(7, 7, 6.5);
    sh.graphics.endFill();
    if (on)
    {
      sh.graphics.beginFill(0x000000, 1);
      sh.graphics.drawCircle(7, 7, 3.5);
      sh.graphics.endFill();
    }
    bmp.draw(sh, null, null, null, null, true);
    g = flixel.graphics.FlxGraphic.fromBitmapData(bmp, false, on ? 'psych-radio-on' : 'psych-radio-off');
    g.persist = true;
    if (on) radioOn = g else radioOff = g;
    return g;
  }

  function buildList(l:{page:String, x:Float, y:Float, w:Float, rows:Int, g:FlxSpriteGroup, items:Void->Array<{key:String, label:String}>,
    isOn:String->Bool, pick:(String, Bool)->Void, scroll:Int, keys:Array<String>}):Void
  {
    l.g.forEach(s -> s.destroy());
    l.g.clear();
    var all = l.items();
    l.scroll = Std.int(Math.max(0, Math.min(all.length - l.rows, l.scroll)));
    l.keys = [];
    // the group sits at the page origin: add sprites in screen space relative to it
    var ox = l.g.x, oy = l.g.y;
    for (i in 0...Std.int(Math.min(l.rows, all.length - l.scroll)))
    {
      var it = all[i + l.scroll];
      var ry = l.y + i * LIST_ROW;
      var on = l.isOn(it.key);
      var r = new FlxSprite(ox + l.x, oy + ry + 3).loadGraphic(radio(on));
      r.scrollFactor.set();
      l.g.add(r);
      var t = EditorUI.text(ox + l.x + 20, oy + ry + 3, l.w - 22, it.label, 13, on ? 0xFFF5C542 : LABEL);
      t.wordWrap = false;
      l.g.add(t);
      l.keys.push(it.key);
      EditorUI.mapLog('item:$boxId/${it.label}', x + l.x, y + top + ry, l.w, LIST_ROW);
    }
    if (all.length > l.rows)
    {
      var more = EditorUI.text(ox + l.x, oy + l.y + l.rows * LIST_ROW, l.w, '${l.scroll + 1}-${l.scroll + l.keys.length} of ${all.length} (wheel)', 10, 0xFFBBBBBB);
      l.g.add(more);
    }
    // FlxSpriteGroup.add offset the sprites by the group position: take that back
    for (s in l.g.members)
    {
      s.x -= ox;
      s.y -= oy;
    }
  }

  /** Clicks and the wheel on the radio lists; true when one used the mouse. */
  function listInput(lx:Float, ly:Float):Bool
  {
    for (l in lists)
    {
      if (l.page != selected || folded) continue;
      var inside = lx >= l.x && lx < l.x + l.w && ly >= top + l.y && ly < top + l.y + l.rows * LIST_ROW;
      if (!inside) continue;
      if (FlxG.mouse.wheel != 0)
      {
        l.scroll -= FlxG.mouse.wheel;
        buildList(l);
        return true;
      }
      if (FlxG.mouse.justReleased)
      {
        var i = Std.int((ly - top - l.y) / LIST_ROW);
        if (i >= 0 && i < l.keys.length)
        {
          UISound.play(Click);
          l.pick(l.keys[i], FlxG.keys.pressed.SHIFT);
          refresh();
        }
        return true;
      }
    }
    return false;
  }

  // ---- state -------------------------------------------------------------------------------------

  public function selectTab(name:String):Void
  {
    if (!pages.exists(name)) return;
    selected = name;
    closeDrop();
    for (t in tabSprites)
    {
      var on = t.name == name;
      // Psych: the selected tab is white with black text
      t.bg.color = on ? TAB_ON : TAB_OFF;
      t.bg.alpha = (on ? TAB_ON : TAB_OFF).alphaFloat;
      t.label.color = on ? 0xFF000000 : 0xFFE0E0E0;
    }
    showPages();
    if (onTab != null) onTab(name);
  }

  function showPages():Void
  {
    for (k => p in pages)
    {
      var on = k == selected && !folded;
      p.visible = on;
      p.active = on;
    }
    body.visible = !folded && !bare;
    if (bare) return;
    edge.setGraphicSize(bw + 2, folded ? TAB_H + 2 : TAB_H + bh + 2);
    edge.updateHitbox();
    foldText.text = folded ? '+' : '_';
  }

  public function setFolded(v:Bool):Void
  {
    folded = v;
    closeDrop();
    showPages();
    trace('[GOLDEN EDITOR] Box "$boxId" ${v ? "folded" : "unfolded"}');
  }

  /** Re-read every control's value. */
  public function refresh():Void
  {
    for (r in refreshers)
      r();
  }

  /** Is the mouse over the box, or is one of its drop-down lists open? */
  public function containsMouse():Bool
  {
    if (!visible) return false;
    if (dropList != null || press != null) return true;
    if (bare) return EditorUI.mouseOver(camera, x, y, bw, bh);
    return EditorUI.mouseOver(camera, x - 1, y - 1, bw + 2, (folded ? TAB_H : TAB_H + bh) + 2);
  }

  // ---- drop-down list ----------------------------------------------------------------------------

  function openDrop(d:PsychDrop):Void
  {
    closeDrop();
    var opts = d.options();
    if (opts.length == 0) return;
    dropFor = d;
    var cur = opts.indexOf(d.get());
    var vis = Std.int(Math.min(DROP_ROWS, opts.length));
    dropScroll = Std.int(Math.max(0, Math.min(opts.length - vis, cur - Std.int(vis / 2))));
    buildDrop();
    for (p in pages)
      p.active = false;
    trace('[GOLDEN EDITOR] Drop-down "$boxId/${d.id}" opened (${opts.length} choices)');
  }

  function buildDrop():Void
  {
    if (dropList != null)
    {
      remove(dropList, true);
      dropList.destroy();
    }
    var d = dropFor;
    var opts = d.options();
    var vis = Std.int(Math.min(DROP_ROWS, opts.length));
    var ih = 18;
    var w = Math.max(d.w, 150);
    var dx = x + d.x, dy = y + top + d.y + 17;
    var h = vis * ih + 4;
    if (dy + h > FlxG.height - 4) dy = y + top + d.y - h - 1; // open upwards near the bottom
    if (dx + w > FlxG.width - 2) dx = FlxG.width - 2 - w;
    var g = new FlxSpriteGroup();
    g.add(EditorUI.rect(dx - 1, dy - 1, Std.int(w + 2), h + 2, 0xFF000000));
    g.add(EditorUI.rect(dx, dy, Std.int(w), h, 0xFFF2F2F2));
    dropItems = [];
    dropRect = {x: dx, y: dy, w: w, h: h};
    var cur = d.get();
    for (i in 0...vis)
    {
      var v = opts[i + dropScroll];
      var iy = dy + 2 + i * ih;
      if (v == cur) g.add(EditorUI.rect(dx + 2, iy, Std.int(w - 4), ih, 0xFF3A78D8));
      var t = EditorUI.text(dx + 6, iy + 2, w - 10, v, 12, v == cur ? 0xFFFFFFFF : 0xFF000000);
      t.wordWrap = false;
      g.add(t);
      dropItems.push({y: iy, v: v});
      EditorUI.mapLog('dropdown:$boxId/${d.id}/$v', dx, iy, w, ih);
    }
    if (opts.length > vis)
    {
      var more = EditorUI.text(dx + w - 70, dy + h - 13, 66, '${dropScroll + 1}-${dropScroll + vis}/${opts.length}', 10, 0xFF606060);
      more.alignment = RIGHT;
      g.add(more);
    }
    g.scrollFactor.set();
    g.cameras = cameras;
    add(g);
    // the list was built in screen space; FlxSpriteGroup.add offset it by the box position
    g.x -= x;
    g.y -= y;
    dropList = g;
  }

  function closeDrop():Void
  {
    if (dropList == null) return;
    remove(dropList, true);
    dropList.destroy();
    dropList = null;
    dropFor = null;
    showPages();
  }

  // ---- input -------------------------------------------------------------------------------------

  override function update(elapsed:Float):Void
  {
    if (!visible || !exists)
    {
      super.update(elapsed);
      return;
    }
    var m = FlxG.mouse.getViewPosition(camera);
    if (dropList != null)
    {
      var r = dropRect;
      var inside = m.x >= r.x && m.x < r.x + r.w && m.y >= r.y && m.y < r.y + r.h;
      if (inside && FlxG.mouse.wheel != 0)
      {
        var n = dropFor.options().length;
        dropScroll = Std.int(Math.max(0, Math.min(n - Math.min(DROP_ROWS, n), dropScroll - FlxG.mouse.wheel)));
        buildDrop();
      }
      if (FlxG.mouse.justReleased)
      {
        var picked:Null<String> = null;
        if (inside) for (it in dropItems)
          if (m.y >= it.y && m.y < it.y + 18) picked = it.v;
        var d = dropFor;
        closeDrop();
        if (picked != null)
        {
          UISound.play(Click);
          trace('[GOLDEN EDITOR] $boxId/${d.id} = $picked');
          d.set(picked);
          refresh();
        }
      }
      else if (FlxG.keys.justPressed.ESCAPE) closeDrop();
      m.put();
      return; // nothing under the list reacts while it is open
    }

    var lx = m.x - x, ly = m.y - y;
    if (!bare && FlxG.mouse.justPressed && lx >= 0 && lx < bw && ly >= 0 && ly < TAB_H)
    {
      var tab:Null<String> = null;
      for (t in tabSprites)
        if (lx >= t.x && lx < t.x + t.w) tab = t.name;
      press = {mx: m.x, my: m.y, bx: x, by: y, tab: tab, moved: false};
    }
    if (press != null)
    {
      if (!press.moved && Math.abs(m.x - press.mx) + Math.abs(m.y - press.my) > 4) press.moved = true;
      if (press.moved)
      {
        x = Math.round(Math.max(-bw + 60, Math.min(FlxG.width - 60, press.bx + m.x - press.mx)));
        y = Math.round(Math.max(0, Math.min(FlxG.height - TAB_H, press.by + m.y - press.my)));
      }
      if (!FlxG.mouse.pressed)
      {
        var p = press;
        press = null;
        if (p.moved) trace('[GOLDEN EDITOR] Box "$boxId" moved to ${Std.int(x)}, ${Std.int(y)}');
        else if (p.tab == null)
        {
          UISound.play(Click);
          setFolded(!folded);
        }
        else if (p.tab != selected)
        {
          UISound.play(Click);
          selectTab(p.tab);
          trace('[GOLDEN EDITOR] Box "$boxId": tab "${p.tab}"');
        }
      }
    }
    else if ((FlxG.mouse.justReleased || FlxG.mouse.wheel != 0) && !folded && listInput(lx, ly))
    {
      m.put();
      super.update(elapsed);
      return;
    }
    else if (FlxG.mouse.justReleased && !folded)
    {
      for (d in drops)
        if (d.page == selected && lx >= d.x && lx < d.x + d.w && ly >= top + d.y && ly < top + d.y + (d.h ?? 16))
        {
          UISound.play(Click);
          openDrop(d);
          m.put();
          return;
        }
    }
    m.put();
    super.update(elapsed);
  }
}

/**
 * Psych-style frame around an existing panel (an `Inspector`, a `Browser`, a group of tool buttons): a
 * small grey tab with the panel's title on top of it, a `_` to fold the panel away and a thin dark border.
 * Dragging the tab moves the frame and its panel together. Used by `GoldenEditorState.floatingUI()` to turn
 * the old fixed side panels into floating Psych boxes without rebuilding each editor's controls.
 */
class FloatFrame extends FlxSpriteGroup
{
  public var target(default, null):FlxSpriteGroup;
  public var title(default, null):String;
  public var folded(default, null):Bool = false;

  var size:Void->{w:Float, h:Float};
  var tab:FlxSprite;
  var label:FlxText;
  var fold:FlxText;
  var lines:Array<FlxSprite> = [];
  var press:Null<{mx:Float, my:Float, fx:Float, fy:Float, moved:Bool, onFold:Bool}> = null;

  public function new(target:FlxSpriteGroup, title:String, size:Void->{w:Float, h:Float})
  {
    super(target.x, target.y - PsychBox.TAB_H);
    this.target = target;
    this.title = title;
    this.size = size;
    scrollFactor.set();
    var w = Std.int(size().w);
    tab = EditorUI.rect(0, 0, w, PsychBox.TAB_H, PsychBox.TAB_ON);
    add(tab);
    add(EditorUI.rect(w - 18, 0, 18, PsychBox.TAB_H, PsychBox.TAB_OFF));
    label = EditorUI.text(0, 3, w - 18, title, 13, 0xFF000000);
    label.alignment = CENTER;
    label.wordWrap = false;
    add(label);
    fold = EditorUI.text(w - 18, 1, 18, '_', 13, PsychBox.LABEL);
    fold.alignment = CENTER;
    add(fold);
    for (i in 0...4)
    {
      var l = EditorUI.rect(0, 0, 1, 1, PsychBox.EDGE);
      lines.push(l);
      add(l);
    }
    placeLines();
    EditorUI.mapLog('frame:$title', x, y, w, PsychBox.TAB_H);
  }

  /** Border: top / bottom / left / right lines around tab + panel (local coordinates). */
  function placeLines():Void
  {
    var s = size();
    var h = PsychBox.TAB_H + (folded ? 0 : s.h);
    var spec = [[-1, -1, s.w + 2, 1], [-1, h, s.w + 2, 1], [-1, -1, 1, h + 2], [s.w, -1, 1, h + 2]];
    for (i in 0...4)
    {
      var l = lines[i];
      l.setGraphicSize(Std.int(Math.max(1, spec[i][2])), Std.int(Math.max(1, spec[i][3])));
      l.updateHitbox();
      l.setPosition(x + spec[i][0], y + spec[i][1]);
    }
  }

  public function setFolded(v:Bool):Void
  {
    folded = v;
    target.visible = !v;
    target.active = !v;
    fold.text = v ? '+' : '_';
    placeLines();
    trace('[GOLDEN EDITOR] Box "$title" ${v ? "folded" : "unfolded"}');
  }

  /** Move frame and panel so the frame's top-left is at (fx, fy). */
  public function moveTo(fx:Float, fy:Float):Void
  {
    var dx = fx - x, dy = fy - y;
    x = fx;
    y = fy;
    target.x += dx;
    target.y += dy;
    placeLines();
  }

  public function containsMouse():Bool
  {
    if (!visible) return false;
    if (press != null) return true;
    var s = size();
    return EditorUI.mouseOver(camera, x - 1, y - 1, s.w + 2, PsychBox.TAB_H + (folded ? 0 : s.h) + 2);
  }

  var lastH:Float = -1;

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    var s = size();
    if (s.h != lastH)
    {
      lastH = s.h; // the panel fits its content: follow its height
      placeLines();
    }
    var m = FlxG.mouse.getViewPosition(camera);
    if (FlxG.mouse.justPressed && m.x >= x && m.x < x + s.w && m.y >= y && m.y < y + PsychBox.TAB_H)
      press = {mx: m.x, my: m.y, fx: x, fy: y, moved: false, onFold: m.x >= x + s.w - 18};
    if (press != null)
    {
      if (!press.moved && Math.abs(m.x - press.mx) + Math.abs(m.y - press.my) > 4) press.moved = true;
      if (press.moved)
        moveTo(Math.round(Math.max(-s.w + 60, Math.min(FlxG.width - 60, press.fx + m.x - press.mx))),
          Math.round(Math.max(0, Math.min(FlxG.height - PsychBox.TAB_H, press.fy + m.y - press.my))));
      if (!FlxG.mouse.pressed)
      {
        var p = press;
        press = null;
        if (p.moved) trace('[GOLDEN EDITOR] Box "$title" moved to ${Std.int(x)}, ${Std.int(y)}');
        else if (p.onFold)
        {
          UISound.play(Click);
          setFolded(!folded);
        }
      }
    }
    m.put();
  }
}
