package funkin.ui.debug.charting.dialogs;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.handlers.GoldenCharterHandler;
import golden.charting.ChartStyle;
import golden.charting.MidiFile;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.data.ArrayDataSource;

/**
 * Golden Engine (new file): "Generate Chart from MIDI" — the Golden Charter dialog.
 *
 * Track roles (Melody = both characters, call and response by phrase; Player; Opponent; Skip), which
 * difficulties to make (Easy, Normal, Hard, Expert), holds, chords, camera focus events, who sings first,
 * offset, seed and tempo. The preview shows the musical analysis and the note counts per difficulty before
 * anything changes. "Raw import..." opens the old note-for-note MIDI import.
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
class GoldenChartGenerateDialog extends Dialog
{
  var editor:ChartEditorState;
  var midi:MidiFile;
  var fileName:String;
  var roles:Array<DropDown> = [];
  var diffBoxes:Array<CheckBox> = [];
  var holds:CheckBox;
  var chords:CheckBox;
  var cameraBox:CheckBox;
  var tempo:CheckBox;
  var firstSide:DropDown;
  var offsetBox:NumberStepper;
  var seed:NumberStepper;
  var preview:Label;

  static final ROLE_VALUES = ['skip', 'melody', 'player', 'opponent'];
  static final ROLE_TEXT = ['Skip', 'Melody (both, call & response)', 'Player only', 'Opponent only'];

  public static function open(editor:ChartEditorState, midi:MidiFile, fileName:String, ?settings:CharterSettings):GoldenChartGenerateDialog
  {
    var d = new GoldenChartGenerateDialog(editor, midi, fileName, settings ?? GoldenCharterHandler.defaultSettings(midi));
    d.zIndex = 1000;
    editor.isHaxeUIDialogOpen = true;
    d.showDialog(true);
    return d;
  }

  static function label(text:String, ?w:Int):Label
  {
    var l = new Label();
    l.text = text;
    if (w != null) l.width = w;
    l.verticalAlign = 'center';
    return l;
  }

  static function check(text:String, on:Bool, fn:Void->Void):CheckBox
  {
    var c = new CheckBox();
    c.text = text;
    c.selected = on;
    c.onChange = _ -> fn();
    return c;
  }

  function new(editor:ChartEditorState, midi:MidiFile, fileName:String, s:CharterSettings)
  {
    super();
    this.editor = editor;
    this.midi = midi;
    this.fileName = fileName;
    title = 'Generate Chart from MIDI: $fileName';
    width = 800;
    destroyOnClose = true;
    closable = true;
    onDialogClosed = _ -> editor.isHaxeUIDialogOpen = false;

    var root = new VBox();
    root.percentWidth = 100;
    var style = GoldenCharterHandler.profile();
    var bpms = [for (t in midi.tempos) Math.round(MidiFile.bpmOf(t.microsPerQuarter) * 100) / 100];
    var intro = label('Golden Charter: builds FNF charts from the music (rhythm, phrases, intensity, repeats), in the style it learned from '
      + '${style.source} of FNF charts. Not a note-for-note copy of the MIDI.\nTempo: ${bpms.join(", ")} BPM. Variation "${editor.selectedVariation}": '
      + 'generated difficulties replace their notes (Ctrl+Z undoes everything). MIDI has no audio: load the song audio separately.');
    intro.percentWidth = 100; // wrap inside the dialog
    root.addComponent(intro);

    var scroll = new ScrollView();
    scroll.percentWidth = 100;
    scroll.height = 170;
    var list = new VBox();
    list.width = 740;
    for (i in 0...midi.tracks.length)
    {
      var t = midi.tracks[i];
      var row = new HBox();
      row.width = 730;
      var drums = Lambda.count(t.notes, n -> n.channel == 9);
      row.addComponent(label('${i + 1}. ${t.name} — ' + (t.notes.length > 0 ? '${t.notes.length} notes${drums > t.notes.length / 2 ? " (drums)" : ""}' : 'no notes'),
        380));
      var dd = new DropDown();
      dd.width = 300;
      dd.dataSource = ArrayDataSource.fromArray([for (x in ROLE_TEXT) {text: x}]);
      dd.selectedIndex = Std.int(Math.max(0, ROLE_VALUES.indexOf(i < s.targets.length ? s.targets[i] : 'skip')));
      dd.disabled = t.notes.length == 0;
      dd.onChange = _ -> updatePreview();
      roles.push(dd);
      row.addComponent(dd);
      list.addComponent(row);
    }
    scroll.addComponent(list);
    root.addComponent(scroll);

    var diffs = new HBox();
    diffs.addComponent(label('Difficulties:'));
    for (d in ChartStyle.TIERS)
    {
      var c = check(d.charAt(0).toUpperCase() + d.substr(1), s.difficulties.contains(d), updatePreview);
      diffBoxes.push(c);
      diffs.addComponent(c);
    }
    root.addComponent(diffs);

    var opts = new HBox();
    holds = check('Holds', s.holds, updatePreview);
    chords = check('Chords', s.chords, updatePreview);
    cameraBox = check('Camera focus events', s.camera, updatePreview);
    tempo = check('Use MIDI BPM / time signatures', s.tempo, updatePreview);
    for (c in [holds, chords, cameraBox, tempo])
      opts.addComponent(c);
    root.addComponent(opts);

    var opts2 = new HBox();
    opts2.addComponent(label('First phrase:'));
    firstSide = new DropDown();
    firstSide.width = 120;
    firstSide.dataSource = ArrayDataSource.fromArray([{text: 'Opponent'}, {text: 'Player'}]);
    firstSide.selectedIndex = s.opponentFirst ? 0 : 1;
    firstSide.onChange = _ -> updatePreview();
    opts2.addComponent(firstSide);
    opts2.addComponent(label('Offset (ms)'));
    offsetBox = new NumberStepper();
    offsetBox.min = -60000;
    offsetBox.max = 60000;
    offsetBox.step = 1;
    offsetBox.pos = s.offsetMs;
    offsetBox.onChange = _ -> updatePreview();
    opts2.addComponent(offsetBox);
    opts2.addComponent(label('Seed'));
    seed = new NumberStepper();
    seed.min = 1;
    seed.max = 999999;
    seed.step = 1;
    seed.pos = s.seed;
    seed.onChange = _ -> updatePreview();
    opts2.addComponent(seed);
    var reroll = new Button();
    reroll.text = 'New patterns';
    reroll.tooltip = 'Another seed: same rhythm rules, different lane patterns';
    reroll.onClick = _ -> seed.pos = (seed.pos ?? 1) + 1;
    opts2.addComponent(reroll);
    root.addComponent(opts2);

    preview = new Label();
    preview.percentWidth = 100;
    root.addComponent(preview);

    var buttons = new HBox();
    var gen = new Button();
    gen.text = 'Generate';
    gen.onClick = _ -> if (GoldenCharterHandler.apply(editor, midi, fileName, settings())) hideDialog(DialogButton.OK);
    buttons.addComponent(gen);
    var raw = new Button();
    raw.text = 'Raw import...';
    raw.tooltip = 'Old import: every MIDI note becomes a chart note (key mod 4 / pitch bands)';
    raw.onClick = _ ->
    {
      hideDialog(DialogButton.CANCEL);
      GoldenMidiImportDialog.open(editor, midi, fileName);
    };
    buttons.addComponent(raw);
    var cancel = new Button();
    cancel.text = 'Cancel';
    cancel.onClick = _ -> hideDialog(DialogButton.CANCEL);
    buttons.addComponent(cancel);
    root.addComponent(buttons);

    addComponent(root);
    updatePreview();
  }

  function settings():CharterSettings
  {
    return {
      targets: [for (r in roles) ROLE_VALUES[Std.int(Math.max(0, r.selectedIndex))]],
      difficulties: [for (i in 0...ChartStyle.TIERS.length) if (diffBoxes[i].selected) ChartStyle.TIERS[i]],
      holds: holds.selected,
      chords: chords.selected,
      camera: cameraBox.selected,
      opponentFirst: firstSide.selectedIndex != 1,
      offsetMs: offsetBox.pos ?? 0,
      seed: Std.int(seed.pos ?? 1),
      tempo: tempo.selected
    };
  }

  function updatePreview():Void
  {
    if (preview == null || seed == null) return;
    var s = settings();
    var r = GoldenCharterHandler.build(midi, s);
    preview.text = 'Music: ${r.summary}\nCharts: '
      + (s.difficulties.length == 0 ? 'no difficulty chosen' : [
        for (d in s.difficulties)
        {
          var c = r.counts.get(d);
          '$d ${c.notes} notes (${c.holds} holds, ${c.chords} chords)';
        }
      ].join('  |  '))
      + (r.camera != null ? '  |  ${r.camera.length} camera cues' : '');
  }
}
#end
