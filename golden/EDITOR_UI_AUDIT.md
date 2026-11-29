# Golden Engine — editor UI audit (before the Psych Engine restyle)

Written before changing the editor look, so the restyle does not break working editors.

## Editors and what they are built on

| Editor | Class | Base | Shared kit parts used |
|---|---|---|---|
| Character Editor | `golden.editor.CharacterEditorState` | GoldenEditorState | toolbar, Inspector, Browser, toasts, status bar |
| Animation Studio | `golden.editor.anim.AnimationStudioState` | GoldenEditorState | toolbar, Inspector, Browser, own timeline |
| Note Skin Editor | `golden.editor.NoteSkinEditorState` | GoldenEditorState | toolbar, Inspector, Browser |
| Stage Editor | `golden.editor.stage.StageEditorState` | GoldenEditorState | toolbar, Inspector, Browser |
| Event System (+ cutscenes) | `golden.editor.EventSystemState` | GoldenEditorState | toolbar, Inspector, Browser, own timeline, own preview cameras |
| Week Editor | `golden.editor.WeekEditorState` | GoldenEditorState | toolbar, Inspector, Browser |
| Song Editor (metadata) | `golden.editor.SongEditorState` | GoldenEditorState | toolbar, Inspector, Browser |
| Game Over Editor | `golden.editor.GameOverEditorState` | GoldenEditorState | toolbar, Inspector, Browser (thumbnails) |
| Main Menu Editor | `golden.editor.MainMenuEditorState` | GoldenEditorState | toolbar, Inspector, Browser, real menu builder |
| Asset Manager | `golden.editor.AssetManagerState` | GoldenEditorState | toolbar, Inspector, Browser |
| 3D Model Viewer | `golden.editor.ModelViewerState` | GoldenEditorState | toolbar, Inspector |
| Script Editor | `golden.studio.ScriptEditorState` | MusicBeatState | own UI (text editor) |
| Editors hub | `golden.editor.EditorHubState` | MusicBeatState | own cards |
| Chart Editor, Stage Editor (FNF), Offset Editor | FNF's own (HaxeUI) | — | not part of the kit |

The standalone **Cutscene Editor** hub entry was removed: it was only `EventSystemState(true)`. Cutscenes
are made from the Event System's **Cutscene** toolbar button; playback (`GoldenFxModule`) is unchanged.

## Shared components (one change restyles 11 editors)

- `GoldenEditorState` — top bar (title + tool buttons left, Save / Editors / Main Menu / target mod
  right), status bar, world camera (`camWorld`, full window except in the Event System) and UI camera,
  undo/redo snapshots, Esc/leave confirmation, pan/zoom, "ready for input" arming.
- `EditorUI` — colour constants (BG, PANEL, PANEL2, HEADER, ACCENT, TEXT, MUTED, FIELD, SELECT), `text()`
  (VCR font), `rect()`, `mouseOver()`, the UI map log used by every test (`GOLDEN UI id @ x,y,w,h`).
- `EButton` (buttons, toggles), `EField` (text input), `Inspector` (header / text / number -,+ /
  toggle / choice < > / button rows, folding sections, scrolling), `Browser` (search + folders + items,
  thumbnails, drag-out), `Toasts`, `EditorTooltip` (status-bar tooltips).

Direct colour use outside the kit is small (EditorUI constants: ~70 uses; hard-coded panel colours in 7
files), so restyling the constants and the four widgets changes almost every editor surface at once.

## What tests depend on (must not change)

- Every UI-map id (`button:<caption>`, `field:<label>`, `toggle:<label>`, `header:<title>`,
  `item:<folder>/<label>`, `card:<name>`, `menuitem:<id>`) and that it is logged where the control is
  drawn, after `inspector:layout` / `inspector:cleared` markers.
- Trace lines: `<title> opened`, `<title> ready for input`, `Saved to mod "…"`, per-editor actions.
- Inspector row heights and scrolling (iclick scrolls the inspector to reach a control).
- Captions of tool buttons (tests click them by caption).

## Restyle plan

1. **Kit (this step)**: Psych in-game editor look for every Golden-kit editor — the game/stage is the
   workspace; panels are compact translucent dark boxes floating over it; light-grey pixel-font buttons
   with black text; white input fields with black text; check boxes instead of ON/OFF buttons; tab-like
   grey section headers; translucent top and bottom bars instead of the purple studio header; on-screen
   keyboard shortcuts in the corner of the workspace (white text with a black outline). Same ids, rows,
   captions and behaviour.
2. **Per editor (next)**: Psych layouts where Psych has an equivalent — Character Editor (tabbed box
   top-right, animation list, ghost), Stage Editor, Week Editor, Event System, Chart Editor (Psych chart
   editor approach), Note Skin Editor; real tab boxes and drop-down lists in the kit.
3. Not changed by the kit restyle: Script Editor (text editor), FNF's HaxeUI editors.
