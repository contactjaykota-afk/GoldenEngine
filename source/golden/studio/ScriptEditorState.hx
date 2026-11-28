package golden.studio;

import flixel.FlxSprite;
import flixel.input.keyboard.FlxKey;
import flixel.text.FlxInputText;
import flixel.text.FlxInputText.FlxInputTextChange;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextFormat;
import flixel.util.FlxColor;
import funkin.modding.PolymodHandler;
import funkin.ui.MusicBeatState;
import golden.audio.UISound;
import golden.studio.SyntaxHighlighter;
import golden.ui.GoldenDialogs;
import golden.ui.GoldenUI;
import golden.ui.GoldenUI.GoldenButton;
#if sys
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
#end

typedef OpenDoc =
{
  var path:String; // relative to the mod root
  var text:String;
  var saved:String;
  var undo:Array<{text:String, caret:Int}>;
  var redo:Array<{text:String, caret:Int}>;
  var caret:Int;
  var scroll:Int;
}

/**
 * Golden Studio — Script Editor for one mod (opened from the Mod Manager with S).
 *
 * Left: the mod's files (scripts, data, text). Top: open tabs (`*` = unsaved). Centre: editor with
 * line numbers, syntax highlighting (Haxe/HScript, Lua, JSON, XML), bracket matching, auto-indent,
 * Tab = 2 spaces. Ctrl+S save (previous version kept in mods/.trash/backups/), Ctrl+Z / Ctrl+Y undo /
 * redo, Ctrl+F find (Enter = next), Ctrl+N new file (with templates), Ctrl+W close tab,
 * Ctrl+Tab next tab, Ctrl+R save all + reload mods, Esc back to the Mod Manager.
 * Saving validates: JSON and XML are parsed; Lua is compiled (syntax only); HScript is not validated
 * here (Polymod reports script errors when the mod reloads — see the F8 console).
 */
class ScriptEditorState extends MusicBeatState
{
  static final EDITABLE:Array<String> = ['hx', 'hxc', 'lua', 'json', 'xml', 'txt', 'md', 'frag', 'vert', 'csv'];
  static inline var MAX_HIGHLIGHT_CHARS:Int = 60000;
  static inline var TREE_W:Int = 300;
  static inline var TOP:Int = 70;
  static inline var LINE_H:Float = 16.6;

  public var modDir(default, null):String;

  var root:String;
  var files:Array<String> = [];
  var treeText:FlxText;
  var treeSel:Int = 0;
  var treeScroll:Int = 0;
  var docs:Array<OpenDoc> = [];
  var current:Int = -1;
  var tabsText:FlxText;
  var editor:FlxInputText;
  var gutter:FlxText;
  var status:FlxText;
  var findField:FlxInputText;
  var findLabel:FlxText;
  var replaceField:FlxInputText;
  var replaceLabel:FlxText;
  var helpBox:FlxText;
  var helpBg:FlxSprite;
  /** Line (1-based) with a syntax error after the last save, highlighted in red; -1 = none. */
  var errorLine:Int = -1;
  var errorFormat:FlxTextFormat;
  var completion:{prefixStart:Int, list:Array<String>, index:Int, inserted:String} = null;
  var searchHits:Array<{path:String, line:Int, pos:Int, len:Int}> = [];
  var searchIndex:Int = -1;
  var examplesShown:Bool = false;

  /** F2: list the example scripts; a number key creates and opens one. */
  function showExamples():Void
  {
    var lines = [for (i in 0...ScriptHelp.EXAMPLES.length) '${i + 1}  ${ScriptHelp.EXAMPLES[i].title}  ->  ${ScriptHelp.EXAMPLES[i].path}'];
    showHelp('EXAMPLE SCRIPTS (press a number to create one)\n\n' + lines.join('\n') + '\n\nEsc = close');
    examplesShown = true;
    trace('[GOLDEN] Script editor: examples listed');
  }

  function createExample(i:Int):Void
  {
    examplesShown = false;
    showHelp(null);
    var ex = ScriptHelp.EXAMPLES[i];
    #if sys
    var full = Path.join([root, ex.path]);
    if (!FileSystem.exists(full))
    {
      createDirs(Path.directory(full));
      File.saveContent(full, ex.code);
      scanFiles();
    }
    #end
    openFile(ex.path);
    setStatus('Example "${ex.title}" in ${ex.path}: read the comments, change it, Ctrl+S, F9 to try it.', GoldenUI.OK);
    trace('[GOLDEN] Script editor: example ${ex.path} created');
  }
  var highlightDirty:Bool = false;
  var highlightTimer:Float = 0;
  var lastUndoPush:Float = 0;
  var suppressChange:Bool = false;
  var bracketFormat:FlxTextFormat;

  public function new(modDir:String)
  {
    super();
    this.modDir = modDir;
    root = Path.join([golden.modding.GoldenMods.modRoot(), modDir]);
  }

