# Golden Engine — editor UI audit and redesign plan

Working document for the application-wide UI/UX pass (user blueprint, Nov 2026). Rules: keep every
feature, give each editor the layout that fits its job (only the Event System is CapCut-like), keep the
FNF look, check results with screenshots and tests after each batch.

Status words: **DONE** (implemented, built, screenshot-checked and covered by an automated test),
**PARTIAL** (some of the plan done), **TODO**, **NOT PLANNED** (with the reason).

## Design standard — CURRENT (user, 2026-11-30, "Phase 2 corrected visual direction")

**Every 2D editor except the Chart Editor, Song Editor and Event System looks like Psych Engine's in-game
editors** (primary reference: Psych's Character Editor screenshot; user: "exactly like this ... the grey
boxes on the sides"). The Chart Editor keeps the Codename look below; the 3D Studio becomes Blender /
Godot-like (add any 3D object, a scripts tab) — later.

- The game is the workspace: real FNF stage / art fills the window; **no top toolbar, no status bar, no
  permanent sidebars**, no dashboards, cards or purple bars.
- Controls live in **compact grey floating boxes** (`golden.editor.PsychBox`): small tabs on the box's top
  edge, labels above white text fields, numeric steppers (+ / -), check boxes, grey buttons, drop-down
  lists. A box is dragged by its tabs and folded with `_` (collapsible / movable). Boxes never cover the
  character / stage centre.
- On-screen text Psych-style (white pixel font, black outline): data overlays top-left (e.g. the animation
  offset list), the current item large top-centre, the key list bottom-right.
- Every control is real (no placeholders); Save / mod / exit move into the boxes (Ctrl+S, Esc still work).
- `GoldenEditorState.floatingUI()` turns the layout on for an editor (toolbar / status bar hidden, toasts
  bottom-centre).
- Order: Character Editor (batch 1, DONE 2026-11-30) → Stage Editor → Animation Studio → Note Skin → Main
  Menu → Game Over → Week → Mod Asset Manager → Script Editor (dark code workspace, floating file box).
  Each batch: build, open and use the editor, screenshots at 1280x720 and 1920x1080, docs, commit.

Status (2026-11-30, batch 2):

| Editor | Layout |
|---|---|
| Character Editor | Psych layout (batch 1) |
| Stage Editor | Psych Stage Editor: Sprite List (radio rows) top-left; Move Up / Move Down / New (green) / Duplicate (blue) / Delete (red); "Stage" box (Stage, Reload, Load Template red); Meta / Data / Object tab box (Object = object properties); Camera Target bottom-left (click cycles), "Press F1 for Help", Show Grid? / Snap to Grid? bottom-right |
| Week Editor | Psych Week Editor: full-size story-menu preview (title top-right, TRACKS, week graphic), Load Week / Story Mode / Save Week bottom-centre, Lock / Week box bottom-right (Songs + sorted Add song list, 3 characters, Background, Display Name, Title Graphic, Week File, Hide Week) |
| Animation Studio | floating Tools / Timeline / Properties boxes |
| Note Skin, Game Over, Mod Asset Manager | generic floating boxes (tools, Library, Properties) |
| Main Menu Editor (batch 3) | Iris Legacy layout: full-size menu preview (zoom 1); top-left box Menu / Add / File — "Background image file name" + Change BG, "Background Flash image file name" + Change Flash, BG Move / Item Move toggles (drag anywhere moves the background / all entries), Menu look, Import BG, Test Flash; Add Image / Add Sprite (Sparrow) / Add Overlay / Add Entry; Save, Undo, Mod, exits. Menu Items list below, Properties top-right |
| Dialogue Editor (batch 3, new) | Psych DialogueEditorState: grey background + real FNF speaker portrait and speech box typing the line; help text top-left, "Line: (n / m) - Press A or D", "Animation: x (n / m) - Press W or S"; top-right "Dialogue Line" box (Character, Interval/Speed, Box, Angry Textbox, Box animation, Text, Replay, Test in Song, Load / Save Dialogue) + Conversation tab (id, background colour, music, ending, play before song, Story Mode only) |

## Design standard — 2026-11-29 (now only for the Chart Editor; superseded above for the other editors)

**2D editors follow the Codename Engine chart editor** (reference screenshot described in
`DEVELOPMENT_COORDINATION.md`, Claude B takeover notes). Someone opening any Golden 2D editor should
recognise that style immediately. The Psych Engine debug-window look (grey boxes, white fields) is **no
longer the target**.

- Full-window editors; **purple-tinted full-width top toolbar** (compact menus / drop-downs, editor tools,
  current settings shown on the right, e.g. snap / playback speed / time info).
- **Dark, semi-transparent panels** with thin borders and dividers; no giant cards, little empty space.
- **Real FNF artwork visible behind the workspace** (dark, faded), large central workspace with grid /
  guides / clear selection.
- **Character icons and visual selectors** (health icons, big icon buttons like Lock/Unlock, + Create New),
  clear active / inactive (faded) states.
- FNF pixel typography. **Purple = main interface colour, gold (#F5C542) = secondary accent** (selection,
  important actions). Never an all-gold interface. Golden Engine branding and icons.
- Per editor: Chart (follow the screenshot closely: icon header over the strumlines, checker grid, info top
  right), Character (big character, compact animation / property panels), Stage (big stage, compact object /
  property controls, grid + transforms), Event System (big gameplay preview, timeline below, purple toolbar,
  dark panels), Song Editor (preview + timeline/tracks), Script Editor (real code editor in the same chrome).
- **Shared kit vs. editor layouts (user, 2026-11-29):** `EditorUI` + `GoldenEditorState` own only the visual
  identity — purple toolbar styling, dark translucent panels, typography, buttons / drop-downs / tabs /
  check boxes, gold accents, borders, spacing, hover / selected / disabled states. **Each editor keeps its own
  layout, workspace, tools and workflow**; never force the 11 editors into one layout. After a kit change,
  inspect all 11 editors one by one (nothing overlapping, missing, broken or cramped).
- Check every redesigned editor in the running game at **1280x720 and 1920x1080** with screenshots.
- **3D Studio stays Godot / Blender-like.**

## Design standard (first version, 2026-11-29) — layout rules still apply; the Psych look is replaced above

**2D editors** = FNF art direction + Psych Engine in-game editor layouts + compact grey panels + dark
workspace + gold (#F5C542) accents. Never a generic website / dashboard / desktop-app look.

- **Top toolbar**: editor name; current song / character / stage; New, Open, Save, Save As; Undo / Redo;
  editor-specific actions.
- **Left panel**: lists (objects, assets, animations, characters, events, tools) with search, folders /
  categories, add / remove / duplicate / organise.
- **Centre**: the largest area; the real game preview or canvas, grid and guides where useful, selection
  outlines, transform handles.
- **Right**: properties (position, scale, angle, opacity...) with drop-downs, check boxes, sliders, number
  fields; context-sensitive.
- **Bottom**: timeline / playback / shortcuts / status, only where the editor needs it.
- Styling: charcoal + grey panels, lighter grey control areas, gold for selected tools and important
  actions, FNF pixel font, small but readable labels, compact controls and tabs, clear hover / selected /
  disabled / active states, subtle borders. Avoid huge empty panels, big rounded cards, heavy gradients,
  neon, giant buttons, web-app navigation, decoration, text too small to read.
- **3D Studio is the exception**: Godot / Blender-like (GPU viewport, scene tree, inspector, modelling,
  camera / light, materials, animation timeline, scripts, play mode, import / export).
- Redesigns never remove functionality; every control does something real; verify with real input,
  screenshots at the real resolution (clipping, overlap, unreadable text, empty space) and regression tests.
  Changing colours is not a redesign.

**Reference screenshots the user supplied (described; the images are not in the repo):**
- *Psych Engine Character Editor*: the character on the real stage background fills the screen; top-left the
  animation list with offsets (`singLEFT: [-9,10]`) in white pixel font, current animation name large at the
  top centre; top-right a small grey **Settings** box (Character drop-down, Reload Char, red Load Template,
  Playable Character check box) and under it a grey **tab box** (Animations | Character): Animations
  drop-down, Animation Ghost drop-down, name / framerate stepper / XML prefix fields, Should it Loop?,
  indices, Add/Update + Remove; a small "Pixel BG" toggle; bottom-left the health icon + health bar in the
  character's colour; bottom-right the **on-screen shortcut list** (E/Q zoom, JKLI camera, W/S animation,
  Space play, arrows offset, Z reset, Shift x10).
- *Codename Engine Chart Editor*: see the spec in `DEVELOPMENT_COORDINATION.md` (Claude B takeover notes).

## Audit: problems found (before this pass)

| Area | Problem | Where |
|---|---|---|
| All Golden editors (shared kit) | Long labels wrapped onto the next row and overlapped it | Inspector rows |
| All Golden editors | Technical names only (Alpha, Scroll, Pivot, Tween, Offset, Prefix, Blend…) | Inspector labels |
| All Golden editors | Long property panels, every advanced setting always open | Inspector |
| All Golden editors | 12 px notes | Inspector notes |
| Editors hub | One wall of cards, no grouping | Hub |
| Mods screen | 12 tool buttons in front of the main job (activate / deactivate) | Mod Manager |
| Main menu (game) | Generated menu labels in a plain font next to FNF art | Main menu |
| Event System | Effects list without categories; timeline toolbar of small text buttons | Event System |
| Stage Editor | "Focus Opp" wrapped in its button | bottom bar |
| Animation Studio | Single-letter tool buttons | tools strip |
| Script Editor | Shortcut line ran into the Find/Replace boxes | header |
| Chart Editor | FNF's own HaxeUI editor; Golden only adds a menubar colour, info panel and keys | Chart Editor |

## Shared kit (applies to every Golden editor) — DONE

- Rows grow to fit wrapped labels: no overlap (screenshot: Stage Editor "Background movement X").
- Plain-language names with the technical name + explanation in the tooltip: Alpha → Transparency,
  Scroll X/Y → Background movement, Pivot → Rotation point, Tween → Smooth animation, Easing → Motion
  style, Offset → Position fix, Anim offset → Animation position fix, FPS → Speed, Prefix → Frame name,
  Frame indices → Frames to use, Blend → Mix mode, Sing time → Sing hold time, Pixel → Pixel art.
  Control ids are unchanged (scripts/tests still find them).
- Foldable sections (click the header; "+" folded, "-" open). Advanced sections start folded: Animation
  Studio Onion skin / Sprite sheet export / Generate a character; Note Skin texture paths; Event System
  track locks and save paths. Test: `ui-kit-linux.sh`.
- Notes 13 px.

## Per editor

| Editor | Blueprint layout | Status |
|---|---|---|
| Editors hub | Cards grouped: Characters and Art / Level and Gameplay / Story and Presentation / Development; artwork, name, description, OPEN | DONE (FNF background, real FNF pictures, categories, OPEN; classic FNF tools as small cards) |
| Mod Manager | Simple list, icon, name, status, Activate / Deactivate | DONE (ACTIVE/OFF badge, Activate/Deactivate main buttons, tools under "More tools") |
| Event System | CapCut-like: library tabs left, preview centre, timeline bottom, properties right | DONE (tabs, transport + split + fit toolbar, named coloured clips, preview zoom, "How to") |
| Stage Editor | Psych-like: hierarchy left, preview centre, properties right in CHARACTER / OBJECT / CAMERA / ADVANCED, quick bar bottom | DONE (Object / Background movement / Animation / Advanced-folded; Character / Camera / Advanced; quick bar; H hide, L lock). Visibility is a row in the properties and H, not an eye icon in the list |
| Animation Studio | Animate-like: library left, canvas, timeline bottom, properties right, AI section | DONE (labelled Tools panel; properties Character -> Body part (details folded) -> Symbol -> Pose/Animation -> AI pose generation (own section, says it is not available) -> Onion skin / Paint / Export; timeline rows 19 px, names 13 px) |
| Main Menu Editor | Visual designer: entries left, preview centre, properties right, Add/Open/Save/Undo/Redo toolbar | DONE (list <-> preview selection, Undo/Redo, Selected / Background / Logo / Layout / Music sections, named colour swatches, readable entry names) |
| Character Editor | Library left (thumbnails), preview centre, properties right (tabs), animation preview | DONE (alphabetical library with health-icon thumbnails, stage preview with animation list overlay, Character / Animations / New tabs, health bar preview) |
| Game Over Editor | Asset library left, preview centre, properties right | PARTIAL (asset library with thumbnails exists; animation timeline TODO) |
| Note Skin Editor | Asset library left, big preview, properties, animation preview | PARTIAL (generator + paint + preview modes) |
| Week Editor | Week list left, week preview centre, properties right | PARTIAL (existing layout matches; review in batch 5) |
| Script Editor | File explorer, code, output/errors panel bottom, help panel | DONE (file list, tabs, code with error line, OUTPUT / PROBLEMS panel incl. Lua errors from the last run, F1 help panel, F2 examples) |
| 3D Model Viewer | Viewport, hierarchy, properties | PARTIAL (models list, viewport, properties; scene objects/lights NOT PLANNED yet) |
| Chart Editor | FNF chart editor, cleaner | NOT PLANNED as a rewrite: it is FNF's own HaxeUI editor; Golden keeps its workflow and adds tools around it |

## Batches

1. Hub categories — DONE.
2. (DONE) Stage Editor: CHARACTER / OBJECT / CAMERA / ADVANCED sections (advanced folded), visibility toggle
   in the hierarchy.
3. (DONE) Animation Studio: properties order (character, part, frame, animation, symbols, export), AI pose
   section that clearly says it is not available, timeline readability.
4. (DONE) Main Menu Editor: entries list with selection synced to the preview, Undo/Redo in the toolbar.
5. Script Editor output panel; Character Editor library thumbnails; Week/Game Over review.

## Window sizes (checked)

FNF scales the whole game window uniformly (keeping 16:9 content). Checked at 960x560, 1280x720, 1366x768
and 1920x1080 (0.3.0-rc1): the main menu (Golden look), its intro, the Editors hub and every Golden editor
render with no overlap or cut-off controls (resolutions-linux.sh, 120/120), and every main menu button,
the options gear and Editors hub cards open exactly what is clicked with the real mouse
(resolution-clicks-linux.sh, 104/104). Text gets proportionally smaller in small windows.
