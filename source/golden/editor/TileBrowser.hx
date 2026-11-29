package golden.editor;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import golden.audio.UISound;
import golden.editor.EditorUI.BrowserItem;
import golden.editor.EditorUI.EField;

using StringTools;

/**
 * Visual asset browser (Event System): a search box and collapsible sections of picture tiles — each
 * tile is a coloured card with a recognisable icon (or the item's own thumbnail) and its name under it.
 * Click a tile to use it, or drag it out (onto the timeline) to drop it at a place. Same interface as the
 * list `Browser` (`setItems`, `onSelect`, `onDragOut`, `collapse`, `search`), and the same UI-map ids
 * (`item:<folder>/<label>`, `folder:<folder>`, `field:browser search`).
 */
class TileBrowser extends FlxSpriteGroup
{
  public var pw:Int;
  public var ph:Int;
  public var onSelect:Null<BrowserItem->Void>;
  public var onDragOut:Null<BrowserItem->Void>;
  /** Called once after the mouse rests on a tile (live previews), and with null when it leaves. */
  public var onHover:Null<Null<BrowserItem>->Void>;
  var hoverItem:Null<BrowserItem> = null;
  var hoverTime:Float = 0;
  var hoverFired:Bool = false;
  public var selected(default, null):Null<BrowserItem>;
  public var search:EField;
  /** Icon and colour for an item (set by the editor). */
  public var look:BrowserItem->{glyph:String, color:Int};

  static inline var PAD:Int = 10;
  static inline var GAP:Int = 6;
  static inline var CARD_H:Int = 42;
  static inline var LABEL_H:Int = 22;
  static inline var HEAD_H:Int = 24;
  static inline var TOP:Int = 44;

  var items:Array<BrowserItem> = [];
  var collapsed:Map<String, Bool> = [];
  var entries:Array<{y:Float, h:Float, x:Float, w:Float, item:Null<BrowserItem>, folder:String, sprites:Array<FlxSprite>, card:Null<FlxSprite>}> = [];
  var content:FlxSpriteGroup;
  var bg:FlxSprite;
  var hover:FlxSprite;
  var ghost:Null<FlxSprite> = null;
  var scrollY:Float = 0;
  var contentH:Float = 0;
  var needsRebuild:Bool = true;
  var needsLayout:Bool = false;
  var lastQuery:String = '';
  var pressed:Null<{item:BrowserItem, mx:Float, my:Float}> = null;
  var dragging:Bool = false;
  var cols:Int = 2;