  override function create():Void
  {
    super.create();
    FlxG.mouse.visible = true;
    add(GoldenUI.panel(0, 0, FlxG.width, FlxG.height, 0xFF120E18));
    add(GoldenUI.text(12, 8, 600, 'GOLDEN STUDIO  -  Script Editor  -  $modDir', 20, GoldenUI.GOLD));
    add(GoldenUI.text(12, 34, FlxG.width - 24,
      'F1 help  F2 examples  Ctrl+Space complete  Ctrl+S save  Ctrl+F/H find/replace  Ctrl+Shift+F search all  F9 play',
      12, GoldenUI.MUTED));

    add(GoldenUI.panel(0, TOP - 4, TREE_W, FlxG.height - TOP - 24, 0xFF1A1522));
    treeText = GoldenUI.text(8, TOP, TREE_W - 12, '', 13);
    treeText.wordWrap = false;
    treeText.clipRect = new flixel.math.FlxRect(0, 0, TREE_W - 12, FlxG.height);
    add(treeText);

    tabsText = GoldenUI.text(TREE_W + 8, TOP - 2, FlxG.width - TREE_W - 16, '', 13, GoldenUI.TEXT);
    add(tabsText);

    var ex = TREE_W + 56;
    gutter = new FlxText(TREE_W + 4, TOP + 22, 48, '', 14);
    gutter.setFormat(Paths.font('vcr.ttf'), 14, 0xFF6F7A96, RIGHT);
    add(gutter);
    editor = new FlxInputText(ex, TOP + 22, FlxG.width - ex - 10, '', 14, 0xFFE6E0D0, 0xFF0E0B14);
    editor.font = Paths.font('vcr.ttf');
    editor.multiline = true;
    editor.wordWrap = false;
    editor.fieldHeight = FlxG.height - TOP - 22 - 30 - OUTPUT_H;
    editor.fieldBorderThickness = 0;
    editor.caretColor = GoldenUI.GOLD;
    editor.onTextChange.add(onEdited);
    editor.onScrollChange.add((_, _) -> updateGutter());
    add(editor);

    // Output / problems panel under the code
    add(GoldenUI.panel(TREE_W, FlxG.height - 26 - OUTPUT_H, FlxG.width - TREE_W, OUTPUT_H, 0xFF17121F));
    add(GoldenUI.text(TREE_W + 8, FlxG.height - 24 - OUTPUT_H, 300, 'OUTPUT / PROBLEMS', 12, GoldenUI.GOLD));
    outputText = GoldenUI.text(TREE_W + 8, FlxG.height - 8 - OUTPUT_H, FlxG.width - TREE_W - 16, '', 12, GoldenUI.TEXT);
    add(outputText);
    status = GoldenUI.text(8, FlxG.height - 22, FlxG.width - 16, '', 13, GoldenUI.MUTED);
    add(status);
    findLabel = GoldenUI.text(FlxG.width - 330, 8, 50, 'Find:', 14, GoldenUI.MUTED);
    findField = new FlxInputText(FlxG.width - 280, 6, 270, '', 14, FlxColor.WHITE, 0xFF2C2436);
    findField.font = Paths.font('vcr.ttf');
    findLabel.visible = findField.visible = false;
    add(findLabel);
    add(findField);
    replaceLabel = GoldenUI.text(FlxG.width - 330, 32, 70, 'Replace:', 14, GoldenUI.MUTED);
    replaceField = new FlxInputText(FlxG.width - 260, 30, 250, '', 14, FlxColor.WHITE, 0xFF2C2436);
    replaceField.font = Paths.font('vcr.ttf');
    replaceLabel.visible = replaceField.visible = false;
    add(replaceLabel);
    add(replaceField);
    helpBg = new FlxSprite(FlxG.width - 470, FlxG.height - 30 - OUTPUT_H - 186).makeGraphic(460, 180, 0xEE1E1828);
    helpBox = GoldenUI.text(FlxG.width - 460, FlxG.height - 22 - OUTPUT_H - 186, 440, '', 13, GoldenUI.TEXT);
    helpBg.visible = helpBox.visible = false;
    add(helpBg);
    add(helpBox);
    errorFormat = new FlxTextFormat(0xFFFF4D5E, true); // the error line is drawn in bold red
    bracketFormat = new FlxTextFormat(0xFF000000, false, false, 0xFFFFC83D);

    scanFiles();
    trace('[GOLDEN] Script editor opened for "$modDir" (${files.length} files)');
    #if FEATURE_LUA
    var errs = golden.lua.GoldenLua.errors;
    if (errs.length > 0)
    {
      for (e in errs.slice(-3))
        output('! Lua (last run): $e');
      trace('[GOLDEN] Script editor: ${errs.length} Lua error(s) from the last run shown');
    }
    else output('Ready. F1 help, F2 examples, Ctrl+S saves and checks for errors, F9 plays.');
    #else
    output('Ready. F1 help, F2 examples, Ctrl+S saves and checks for errors, F9 plays.');
    #end
    var sess = GoldenStudio.session;
    if (sess != null && sess.modDir == modDir && sess.docs.length > 0)
    {
      // Back from Play-in-Editor: restore tabs, carets and text exactly.
      docs = sess.docs;
      GoldenStudio.session = null;
      switchTo(Std.int(Math.max(0, Math.min(sess.current, docs.length - 1))));
      trace('[GOLDEN] Play-in-Editor: Studio session restored (${docs.length} tab(s))');
      setStatus(sess.songId != '' ? 'Back from Play-in-Editor ("${sess.songId}"). Session restored.' : 'Editor state restored after reload.', GoldenUI.OK);
    }
    else if (files.length > 0) openFile(files[0]);
    else
      setStatus('This mod has no editable files yet. Ctrl+N creates one.', GoldenUI.MUTED);
    GoldenStudio.session = null;
    redrawTree();
  }

