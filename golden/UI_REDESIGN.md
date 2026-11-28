# Golden Engine — editor UI audit and redesign plan

Working document for the application-wide UI/UX pass (user blueprint, Nov 2026). Rules: keep every
feature, give each editor the layout that fits its job (only the Event System is CapCut-like), keep the
FNF look, check results with screenshots and tests after each batch.

Status words: **DONE** (implemented, built, screenshot-checked and covered by an automated test),
**PARTIAL** (some of the plan done), **TODO**, **NOT PLANNED** (with the reason).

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

FNF scales the whole game window uniformly (keeping 16:9 content, wider windows get more room), so the
editors keep their layout at other sizes. Checked with screenshots at 960x560 (smaller than the default
1280x720): Stage Editor, Animation Studio, Event System, Main Menu Editor and the Mods screen show every
panel with no overlap or cut-off controls; text gets proportionally smaller, so very small windows
(below about 1000 px wide) are harder to read. Larger windows than the 1280x720 test display were not
checked here (the virtual test display could not be driven reliably at 1920x1080).
