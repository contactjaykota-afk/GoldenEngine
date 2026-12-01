# Golden Engine — developer handoff

Written at the end of a long development session so the next developer (another Claude) can continue
without repeating or breaking work. Everything here was checked against the repository and the test
logs of this session; anything not verified is marked as such.

## 1. Project overview

Golden Engine is a fork of **Friday Night Funkin' v0.8.7** (FunkinCrew/Funkin, Haxe / HaxeFlixel / OpenFL /
Lime / HaxeUI / Polymod) that adds modding tools and a set of in-game editors: a new main menu, a mod
manager, Lua + HScript scripting, an Editors hub with ~15 editors, an Event System (song effects editor
with a gameplay preview), a Chart Editor extension (MIDI import, sustain keys, now a new layout), etc.
It is **one game executable** (`Funkin` / `Funkin.exe`): editors are states inside the game.

Upstream FNF code is kept and extended in place; Golden additions live mostly under `source/golden/`.
Every upstream file that Golden changed is listed in `golden/UPSTREAM_CHANGES.md`.

## 2. Repository and branch

- Repository: https://github.com/contactjaykota-afk/GoldenEngine (git remote may print a "moved" notice;
  pushes work).
- Branch: **`golden-engine`** (all work happens here; never push to the upstream FNF repo, never force-push).
- Local clone used in this session: `/home/user/goldenengine`.
- Published releases: **v0.1.0 and v0.2.0-alpha** (do not overwrite). `golden/release/RELEASE_VERSION` is
  still `v0.2.0-alpha`. **v0.3.0-rc1** was prepared (`source/golden/GoldenVersion.hx` = `0.3.0-rc1`,
  release notes in `golden/release/RELEASE_NOTES_v0.3.0-rc1.md`) but **NOT published**. The user must
  approve any release, tag or upload. Changing `RELEASE_VERSION` or pushing a `v*` tag triggers
  `.github/workflows/golden-release.yml`, which **publishes** a release, so do not touch either without approval.

## 3. Latest commit (verify before working: `git fetch && git log -1 origin/golden-engine`)

At the time of writing, HEAD = **`2621f53`** plus the commit that adds this file (see `git log`). Working tree
clean apart from `golden/tests/results/` (ignored test output).

Commits since `4176e50` (last commit the user was told about earlier), oldest first:

| Commit | What |
|---|---|
| b24434e | Package check accepts the mod template manifest (`golden_template: true`); fixed red Windows CI |
| 6757917 | WIP: Cutscene Editor card removed (cutscenes via Event System), Psych look for the editor kit, first Event System redesign |
| 1091d56 | Event System: real gameplay preview (FNF strumlines, bot, health bar, icons, score) + Effects library + new runtime effects |
| 6683418 | Docs + new test `eventsystem-studio-linux.sh` |
| d110a5e | Asset browser search ranks best matches first |
| 9fdde22 | cutscene test uses full effect names |
| b459455 | (test helper change, reverted in 780c8e9) + KNOWN_ISSUES GE-029..032 |
| 780c8e9 | Revert of the test-helper coordinate change |
| 73135dd | FNF editor identity colours (black / charcoal / grey, gold selection); tool buttons 26 px again |
| 2621f53 | **WIP** Chart Editor redesign (sidebar + note inspector + charcoal grid) |

Windows CI (`golden-build.yml`) was green for **b24434e** and **d110a5e** (all jobs). Later commits:
CI runs automatically on push; check `gh run list --repo contactjaykota-afk/GoldenEngine --branch golden-engine`.

## 4. Architecture