  static inline var OUTPUT_H:Int = 92;

  var outputText:FlxText;
  var outputLines:Array<String> = [];

  function setStatus(msg:String, color:FlxColor):Void
  {
    status.text = msg;
    status.color = color;
    output((color == GoldenUI.BAD || color == GoldenUI.WARN ? '! ' : '') + msg);
  }

  /** Add a line to the Output / Problems panel (latest at the bottom). */
  function output(line:String):Void
  {
    if (outputText == null) return;
    if (outputLines.length > 0 && outputLines[outputLines.length - 1] == line) return;
    outputLines.push(line);
    while (outputLines.length > 5)
      outputLines.shift();
    outputText.text = outputLines.join('\n');
  }

  // --- files ----------------------------------------------------------------------------------

  function scanFiles():Void
  {
    files = [];
    #if sys
    function walk(rel:String)
    {
      var full = rel == '' ? root : Path.join([root, rel]);
      if (!FileSystem.exists(full)) return;
      var names = FileSystem.readDirectory(full);
      names.sort((a, b) -> Reflect.compare(a.toLowerCase(), b.toLowerCase()));
      for (n in names)
      {
        if (n.startsWith('.')) continue;
        var r = rel == '' ? n : '$rel/$n';
        if (FileSystem.isDirectory(Path.join([root, r]))) walk(r);
        else if (EDITABLE.contains(Path.extension(n).toLowerCase())) files.push(r);
      }
    }
    walk('');
    #end
  }

  function redrawTree():Void
  {
    var visible = Std.int((FlxG.height - TOP - 30) / 16);
    if (treeSel < treeScroll) treeScroll = treeSel;
    if (treeSel >= treeScroll + visible) treeScroll = treeSel - visible + 1;
    var lines = [];
    for (i in treeScroll...Std.int(Math.min(files.length, treeScroll + visible)))
    {
      var f = files[i];
      var open = docIndex(f) >= 0;
      var dirty = open && docs[docIndex(f)].text != docs[docIndex(f)].saved;
      lines.push((i == treeSel ? '> ' : '  ') + f + (dirty ? ' *' : '') + (open && !dirty ? ' o' : ''));
    }
    treeText.text = lines.join('\n');
  }

  function docIndex(path:String):Int
  {
    for (i in 0...docs.length)
      if (docs[i].path == path) return i;
    return -1;
  }

  function openFile(rel:String):Void
  {
    var i = docIndex(rel);
    if (i < 0)
    {
      var text = '';
      #if sys
      try
      {
        text = File.getContent(Path.join([root, rel]));
      }
      catch (e:Dynamic)
      {
        setStatus('Could not open $rel: $e', GoldenUI.BAD);
        UISound.play(Error);
        return;
      }
      #end
      text = text.replace('\r\n', '\n').replace('\t', '  ');
      docs.push({path: rel, text: text, saved: text, undo: [], redo: [], caret: 0, scroll: 1});
      i = docs.length - 1;
    }
    switchTo(i);
  }

  function switchTo(i:Int):Void
  {
    storeCurrent();
    current = i;
    var d = docs[i];
    suppressChange = true;
    editor.text = d.text;
    suppressChange = false;
    editor.caretIndex = Std.int(Math.min(d.caret, d.text.length));
    editor.scrollV = d.scroll;
    editor.startFocus();
    highlightNow();
    updateGutter();
    redrawTabs();
    redrawTree();
    setStatus('${d.path}  (${SyntaxHighlighter.languageFor(d.path)})', GoldenUI.MUTED);
  }

  function storeCurrent():Void
  {
    if (current < 0 || current >= docs.length) return;
    docs[current].caret = editor.caretIndex;
    docs[current].scroll = editor.scrollV;
    docs[current].text = editor.text;
  }

  function redrawTabs():Void
  {
    tabsText.text = [
      for (i in 0...docs.length)
        (i == current ? '[' : ' ') + Path.withoutDirectory(docs[i].path) + (docs[i].text != docs[i].saved ? '*' : '') + (i == current ? ']' : ' ')
    ].join(' ');
  }

  // --- editing --------------------------------------------------------------------------------