  public function new(x:Float, y:Float, w:Int, h:Int)
  {
    super(x, y);
    pw = w;
    ph = h;
    look = _ -> {glyph: 'event', color: 0xFFC9A040};
    bg = EditorUI.rect(0, 0, w, h, EditorUI.PANEL);
    add(bg);
    // search box: rounded dark field with a magnifier
    add(EditorUI.roundRect(PAD, 9, w - PAD * 2, 26, 8, EditorUI.FIELD));
    var mag = new FlxSprite(PAD + 7, 14).loadGraphic(FxIcons.glyph('zoom', 16));
    mag.color = EditorUI.MUTED;
    mag.scrollFactor.set();
    add(mag);
    search = new EField(PAD + 28, 13, w - PAD * 2 - 34, '', null, 13);
    search.input.backgroundColor = 0x00000000;
    search.input.fieldBorderThickness = 0;
    search.onChange = _ -> needsRebuild = true;
    add(search);
    // logged after it is placed in the panel (tests click it by id)
    EditorUI.mapLog('field:browser search', search.x, search.y, w - PAD * 2 - 34, search.input.height);
    // hover outline: drawn behind the tiles
    hover = EditorUI.roundRect(0, 0, 10, 10, 8, EditorUI.ACCENT);
    hover.visible = false;
    add(hover);
    content = new FlxSpriteGroup();
    add(content);
    scrollFactor.set();
  }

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
    if (fire && item != null && onSelect != null) onSelect(item);
  }

  /** Change the panel height (resizable timeline). */
  public function setHeight(h:Int):Void
  {
    ph = h;
    bg.setGraphicSize(pw, h);
    bg.updateHitbox();
    needsLayout = true;
  }

  function rebuild():Void
  {
    needsRebuild = false;
    for (e in entries)
      for (s in e.sprites)
      {
        content.remove(s, true);
        s.destroy();
      }
    entries = [];
    var q = search.text.toLowerCase().trim();
    if (q != lastQuery) scrollY = 0;
    lastQuery = q;
    var folders:Array<String> = [];
    for (i in items)
      if (!folders.contains(i.folder)) folders.push(i.folder);
    if (q != '')
    {
      // best matches first: exact name, then names starting with the search, then names containing it
      function score(f:String):Int
      {
        var best = 4;
        for (i in items)
          if (i.folder == f)
          {
            var l = i.label.toLowerCase();
            best = Std.int(Math.min(best, l == q ? 0 : (l.startsWith(q) ? 1 : (l.indexOf(q) >= 0 ? 2 : 3))));
          }
        return best;
      }
      var order = [for (f in folders) {f: f, s: score(f), i: folders.indexOf(f)}];
      order.sort((a, b) -> a.s != b.s ? a.s - b.s : a.i - b.i);
      folders = [for (o in order) o.f];
    }
    var tileW = Std.int((pw - PAD * 2 - GAP * (cols - 1)) / cols);
    var yy:Float = 0;
    for (f in folders)
    {
      var list = items.filter(i -> i.folder == f && (q == '' || i.label.toLowerCase().indexOf(q) >= 0 || f.toLowerCase().indexOf(q) >= 0));
      if (q != '' && list.length == 0) continue;
      var open = !collapsed.get(f) || q != '';
      // section header: arrow, name, count
      var hs:Array<FlxSprite> = [];
      var arrow = EditorUI.text(PAD, 0, 16, open ? 'v' : '>', 12, EditorUI.ACCENT);
      var name = EditorUI.text(PAD + 16, 0, pw - PAD * 2 - 60, f.split('/').pop().toUpperCase(), 12, EditorUI.TEXT);
      var cnt = EditorUI.text(pw - PAD - 44, 0, 44, '${list.length}', 12, EditorUI.MUTED);
      cnt.alignment = RIGHT;
      var rule = EditorUI.rect(PAD, 0, pw - PAD * 2, 1, 0x33FFFFFF);
      for (s in [arrow, name, cnt, rule])
        hs.push(s);
      entries.push({y: yy, h: HEAD_H, x: 0, w: pw, item: null, folder: f, sprites: hs, card: null});
      for (s in hs)
        content.add(s);
      yy += HEAD_H;
      if (!open) continue;
      var c = 0;
      for (it in list)
      {
        var col = c % cols;
        var tx = PAD + col * (tileW + GAP);
        var lk = look(it);
        var card:FlxSprite;
        if (it.thumb != null)
        {
          card = new FlxSprite().loadGraphic(it.thumb.clone());
          var sc = Math.min(tileW / card.frameWidth, CARD_H / card.frameHeight);
          card.setGraphicSize(Std.int(card.frameWidth * sc), Std.int(card.frameHeight * sc));
          card.updateHitbox();
        }
        else
          card = new FlxSprite().loadGraphic(FxIcons.tile(lk.glyph, lk.color, tileW, CARD_H));
        card.scrollFactor.set();
        var label = EditorUI.text(0, 0, tileW + 4, it.label, 11, EditorUI.TEXT);
        label.alignment = CENTER;
        label.wordWrap = true;
        var sp:Array<FlxSprite> = [card, label];
        for (s in sp)
          content.add(s);
        entries.push({y: yy, h: CARD_H + LABEL_H, x: tx, w: tileW, item: it, folder: f, sprites: sp, card: card});
        c++;
        if (c % cols == 0) yy += CARD_H + LABEL_H + GAP;
      }
      if (c % cols != 0) yy += CARD_H + LABEL_H + GAP;
      yy += 4;
    }
    contentH = yy;
    content.cameras = cameras;
    layout();
  }

  function layout():Void
  {
    needsLayout = false;
    scrollY = Math.max(0, Math.min(Math.max(0, contentH - (ph - TOP - 6)), scrollY));
    EditorUI.mapLog('browser:layout', 0, 0, 0, 0);
    for (e in entries)
    {
      var ry = TOP + e.y - scrollY;
      var vis = ry >= TOP - 2 && ry + e.h <= ph + 2;
      if (e.item == null)
      {
        // header sprites: arrow, name, count, rule
        e.sprites[0].setPosition(x + PAD, y + ry + 6);
        e.sprites[1].setPosition(x + PAD + 16, y + ry + 6);
        e.sprites[2].setPosition(x + pw - PAD - 44, y + ry + 6);
        e.sprites[3].setPosition(x + PAD, y + ry + HEAD_H - 2);
        for (s in e.sprites)
          s.visible = vis;
        if (vis) EditorUI.mapLog('folder:${e.folder}', x + PAD, y + ry, pw - PAD * 2, HEAD_H);
      }
      else
      {
        var card = e.sprites[0], label = e.sprites[1];
        card.setPosition(x + e.x + (e.w - card.width) / 2, y + ry + (CARD_H - card.height) / 2);
        label.setPosition(x + e.x - 2, y + ry + CARD_H + 3);
        card.visible = label.visible = vis;
        if (vis) EditorUI.mapLog('item:${e.folder}/${e.item.label}', x + e.x, y + ry, e.w, CARD_H);
      }
    }
  }

  function entryAt(vx:Float, vy:Float):Null<{y:Float, h:Float, x:Float, w:Float, item:Null<BrowserItem>, folder:String, sprites:Array<FlxSprite>, card:Null<FlxSprite>}>
  {
    var my = vy - y - TOP + scrollY, mx = vx - x;
    if (vy - y < TOP) return null;
    for (e in entries)
      if (my >= e.y && my < e.y + e.h && mx >= e.x && mx < e.x + e.w) return e;
    return null;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (needsRebuild) rebuild();
    else if (needsLayout) layout();
    var p = FlxG.mouse.getViewPosition(camera);
    var inside = FlxG.mouse.visible && p.x >= x && p.x < x + pw && p.y >= y && p.y < y + ph;
    var e = inside ? entryAt(p.x, p.y) : null;
    // hover outline on tiles
    if (e != null && e.item != null && !dragging)
    {
      var c = e.sprites[0];
      hover.setGraphicSize(Std.int(e.w + 4), CARD_H + 4);
      hover.updateHitbox();
      hover.setPosition(x + e.x - 2, c.y - (CARD_H - c.height) / 2 - 2);
      hover.alpha = 0.9;
      hover.visible = true;
    }
    else
      hover.visible = false;

    // resting on a tile: tell the editor (live preview of effects)
    var hi = e != null && !dragging ? e.item : null;
    if (hi != hoverItem)
    {
      hoverItem = hi;
      hoverTime = 0;
      hoverFired = false;
    }
    else if (hi != null && !hoverFired && (hoverTime += elapsed) > 0.45)
    {
      hoverFired = true;
      if (onHover != null) onHover(hi);
    }
    if (FlxG.mouse.justPressed && e != null && e.item != null) pressed = {item: e.item, mx: p.x, my: p.y};
    if (pressed != null && FlxG.mouse.pressed && !dragging && Math.abs(p.x - pressed.mx) + Math.abs(p.y - pressed.my) > 8)
    {
      dragging = true;
      var lk = look(pressed.item);
      ghost = new FlxSprite().loadGraphic(FxIcons.tile(lk.glyph, lk.color, 60, 40));
      ghost.alpha = 0.8;
      ghost.scrollFactor.set();
      ghost.cameras = cameras;
      add(ghost);
    }
    if (ghost != null) ghost.setPosition(p.x - 30, p.y - 20);
    if (FlxG.mouse.justReleased)
    {
      var pr = pressed;
      pressed = null;
      if (ghost != null)
      {
        remove(ghost, true);
        ghost.destroy();
        ghost = null;
      }
      var wasDrag = dragging;
      dragging = false;
      if (pr != null && !inside)
      {
        if (onDragOut != null) onDragOut(pr.item);
      }
      else if (inside && e != null)
      {
        if (e.item == null)
        {
          collapsed.set(e.folder, !collapsed.get(e.folder));
          UISound.play(Scroll);
          needsRebuild = true;
        }
        else if (pr != null && pr.item == e.item && !wasDrag)
        {
          UISound.play(Click);
          select(e.item);
        }
      }
    }
    if (inside && FlxG.mouse.wheel != 0 && contentH > ph - TOP)
    {
      scrollY -= FlxG.mouse.wheel * 50;
      layout();
    }
    p.put();
  }
}