- **Language**: Haxe 4 (target C++ via hxcpp). Engine libs: HaxeFlixel 6 (git), OpenFL 9.5, Lime, HaxeUI
  (FNF's Chart Editor UI), Polymod (mods), hscript (scripts), linc_luajit (Lua), hxvlc (video).
- **Build**: Lime project `project.hxp`; library versions pinned in `hmm.json` (installed under `.haxelib/`).
- **States**: FNF `MusicBeatState` subclasses. Golden editors extend `golden.editor.GoldenEditorState`
  (shared top bar, status bar, undo/redo snapshots, pan/zoom, Esc/leave confirmation, "ready for input").
- **Editor UI kit**: `source/golden/editor/EditorUI.hx` — colour theme (`EditorUI.useTheme('psych'|'studio')`),
  `EButton`, `EField`, `Inspector` (header / text / number / toggle / choice + drop-down / slider / colour /
  banner / buttons rows), `Browser` (list), `Toasts`, tooltip channel, and the **UI map log**
  (`GOLDEN_UI_MAP=1` → `[GOLDEN UI] id @ x,y,w,h`) that every UI test relies on.
- **Mods**: `source/golden/modding/*` (GoldenMods enable list `golden-mods.json`, ModScanner, ModOps,
  ModManagerState), Polymod loads only enabled mods; `mods/_ModTemplate` is the starter template (never loaded).
- **Event System data**: `source/golden/events/FxModel.hx` (effect catalogue, library, presets, JSON),
  `FxRuntime.hx` (plays effects on an `FxHost`), `GoldenFxModule.hx` (gameplay host + cutscenes),
  `SongExtras.hx` (extra characters / props). Saved in mods as `data/golden/events/<song>.json` and
  `data/golden/cutscenes/<song>.json`.
- **Settings**: `golden-settings.json` (developer mode, keys, graphics); `GoldenSettings.hx`.

## 5. Directory structure (important parts)

```
source/funkin/...            upstream FNF (some files patched, see golden/UPSTREAM_CHANGES.md)
source/funkin/ui/debug/charting/   FNF Chart Editor (HaxeUI) + Golden handlers/commands
  handlers/GoldenChartEditorHandler.hx   Golden Chart Editor additions (layout, MIDI, sustain keys)
source/golden/
  editor/        Golden editors + kit (EditorUI, GoldenEditorState, EventSystemState, TileBrowser,
                 FxIcons, PreviewGameplay, CharacterEditorState, MainMenuEditorState, ...)
  editor/anim/   Animation Studio        editor/stage/   Stage Editor
  events/        Event System model / runtime / gameplay module
  ui/            main menu theme & scene (GoldenMenuScene, GoldenMenuTheme, GoldenMenuWeather), dialogs
  modding/       mod manager / scanner / ops      lua/  Lua scripting      studio/  Script Editor
  three/ render/ 3D model viewer (CPU renderer)   dev/  AutoTest, AutoHit, dev tools, perf log
golden/
  tests/         Linux end-to-end tests (*.sh, real X11 input), lib-editor.sh helpers, unit/ tests
  scripts/       build-linux.sh, make-release-zip.sh, verify-windows-package.sh, setup-deps*.sh
  release/       player docs (EDITORS.md, MODDING.md, README.txt), RELEASE_VERSION, release notes
  *.md           CHANGELOG, KNOWN_ISSUES, DEVELOPMENT_STATUS, ROADMAP, EDITOR_UI_AUDIT, PERFORMANCE ...
  mod-template/  starter mod copied to mods/_ModTemplate
.github/workflows/golden-build.yml    CI: Linux + Windows builds, unit tests, package check, runtime tests
.github/workflows/golden-release.yml  PUBLISHES releases (RELEASE_VERSION change / v* tag) — approval needed
```

## 6. Implemented features (status as verified)

Legend: **Works** = automated end-to-end test passes and a screenshot was looked at; **Partial** = works
but known gaps; **Not done**. "Manual" testing in this project means a person playing the real build;
**nobody has manually played any build on Windows**. All verification was on Linux (Xvfb, software GL)
with real X11 mouse/keyboard input driven by scripts, plus automated Windows CI runs.

| Feature | Where | Status |
|---|---|---|
| Main menu (Golden look: scene, bench, logo gear, weather, intro; classic layout option) | `source/funkin/ui/mainmenu/MainMenuState.hx`, `source/golden/ui/GoldenMenu*.hx` | Works (menu-audit 89/89, menu-mouse 18/18) |
| Main Menu Editor (edits the real Golden menu: select/drag/rotate/layer/pictures/intro; classic look) | `source/golden/editor/MainMenuEditorState.hx` | Works (menu-editor-golden 21/21, editors4 26/26, menu-gameover-import 15/15); test is timing-sensitive (GE-032) |
| Editors hub (cards, keyboard/mouse; no Cutscene Editor card) | `source/golden/editor/EditorHubState.hx` | Works |
| Chart Editor — FNF upstream features, MIDI import, E/Q sustain keys, Psych-style keys (Esc = test chart, Ctrl+Q exit with Save/Leave/Cancel), grid zoom | `source/funkin/ui/debug/charting/*` | Works (chart-keys 11/11, chart-midi 7/7, chart-esc 26/26 on d110a5e) |
| Chart Editor — **new layout** (charcoal theme, left sidebar: song/difficulty/sections/snap/tools/events/note types/windows; right note inspector; gold grid dividers) | `GoldenChartEditorHandler.hx`, `ChartEditorThemeHandler.hx` | **Partial / WIP** (2621f53): screenshot verified; inspector editing with a selected note NOT yet tested; menubar still purple; sidebar event count shows 0 for Bopeebo (bug) |
| MIDI → chart import (track mapping dialog) | `source/golden/charting/MidiFile.hx`, `dialogs/GoldenMidiImportDialog.hx` | Works for basic import; the requested **musical-analysis generator** (patterns, triplets, density) is **Not done** |
| Character Editor (Golden, live character on stage, animations/offsets, health colours, add characters) | `CharacterEditorState.hx` | Works (char-editor 22/22); Psych-style per-editor layout requested but **not done** (only kit restyle) |
| Animation Studio (rig / parts / timeline) | `source/golden/editor/anim/` | Works (animstudio 46/46) |
| Stage Editor (Golden, Psych-inspired) + FNF stage editor | `source/golden/editor/stage/` | Works (stage-editor 30/30); Psych workflow request (task) **not done** |
| Event System — layout: icon category rail, picture-tile browser, monitor preview, transport, multitrack timeline (named tracks, lanes, fold/lock, resize clips, snap beat/step/0.1s/off, scrollbars, resizable height), banner inspector with sliders/colour/drop-downs, preview drag of characters/props/text | `EventSystemState.hx`, `TileBrowser.hx`, `FxIcons.hx`, `EditorUI.hx` | Works (eventsystem 32/32, eventsystem-ux 26/26, eventsystem-studio 25/25, extras 21/21, scripts-presets 16/16, editors3 28/28) |
| Event System — **gameplay preview**: real FNF Strumline with chart notes/sustains, autoplay bot both sides, splashes, hold covers, health bar + icons, score, Sick!/combo, instrumental + vocals, whole song, scrubbing | `PreviewGameplay.hx`, `EventSystemState.hx` | Works (screenshots + eventsystem-studio); camera rotation pivot wrong in preview (GE-029); bot is perfect play (GE-030) |
| Event System — **Effects library** (35 effects, 5 categories, hover live preview, drag to timeline) + new runtime effects (particles rain/snow/sparks/smoke/dust, flicker, pulse, glow, static; fade in/out) | `FxModel.hx` (LIBRARY), `FxRuntime.hx` | Works (rain dropped → saved → fires in real gameplay, eventsystem-studio). Only Rain was checked visually; other new effects only via code / not individually screenshot-verified |
| Cutscenes (Event System → Cutscene toolbar switch; playback before the countdown) | `EventSystemState.hx` (cutsceneMode), `GoldenFxModule.hx` | Works (cutscene 18/18) |
| Song Editor (current: Freeplay **metadata** editor — name/artist/album/stars/difficulties/characters) | `SongEditorState.hx` | Works as metadata editor (song-editor 12/12). The requested **CapCut-style Song Editor (key 8 in gameplay, multitrack timeline)** is **Not done** |
| Week Editor | `WeekEditorState.hx` | Works (basic); Psych "Adding a new week" workflow **not done** |
| Note Skin Editor (one note → full skin generator, drawing) | `NoteSkinEditorState.hx`, `NoteSkinGenerator.hx` | Works (noteskin-gen 24/24); advanced per-direction/splash/hold/XML editor **not done** |
| Game Over Editor (+ asset library, picture import) | `GameOverEditorState.hx`, `GameOverAssets.hx` | Works (gameover-assets 18/18) |
| Mod Manager (enable/disable, apply & reload, create mod, template copies finished automatically) | `source/golden/modding/` | Works (mods-simple 12/12, mods-extra 29/29, mod-enable 23/23, mod-template 18/18) |
| Developer Mode (Options; 7 = Chart Editor in gameplay, editor keys) | `GoldenSettings.hx`, options pages | Works (golden-ui 48/48) |
| Script Editor (Lua / HScript, completion, F1 help, search) | `source/golden/studio/` | Works (script-editor2 16/16, studio 26/26, studio2 18/18, studio3 23/23); "+Add file" dialog and bundled source browser **not done** |
| Lua scripting | `source/golden/lua/` | Works (lua 18/18) |
| 3D: **Model Viewer** only (OBJ, CPU renderer, `Model3DSprite`) | `ModelViewerState.hx`, `source/golden/three/`, `render/` | Works as viewer (model3d 15/15). The requested **Godot-style 3D editor** (scene tree, gizmos, lights, glTF, animation) is **Not done** |
| Asset Manager | `AssetManagerState.hx` | Works (editors2 27/27) |

## 7. Incomplete features (prioritised by the user's most recent requests)

1. **Chart Editor redesign** — finish & verify (user said the old UI "had not changed"; now WIP 2621f53):
   menubar charcoal (styleString not applied — check HaxeUI menubar CSS), event count bug, test the note
   inspector with a selected note (time / lane / side / type / sustain edits + undo), restyle HaxeUI
   toolboxes/dialogs/playbar (CSS in `assets/exclude/data/ui/chart-editor/components/style.xml`), playbar
   section/measure indicators, pixel font for HaxeUI. Then visually inspect and run chart-* tests.
2. **FNF editor identity for all editors** (reference: Psych/FNF Character Editor screenshot — black/charcoal/
   grey panels, pixel font, compact controls, big preview, gold for selected). Kit-level restyle is done
   (Psych theme + studio theme); per-editor layouts still needed: Character Editor (Psych tab box),
   Animation Studio, Song Editor, Stage Editor, Note Skin Editor, Main Menu Editor, Game Over Editor.
   **Status 2026-11-30:** Character, Stage and Week editors done in the Psych layout (PsychBox); Main Menu Editor
   (Iris Legacy layout, images / sprites / overlays / flash) and the new Dialogue Editor written 2026-11-30 but NOT
   run yet (GE-037). Do not launch the game on the
   user's PC for tests (user, 2026-11-30); use GitHub Actions.
3. **3D Editor (Godot-inspired)** — new workspace: top menus/tabs/playtest, left scene tree + filesystem,
   centre 3D viewport (GPU via OpenFL Context3D; perspective/ortho, orbit/pan/zoom, grid/axes, move/rotate/
   scale gizmos, selection, snapping, lights), right inspector, bottom animation timeline/console; glTF/GLB
   import/export, scenes saved in mods, runtime playback, 3D cutscenes/menus. Only the OBJ viewer exists.
4. **Song Editor (CapCut-inspired, key 8 in gameplay)** — multitrack timeline of cutscenes/animations/
   transitions/events that generates engine event data; must stay separate from the Event System; rename the
   current metadata "Song Editor" (e.g. "Song Info").
5. Event System follow-ups: camera-rotation pivot in preview (GE-029), characters/props "keyframe" motion
   UI, audio clips track, per-section preview loop.
6. Other pending requests: Week Editor (Psych reference), Note Skin Editor advanced, MIDI musical-analysis
   generator, Script Editor "+Add file" + bundled source browser, Stage Editor Psych workflow.

## 8. Current bugs / known issues

See `golden/KNOWN_ISSUES.md` (kept current). Highlights:
- **GE-029** Event System preview: camera rotation turns around the window centre (preview only).
- **GE-030** Preview bot plays perfectly (by design); hover preview replaces the running preview.
- **GE-031** Psych/FNF look: kit restyle done, per-editor layouts not done.
- **GE-032** menu-editor-golden test timing-sensitive (failed once, passed on rerun).
- **Letterboxed windows**: when the window aspect differs from the game, the game reads the mouse ~12 px
  off from where it draws (seen at a 1280x720 window with a title bar). Pre-existing; tool buttons were made
  26 px tall again so clicks still land. Not yet fixed in the engine.
- **GE-026** 1920x1080 on software rendering: gameplay timing irregular (environment).
- Chart Editor WIP: menubar colour, sidebar event count 0 (see §7.1).

## 9. Build instructions

Prerequisites (this container): Haxe at `/opt/haxe`, libraries in `.haxelib/` (from `hmm.json`; set up with
`golden/scripts/setup-deps.sh` or `setup-deps-git.sh`).

```bash
golden/scripts/build-linux.sh          # lime build linux -release; prints BUILD OK / BUILD FAILED (log /tmp/golden-build.log)
cd export/release/linux/bin && ./Funkin  # launch
```
- Incremental build ≈ 1–2 min. **Never rebuild while tests run** (they use the same binary in
  `export/release/linux/bin`).
- Fast type-check without touching the binary: generate an hxml with `haxelib run lime display linux`,
  add `-cpp <dir> --no-output`, run `haxe that.hxml` (this session kept it in its scratchpad, not in git).
- **Windows builds**: produced by GitHub Actions `golden-build.yml` (job "build (windows-2022, windows)"),
  then `release-zip-check` (reproducible zip + `golden/scripts/verify-windows-package.sh`),
  `windows-runtime-test` (automated launch on Windows) and `startup-test`. Download the artifact
  `golden-engine-windows-x64` from the run page (artifact downloads from this container were blocked by the
  network policy; the user downloads them in the browser). Docs-only commits are path-ignored by CI
  (`golden/tests/**`, `golden/**.md`); use `workflow_dispatch` if a build is needed for such a commit.

## 10. Tests

- Unit: `bash golden/tests/unit/run-unit-tests.sh` (67 checks: MIDI, rig, 3D math, highlighter, voices).
- End-to-end (Linux, real X11 input on Xvfb `:96`, default 1280x720, `GOLDEN_TEST_RES` to change):
  `bash golden/tests/<name>-linux.sh` → prints `N passed, M failed`, screenshots/logs in
  `golden/tests/results/<name>/`. Helpers in `golden/tests/lib-editor.sh` (`where/click/iclick/pick/drag/
  key/combo/open_editor/to_hub/...`). Tests back up and restore `mods/`, `golden-*.json` and the save file;
  each start kills running `Funkin` processes (`pkill -9 -x Funkin`). If a test is killed midway, restore
  `export/release/linux/bin/mods` from `golden/tests/results/<name>/user-backup/` (it must contain only
  `_ModTemplate`) and delete `golden-mods.json` / `golden-settings.json` from the bin folder.
- Background jobs in this environment are limited to ~2 h: run the full suite in two chunks.

**Results in this session** (Linux):
- Full suite on the build of **d110a5e/9fdde22** (46 scripts + unit): **all pass** except
  menu-editor-golden (16/21 once → **21/21 on rerun**) and resolution-clicks at 1280x720 (17/26; the other
  sizes 26/26). Totals per test are in §6.
- After **73135dd**: resolution-clicks 1280x720 **26/26**; editors screenshot check OK. Other tests not re-run
  on 73135dd.
- After **2621f53** (Chart Editor WIP): screenshot verified; chart-keys 11/11, chart-esc 26/26, chart-midi 7/7.
- Windows: CI green (build, package check, automated runtime test, startup test) for **b24434e** and
  **d110a5e**. **No manual Windows testing has ever been done** on these builds.

## 11. UI design requirements (from the user)

- **All editors**: FNF / Psych Engine in-game editor identity — the game preview is the workspace, compact
  dark panels (black / charcoal / grey), FNF pixel font (VCR), compact buttons and toolbars, clear left /
  centre / right panels, keyboard shortcuts on screen, **gold (#F5C542) for selected items and important
  actions**. Not a generic modern app, not Blender/Unity/CapCut chrome. Adapt to each editor's purpose; do not
  copy the Character Editor layout literally. Never remove functionality for looks.
- **Event System**: same FNF identity + CapCut-style multitrack workflow + full-song gameplay preview with
  autoplay bot + drag-and-drop effects library + character animation/movement + cutscene/audio editing +
  contextual inspector. Effects must be real event data that run in game (no Lua required).
- **Chart Editor**: FNF-style redesign of the real editor (large grid, lanes, beat/measure lines, section
  navigation, placement/deletion, sustains, note inspector, MIDI import, playback, all shortcuts kept).
  Must look visibly different; verify in the running editor.
- **Song Editor**: CapCut-inspired (cutscenes, animations, transitions, timed events, switch songs, audio,
  synced preview, generates event data); separate from the Event System.
- **3D Editor**: the exception — Godot-inspired 3D workspace (see §7.3), subtle gold branding, integrated in
  the game (no separate app), Blender-compatible glTF/GLB workflow.

## 12. Roadmap (after the immediate tasks)

Chart Editor finish → per-editor FNF layouts (Character, Stage, Week, Song Info, Note Skin, Main Menu,
Game Over, Animation Studio) → Song Editor (CapCut) → 3D Editor phase 1 (GPU viewport, scene tree,
inspector, gizmos, scene save/load, glTF import) → 3D phase 2 (animation timeline, lights/cameras, runtime
playback, cutscenes/menus) → MIDI musical analysis → Script Editor additions → full regression on Linux +
Windows CI → user-approved release.

## 13. Immediate next tasks (in order)

1. `git fetch && git log -1 origin/golden-engine`; check the CI run for the latest commit.
2. (chart-keys 11/11, chart-esc 26/26, chart-midi 7/7 already pass on 2621f53.)
3. Chart Editor redesign + Golden Charter (MIDI → Easy..Expert charts) are on `claude-b-gameplay-3d` (Claude B,
   2026-11-29; see REGRESSION_REPORT.md "Chart Editor redesign + Golden Charter"). Still to do: re-run the Linux
   chart e2e tests (GE-035), grid zoom (GE-020), apply the `codename` kit palette to the other Golden editors.
4. Continue with the FNF identity per editor (§7.2), screenshot each.

## 14. Important implementation details and warnings

- **Flixel quirks found here** (cost hours):
  - `FlxG.mouse.screenX/screenY` are always 0 in this Flixel — use `viewX/viewY` or `getViewPosition(cam)`.
  - Cameras **smaller than the window with zoom < 1 do not render correctly** (only the middle shows). The
    Event System preview uses full-window cameras and frames the game with zoom + scroll
    (`EventSystemState.previewFocus / previewZoomTo / applyPreviewCameras`).
  - Sprites with `scrollFactor 0` ignore camera scroll — on the preview's scrolled HUD/top cameras they are
    switched to scrollFactor 1 (`PreviewFxHost.addSprite`, `PreviewGameplay`).
  - Synthetic test input must be delivered between frames; slow frames merge press+release (states arm input
    after their first drawn frame; see `EditorHubState`).
  - FNF's `FlxG.width` can be wider than 1280 (full-screen scale mode); use `FlxG.width`, not 1280.
- **UI map ids are the test API**: keep ids (`button:<caption>`, `field:<label>`, `toggle:<label>`,
  `item:<folder>/<label>`, `track:<name>`, `card:<name>`...) and log them where the control is drawn.
- `EditorUI` colours are theme variables: call `EditorUI.useTheme()` before building widgets
  (GoldenEditorState does it from `editorTheme()`; the Chart Editor handler switches to 'studio' around its
  builds and back to 'psych').
- Event System tracks were renamed (Camera, Character Animation, Character Movement, Screen Effects,
  Overlays, Text, Stage Objects, Note Layout, Audio, Scripts); `FxModel.fromJson` migrates old files.
- Rules from the user: preserve functionality and upstream FNF behaviour; no placeholder/fake features; do
  not silently swallow errors; `_polymod_meta.json` is the only mod manifest; keep `golden/*.md` docs updated;
  never commit secrets; never claim something works unless tested; separate automated results from
  manual/visual checks; **no release, tag or upload without the user's approval**.

## Rules for the next Claude

- Do not rebuild Golden Engine from scratch; do not discard existing functionality.
- Inspect the existing code before changing anything; do not duplicate implemented features.
- Preserve the project architecture unless a change is justified.
- Work on the existing `golden-engine` branch; verify the current HEAD before making changes.
- Make small, logical commits; run the relevant tests after changes.
- Visually inspect the actual running interface (screenshots); a UI redesign is not finished just because
  automated tests pass.
- Do not publish releases without the user's permission.
- Explain what changed and give commit hashes.