  function onEdited(text:String, change:FlxInputTextChange):Void
  {
    if (suppressChange || current < 0) return;
    var d = docs[current];
    var now = haxe.Timer.stamp();
    // Coalesce typing into undo steps of ~0.6 s; any pause starts a new step.
    if (now - lastUndoPush > 0.6 || d.undo.length == 0)
    {
      d.undo.push({text: d.text, caret: d.caret});
      if (d.undo.length > 200) d.undo.shift();
      d.redo = [];
    }
    lastUndoPush = now;
    // Auto-indent: a newline copies the previous line's indentation.
    if (change == INPUT_ACTION && editor.caretIndex > 0 && text.charAt(editor.caretIndex - 1) == '\n')
    {
      var prevStart = text.lastIndexOf('\n', editor.caretIndex - 2) + 1;
      var indent = '';
      while (prevStart + indent.length < text.length && text.charAt(prevStart + indent.length) == ' ')
        indent += ' ';
      if (indent.length > 0)
      {
        suppressChange = true;
        editor.replaceSelectedText(indent);
        suppressChange = false;
        text = editor.text;
      }
    }
    d.text = text;
    d.caret = editor.caretIndex;
    highlightDirty = true;
    highlightTimer = 0.15; // debounce: re-highlight after a short pause
    updateGutter();
    redrawTabs();
  }

  function applyUndo(redo:Bool):Void
  {
    if (current < 0) return;
    var d = docs[current];
    var from = redo ? d.redo : d.undo;
    var to = redo ? d.undo : d.redo;
    if (from.length == 0)
    {
      UISound.play(Error);
      return;
    }
    to.push({text: editor.text, caret: editor.caretIndex});
    var s = from.pop();
    suppressChange = true;
    editor.text = s.text;
    suppressChange = false;
    editor.caretIndex = Std.int(Math.min(s.caret, s.text.length));
    d.text = s.text;
    lastUndoPush = 0;
    highlightNow();
    updateGutter();
    redrawTabs();
  }

  function highlightNow():Void
  {
    highlightDirty = false;
    editor.clearFormats();
    if (current < 0) return;
    var t = editor.text;
    if (t.length > MAX_HIGHLIGHT_CHARS) return; // very large files: plain text keeps typing fast
    for (s in SyntaxHighlighter.highlight(t, SyntaxHighlighter.languageFor(docs[current].path)))
      editor.addFormat(new FlxTextFormat(s.color), s.start, s.end);
    if (errorLine > 0)
    {
      var lines = t.split('\n');
      if (errorLine <= lines.length)
      {
        var start = 0;
        for (i in 0...errorLine - 1)
          start += lines[i].length + 1;
        editor.addFormat(errorFormat, start, start + Std.int(Math.max(1, lines[errorLine - 1].length)));
      }
    }
    var caret = editor.caretIndex;
    for (p in [caret, caret - 1])
    {
      var m = SyntaxHighlighter.matchBracket(t, p);
      if (m >= 0)
      {
        editor.addFormat(bracketFormat, p, p + 1);
        editor.addFormat(bracketFormat, m, m + 1);
        break;
      }
    }
  }

  function updateGutter():Void
  {
    var first = editor.scrollV;
    var lines = editor.text.split('\n').length;
    var visible = Std.int(editor.fieldHeight / LINE_H) + 1;
    gutter.text = [for (l in first...Std.int(Math.min(lines, first + visible - 1) + 1)) Std.string(l)].join('\n');
    if (current >= 0)
    {
      var before = editor.text.substr(0, editor.caretIndex);
      var line = before.split('\n').length;
      var col = editor.caretIndex - before.lastIndexOf('\n');
      var d = docs[current];
      status.text = '${d.path}   Ln $line, Col $col   ${lines} lines   ${SyntaxHighlighter.languageFor(d.path)}' + (d.text != d.saved ? '   UNSAVED' : '');
    }
  }

  // --- commands -------------------------------------------------------------------------------

  /** Validate and save the current document. Returns false if it was not saved. */
  function saveCurrent():Bool
  {
    if (current < 0) return false;
    storeCurrent();
    var d = docs[current];
    var problem = validate(d.path, d.text);
    #if sys
    var full = Path.join([root, d.path]);
    try
    {
      if (FileSystem.exists(full))
      {
        var backupDir = Path.join([golden.modding.GoldenMods.modRoot(), golden.modding.ModOps.TRASH_DIR, 'backups', modDir, Path.directory(d.path)]);
        createDirs(backupDir);
        File.copy(full, Path.join([backupDir, Path.withoutDirectory(d.path) + '.' + DateTools.format(Date.now(), '%Y%m%d-%H%M%S') + '.bak']));
      }
      createDirs(Path.directory(full));
      File.saveContent(full, d.text);
    }
    catch (e:Dynamic)
    {
      setStatus('Save failed: $e', GoldenUI.BAD);
      UISound.play(Error);
      trace('[GOLDEN] Script editor: save failed for ${d.path}: $e');
      return false;
    }
    #end
    d.saved = d.text;
    redrawTabs();
    redrawTree();
    errorLine = problem != null ? problemLine(problem) : -1;
    highlightDirty = true;
    if (problem != null)
    {
      setStatus('Saved ${d.path}, but: $problem' + (errorLine > 0 ? '  (line $errorLine is marked in red)' : ''), GoldenUI.WARN);
      trace('[GOLDEN] Script editor: saved ${d.path} with problem: $problem');
      UISound.play(Error);
    }
    else
    {
      setStatus('Saved ${d.path} (no syntax errors)', GoldenUI.OK);
      trace('[GOLDEN] Script editor: saved ${d.path} (valid)');
      UISound.play(Select);
    }
    return true;
  }

  public static function validate(path:String, text:String):Null<String>
  {
    switch (SyntaxHighlighter.languageFor(path))
    {
      case 'json':
        try
          haxe.Json.parse(text)
        catch (e:Dynamic)
          return 'invalid JSON: $e';
      case 'xml':
        try
          Xml.parse(text)
        catch (e:Dynamic)
          return 'invalid XML: $e';
      case 'lua':
        #if FEATURE_LUA
        return golden.lua.LuaScript.checkSyntax(text, path);
        #end
      case 'haxe':
        // the same HScript parser Polymod uses to load .hxc scripts
        try
        {
          var p = new polymod.hscript._internal.Parser();
          p.allowTypes = true;
          p.allowMetadata = true;
          p.allowJSON = true;
          if (path.toLowerCase().endsWith('.hxc')) p.parseModule(text, path) else p.parseString(text, path);
        }
        catch (e:polymod.hscript._internal.Expr.Error)
        {
          return 'line ${e.line}: ${e.toString()}';
        }
        catch (e:Dynamic)
        {
          return 'syntax error: $e';
        }
      default:
    }
    return null;
  }

  /** Line number in a validation message ("line 12: ..." or Lua's "file:12: ..."). */
  static function problemLine(problem:String):Int
  {
    var r = ~/line (\d+)/;
    if (r.match(problem)) return Std.parseInt(r.matched(1));
    var r2 = ~/:(\d+):/;
    if (r2.match(problem)) return Std.parseInt(r2.matched(1));
    return -1;
  }

  /** 0-5 when a digit key 1-6 was just pressed, else -1. */
  function exampleKey():Int
  {
    var keys:Array<FlxKey> = [FlxKey.ONE, FlxKey.TWO, FlxKey.THREE, FlxKey.FOUR, FlxKey.FIVE, FlxKey.SIX];
    for (i in 0...keys.length)
      if (FlxG.keys.anyJustPressed([keys[i]])) return i;
    return -1;
  }

  function applyUndoIfDigit():Void
  {
    // the editor may have received the digit typed to pick an example: take it back out
    var c = editor.caretIndex;
    if (c > 0 && ~/[1-6]/.match(editor.text.charAt(c - 1)))
    {
      editor.setSelection(c - 1, c);
      editor.replaceSelectedText('');
      storeCurrent();
    }
  }

  function showHelp(text:Null<String>):Void
  {
    helpBg.visible = helpBox.visible = text != null;
    if (text != null) helpBox.text = text;
  }

  function wordAt(pos:Int):{start:Int, end:Int, word:String}
  {
    var t = editor.text;
    var a = pos, b = pos;
    var isW = (c:String) -> ~/[A-Za-z0-9_]/.match(c);
    while (a > 0 && isW(t.charAt(a - 1)))
      a--;
    while (b < t.length && isW(t.charAt(b)))
      b++;
    return {start: a, end: b, word: t.substring(a, b)};
  }

  /** F1: explain the function under the cursor. */
  function helpAtCaret():Void
  {
    if (current < 0) return;
    var w = wordAt(editor.caretIndex).word;
    var e = ScriptHelp.find(w, ScriptHelp.langOf(docs[current].path));
    if (e == null)
    {
      showHelp('No help for "$w".\nLua functions: ' + [for (x in ScriptHelp.ENTRIES) if (x.lang == 'lua' && !x.name.startsWith('on')) x.name].join(', ')
        + '\nCallbacks: ' + [for (x in ScriptHelp.ENTRIES) if (x.lang == 'lua' && x.name.startsWith('on')) x.name].join(', '));
      trace('[GOLDEN] Script editor: no help for "$w"');
      return;
    }
    showHelp('${e.sig}\n\n${e.help}' + (e.example != null ? '\n\nExample:\n${e.example}' : ''));
    trace('[GOLDEN] Script editor: help for "${e.name}"');
  }

  /** Ctrl+Space: complete the word before the cursor (press again for the next suggestion). */
  function complete():Void
  {
    if (current < 0) return;
    var lang = ScriptHelp.langOf(docs[current].path);
    if (completion != null && editor.caretIndex == completion.prefixStart + completion.inserted.length
      && editor.text.substr(completion.prefixStart, completion.inserted.length) == completion.inserted)
    {
      completion.index = (completion.index + 1) % completion.list.length;
    }
    else
    {
      var w = wordAt(editor.caretIndex);
      var prefix = editor.text.substring(w.start, editor.caretIndex);
      var list = ScriptHelp.complete(prefix, lang);
      if (list.length == 0)
      {
        setStatus(prefix == '' ? 'Type the start of a word, then Ctrl+Space.' : 'No suggestions for "$prefix".', GoldenUI.MUTED);
        return;
      }
      completion = {prefixStart: w.start, list: list, index: 0, inserted: prefix};
    }
    var word = completion.list[completion.index];
    editor.setSelection(completion.prefixStart, completion.prefixStart + completion.inserted.length);
    editor.replaceSelectedText(word);
    completion.inserted = word;
    var e = ScriptHelp.find(word, lang);
    setStatus('${completion.index + 1}/${completion.list.length}: ' + (e != null ? '${e.sig} - ${e.help}' : word) + '   (Ctrl+Space = next)', GoldenUI.TEXT);
    trace('[GOLDEN] Script editor: completed "$word"');
    storeCurrent();
    highlightDirty = true;
  }

  /** Replace the next match of the Find text (or all of them). */
  function replaceText(all:Bool):Void
  {
    var q = findField.text, r = replaceField.text;
    if (q == '' || current < 0) return;
    var t = editor.text;
    if (all)
    {
      var n = t.split(q).length - 1;
      if (n == 0)
      {
        setStatus('"$q" not found', GoldenUI.WARN);
        return;
      }
      editor.text = t.split(q).join(r);
      storeCurrent();
      onEdited(editor.text, 'replace');
      highlightDirty = true;
      setStatus('Replaced $n x "$q"', GoldenUI.OK);
      trace('[GOLDEN] Script editor: replaced $n occurrence(s)');
      return;
    }
    var selected = t.substring(editor.selectionBeginIndex, editor.selectionEndIndex);
    if (selected == q)
    {
      editor.replaceSelectedText(r);
      storeCurrent();
      highlightDirty = true;
      trace('[GOLDEN] Script editor: replaced 1 occurrence');
    }
    findNext();
  }

  /** Ctrl+Shift+F: find the Find text in every script of the mod. */
  function searchAll():Void
  {
    var q = findField.text;
    if (q == '')
    {
      findLabel.visible = findField.visible = true;
      findField.startFocus();
      setStatus('Type what to search, then Ctrl+Shift+F again.', GoldenUI.MUTED);
      return;
    }
    searchHits = [];
    #if sys
    for (f in files)
    {
      var full = Path.join([root, f]);
      if (!FileSystem.exists(full) || FileSystem.isDirectory(full)) continue;
      var lang = SyntaxHighlighter.languageFor(f);
      if (lang != 'lua' && lang != 'haxe' && lang != 'json' && lang != 'xml') continue;
      var text = File.getContent(full).replace('\r\n', '\n');
      var lines = text.split('\n');
      var pos = 0;
      for (i in 0...lines.length)
      {
        var k = lines[i].indexOf(q);
        if (k >= 0) searchHits.push({path: f, line: i + 1, pos: pos + k, len: q.length});
        pos += lines[i].length + 1;
      }
    }
    #end
    searchIndex = -1;
    var shown = [for (h in searchHits.slice(0, 9)) '${h.path}:${h.line}'];
    showHelp('Search "$q": ${searchHits.length} result(s) in the mod\n' + shown.join('\n') + (searchHits.length > 9 ? '\n...' : '') + '\n\nF4 = go to the next result');
    trace('[GOLDEN] Script editor: search "$q" found ${searchHits.length} result(s)');
  }

  function nextSearchHit():Void
  {
    if (searchHits.length == 0) return;
    searchIndex = (searchIndex + 1) % searchHits.length;
    var h = searchHits[searchIndex];
    openFile(h.path);
    editor.startFocus();
    editor.setSelection(h.pos, h.pos + h.len);
    editor.scrollV = Std.int(Math.max(1, h.line - 5));
    updateGutter();
    setStatus('Result ${searchIndex + 1}/${searchHits.length}: ${h.path} line ${h.line}', GoldenUI.TEXT);
    trace('[GOLDEN] Script editor: result ${searchIndex + 1} at ${h.path}:${h.line}');
  }

  #if sys
  static function createDirs(dir:String):Void
  {
    if (dir == '' || FileSystem.exists(dir)) return;
    createDirs(Path.directory(dir));
    FileSystem.createDirectory(dir);
  }
  #end

  function anyDirty():Bool
  {
    storeCurrent();
    for (d in docs)
      if (d.text != d.saved) return true;
    return false;
  }

  function closeCurrent():Void
  {
    if (current < 0) return;
    var close = function()
    {
      docs.splice(current, 1);
      current = -1;
      if (docs.length > 0) switchTo(0);
      else
      {
        suppressChange = true;
        editor.text = '';
        suppressChange = false;
        redrawTabs();
        redrawTree();
        updateGutter();
      }
    };
    storeCurrent();
    var d = docs[current];
    if (d.text != d.saved) openSubState(new GoldenConfirmSubState('Close ${d.path} without saving?', close));
    else
      close();
  }

  function newFile():Void
  {
    editor.endFocus();
    openSubState(new GoldenPromptSubState('New file (path inside the mod), e.g. scripts/lua/myscript.lua', 'scripts/lua/new-script.lua', function(rel:String)
    {
      rel = rel.trim().replace('\\', '/');
      if (rel == '' || rel.indexOf('..') >= 0 || rel.startsWith('/') || !EDITABLE.contains(Path.extension(rel).toLowerCase()))
      {
        setStatus('Invalid file name "$rel" (allowed: ${EDITABLE.join(', ')})', GoldenUI.BAD);
        UISound.play(Error);
        return;
      }
      #if sys
      var full = Path.join([root, rel]);
      if (FileSystem.exists(full))
      {
        setStatus('$rel already exists; opened it.', GoldenUI.WARN);
      }
      else
      {
        try
        {
          createDirs(Path.directory(full));
          File.saveContent(full, templateFor(rel));
        }
        catch (e:Dynamic)
        {
          setStatus('Could not create $rel: $e', GoldenUI.BAD);
          return;
        }
        trace('[GOLDEN] Script editor: created $rel');
      }
      #end
      scanFiles();
      treeSel = Std.int(Math.max(0, files.indexOf(rel)));
      openFile(rel);
    }));
  }

  static function templateFor(rel:String):String
  {
    return switch (SyntaxHighlighter.languageFor(rel))
    {
      case 'lua': '-- Golden Engine Lua script. Callbacks: onCreate, onSongStart, onBeatHit(beat), onStepHit(step),\n'
        + '-- onUpdate(elapsed), onNoteHit(direction, isPlayer, kind), onNoteMiss(direction), onEvent(name, value), onSongEnd.\n\n'
        + 'function onCreate()\n  print("loaded " .. tostring(getSongName()))\nend\n\nfunction onBeatHit(beat)\nend\n';
      case 'haxe': 'import funkin.modding.module.Module;\nimport funkin.modding.events.ScriptEvent;\n\n'
        + 'class ' + ~/[^A-Za-z0-9]/g.replace(Path.withoutExtension(Path.withoutDirectory(rel)), '') + ' extends Module\n{\n'
        + '  public function new()\n  {\n    super("' + Path.withoutExtension(Path.withoutDirectory(rel)) + '");\n  }\n\n'
        + '  override function onBeatHit(event:SongTimeScriptEvent):Void\n  {\n    super.onBeatHit(event);\n  }\n}\n';
      case 'json': '{\n}\n';
      case 'xml': '<?xml version="1.0" encoding="utf-8"?>\n';
      default: '';
    }
  }

  function findNext():Void
  {
    var q = findField.text;
    if (q == '' || current < 0) return;
    var t = editor.text;
    var from = editor.selectionEndIndex;
    var i = t.indexOf(q, from);
    if (i < 0) i = t.indexOf(q); // wrap
    if (i < 0)
    {
      setStatus('"$q" not found', GoldenUI.WARN);
      UISound.play(Error);
      return;
    }
    editor.startFocus();
    editor.setSelection(i, i + q.length);
    editor.scrollV = Std.int(Math.max(1, t.substr(0, i).split('\n').length - 5));
    updateGutter();
    setStatus('Found "$q" at line ${t.substr(0, i).split('\n').length}', GoldenUI.TEXT);
  }

  function reloadMods():Void
  {
    for (i in 0...docs.length)
      if (docs[i].text != docs[i].saved)
      {
        switchTo(i);
        if (!saveCurrent()) return;
      }
    trace('[GOLDEN] Script editor: reloading mods');
    PolymodHandler.forceReloadAssets();
    var errs = golden.modding.GoldenMods.loadErrors.length;
    setStatus('Mods reloaded' + (errs > 0 ? ' with $errs problem(s) (see F8 console)' : ' - scripts are live for the next song/menu'), errs > 0 ? GoldenUI.WARN : GoldenUI.OK);
  }

  /** F9: save everything, reload mods, and play a song; F9 again during the song returns here. */
  function play():Void
  {
    storeCurrent();
    var guess = GoldenStudio.lastSong;
    if (current >= 0)
    {
      var r = ~/^data\/songs\/([^\/]+)\//;
      if (r.match(docs[current].path)) guess = r.matched(1);
    }
    editor.endFocus();
    openSubState(new GoldenPromptSubState('Play-in-Editor: song id and difficulty (practice mode, F9 returns here)', '$guess ${GoldenStudio.lastDifficulty}', function(v:String)
    {
      var parts = v.trim().split(' ').filter(p -> p != '');
      if (parts.length == 0) return;
      var songId = parts[0], diff = parts.length > 1 ? parts[1] : 'normal';
      for (i in 0...docs.length)
        if (docs[i].text != docs[i].saved)
        {
          switchTo(i);
          if (!saveCurrent()) return;
        }
      PolymodHandler.forceReloadAssets();
      storeCurrent();
      GoldenStudio.session = {modDir: modDir, docs: docs, current: current, songId: songId, difficulty: diff};
      var err = GoldenStudio.playSong(songId, diff);
      if (err != null)
      {
        GoldenStudio.session = null;
        setStatus(err, GoldenUI.BAD);
        UISound.play(Error);
        trace('[GOLDEN] Play-in-Editor: $err');
      }
    }));
  }

  /** True when this state is being left on purpose (Esc), so destroy() must not keep a session. */
  var leaving:Bool = false;
  var leavingDone:Bool = false;

  override function destroy():Void
  {
    // If the state is torn down for another reason (upstream F5 asset reload resets the state, or
    // Play-in-Editor), keep the open tabs and unsaved text so the next editor instance restores them.
    if (!leaving && !leavingDone && GoldenStudio.session == null && docs.length > 0)
    {
      storeCurrent();
      GoldenStudio.session = {modDir: modDir, docs: docs, current: current, songId: '', difficulty: ''};
    }
    super.destroy();
  }

  function leave():Void
  {
    var go = function()
    {
      leaving = true; // the switch happens in update() once Esc/Enter is released (shared FNF controls)
    };
    if (anyDirty())
    {
      editor.endFocus();
      openSubState(new GoldenConfirmSubState('You have unsaved changes. Leave without saving?', go));
    }
    else
      go();
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving)
    {
      for (_ in [controls.BACK_P, controls.ACCEPT_P]) {}
      if (!golden.ui.GoldenSubState.anyInputHeld() && subState == null)
      {
        leaving = false;
        leavingDone = true;
        FlxG.switchState(() -> new golden.ui.ModManagerState());
      }
      return;
    }
    if (subState != null) return;
    var ctrl = FlxG.keys.pressed.CONTROL;

    if (highlightDirty)
    {
      highlightTimer -= elapsed;
      if (highlightTimer <= 0) highlightNow();
    }

    if (FlxG.keys.justPressed.F9) play();
    else if (FlxG.keys.justPressed.F1) helpAtCaret();
    else if (FlxG.keys.justPressed.F2) showExamples();
    else if (examplesShown && helpBox.visible && exampleKey() >= 0)
    {
      var k = exampleKey();
      // the digit may also have gone into the text: remove it
      if (editor.hasFocus) applyUndoIfDigit();
      createExample(k);
    }
    else if (FlxG.keys.justPressed.F4) nextSearchHit();
    else if (ctrl && FlxG.keys.pressed.SHIFT && FlxG.keys.justPressed.F) searchAll();
    else if (ctrl && FlxG.keys.justPressed.SPACE) complete();
    else if (ctrl && FlxG.keys.justPressed.H)
    {
      findLabel.visible = findField.visible = replaceLabel.visible = replaceField.visible = true;
      (findField.text == '' ? findField : replaceField).startFocus();
    }
    else if (replaceField.hasFocus && FlxG.keys.justPressed.ENTER) replaceText(FlxG.keys.pressed.SHIFT);
    else if (ctrl && FlxG.keys.justPressed.S) saveCurrent();
    else if (ctrl && FlxG.keys.justPressed.Z) applyUndo(false);
    else if (ctrl && FlxG.keys.justPressed.Y) applyUndo(true);
    else if (ctrl && FlxG.keys.justPressed.N) newFile();
    else if (ctrl && FlxG.keys.justPressed.W) closeCurrent();
    else if (ctrl && FlxG.keys.justPressed.R) reloadMods();
    else if (ctrl && FlxG.keys.justPressed.TAB && docs.length > 1) switchTo((current + 1) % docs.length);
    else if (ctrl && FlxG.keys.justPressed.F)
    {
      findLabel.visible = findField.visible = true;
      findField.startFocus();
      findField.setSelection(0, findField.text.length);
    }
    else if (findField.hasFocus && FlxG.keys.justPressed.ENTER) findNext();
    else if (helpBox.visible && FlxG.keys.justPressed.ESCAPE)
    {
      showHelp(null);
      examplesShown = false;
    }
    else if ((findField.hasFocus || replaceField.hasFocus) && FlxG.keys.justPressed.ESCAPE)
    {
      findLabel.visible = findField.visible = replaceLabel.visible = replaceField.visible = false;
      replaceField.endFocus();
      findField.endFocus();
      editor.startFocus();
    }
    else if (editor.hasFocus && FlxG.keys.justPressed.TAB && !ctrl)
    {
      editor.replaceSelectedText('  ');
    }
    else if (FlxG.keys.justPressed.ESCAPE) leave();
    else if (!editor.hasFocus && !findField.hasFocus && !replaceField.hasFocus)
    {
      // File list navigation when the editor does not have focus (click the list, or Esc focus).
      if (controls.UI_UP_P && files.length > 0)
      {
        treeSel = (treeSel - 1 + files.length) % files.length;
        redrawTree();
      }
      if (controls.UI_DOWN_P && files.length > 0)
      {
        treeSel = (treeSel + 1) % files.length;
        redrawTree();
      }
      if (FlxG.keys.justPressed.ENTER && files.length > 0) openFile(files[treeSel]);
    }

    // Mouse: click a file in the list.
    if (FlxG.mouse.justReleased && FlxG.mouse.screenX < TREE_W && FlxG.mouse.screenY > TOP)
    {
      var idx = treeScroll + Std.int((FlxG.mouse.screenY - TOP) / 16);
      if (idx >= 0 && idx < files.length)
      {
        treeSel = idx;
        openFile(files[idx]);
      }
    }
    if (editor.hasFocus && (FlxG.keys.justPressed.ANY || FlxG.mouse.justReleased)) updateGutter();
  }
}
