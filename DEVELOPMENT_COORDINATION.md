# Golden Engine — development coordination (two developers)

Shared file for Claude A and Claude B (their conversations are not shared: everything important goes
here, in commits and in `CLAUDE_HANDOFF.md`). **Read this and `git log` before starting; update it when
you change the project state.**

- Repository: https://github.com/contactjaykota-afk/GoldenEngine — integration branch **`golden-engine`**.
- Feature branches: **`claude-a-editors`** (Claude A), **`claude-b-gameplay-3d`** (Claude B). Branch from the
  latest `golden-engine`, keep commits small, open a PR (or ask the other developer to review) before
  merging into `golden-engine`. Never force-push, never delete a branch with unfinished work, never
  publish a release / tag / upload without the user's approval.
- Project state, build, tests, warnings: `CLAUDE_HANDOFF.md`. Known bugs: `golden/KNOWN_ISSUES.md`.
  Editor status: `CLAUDE_HANDOFF.md` §6 and `golden/DEVELOPMENT_STATUS.md` (this replaces a separate
  EDITOR_STATUS.md). Test results: `REGRESSION_REPORT.md`. Engine audit: `ENGINE_AUDIT.md` (to be written
  by Claude B; until then the audit notes are in `golden/KNOWN_ISSUES.md` and `golden/EDITOR_UI_AUDIT.md`).

## State at hand-off (written by the previous single developer)

- Latest commit when this file was created: see `git log -3` (last code commit **2621f53**, Chart Editor
  redesign WIP). Working tree clean.
- Nothing is in progress on any feature branch yet (`claude-a-editors` / `claude-b-gameplay-3d` do not exist
  yet; create them).

## Assignments

### Claude A — editors and visual workflows

| Task | Status | Main files (A owns these) |
|---|---|---|
| Script Editor: bundled Golden/FNF source browser + editor (tree, search, tabs, highlighting, unsaved marks, backups, safe save, rebuild guidance, warnings) | Not started | `source/golden/studio/*` |
| Script Editor: "+ Add" new file dialog (languages, custom extension, runnable vs editing-only) | Not started | `source/golden/studio/*` |
| Stage Editor: Psych Engine workflow (objects, properties, characters, camera, grid/snap/align, copy/paste, duplicate, scale/rotate, layers, Save / Save As, Psych stage format) | Not started (Golden Stage Editor exists and works, stage-editor 30/30) | `source/golden/editor/stage/*` |
| Character Editor: Psych Engine workflow and layout (tabs box, animation list/ghost, offsets, scale, camera, icon, colours, save/load, gameplay test) | Not started (Golden Character Editor works, char-editor 22/22) | `source/golden/editor/CharacterEditorState.hx` |
| Chart Editor visual redesign — finish (menubar colour, event count bug, HaxeUI toolboxes/dialogs/playbar styling, test the note inspector) | **WIP** (2621f53, screenshot verified) | `source/funkin/ui/debug/charting/handlers/GoldenChartEditorHandler.hx`, `ChartEditorThemeHandler.hx`, `assets/exclude/data/ui/chart-editor/**` |
| Psych/FNF look per editor (Animation Studio, Song Info, Note Skin, Main Menu, Game Over, Week) | Kit restyle done; per-editor layouts not started | each editor's own file |

### Claude B — gameplay, Event System, 3D, engine quality

| Task | Status | Main files (B owns these) |
|---|---|---|
| Event System: characters disappearing in the preview | **Cause found and fixed in 1091d56**: Flixel cameras smaller than the window with zoom < 1 rendered only the middle of the stage; the preview now uses full-window cameras framed by zoom + scroll. Verified with screenshots (stage, Boyfriend, Girlfriend, Daddy Dearest visible while playing). **Needs B's review + a manual seek/playback check.** | `source/golden/editor/EventSystemState.hx` |
| Event System: real song audio + sync | **Implemented in 1091d56**: instrumental + vocals (`SongDifficulty.buildVocals`), playhead = `music.time` every frame (no accumulated drift), vocals re-synced when > 40 ms apart, seeking sets both, pause/resume, HUD rebuilt at the seek position. Automated: eventsystem 32/32, eventsystem-ux 26/26, eventsystem-studio 25/25. **Not manually listened to** (the test machine has a null audio sink). | `EventSystemState.hx`, `PreviewGameplay.hx` |
| Event System UI (FNF identity + CapCut timeline + gameplay preview + effects browser + inspector) | Done in this session (charcoal theme 73135dd); review wanted. Open: GE-029 camera rotation pivot in preview | `EventSystemState.hx`, `TileBrowser.hx`, `FxIcons.hx`, `PreviewGameplay.hx`, `source/golden/events/*` |
| 3D Studio (Godot/Blender-inspired: GPU viewport, scene tree, gizmos, lights/cameras, materials, glTF/GLB, animation timeline, scripting, play mode, scene save/load, runtime use) | Not started (only the OBJ Model Viewer exists, model3d 15/15) | new files under `source/golden/three/`, `source/golden/editor/` (new state), `render/` |
| Full engine audit → `ENGINE_AUDIT.md` + fixes + regression tests (stability, rendering, memory, mods, assets, audio sync, saving, Windows/Linux, black screens, performance) | Not started. Known lead: in letterboxed windows the mouse is read ~12 px off from where the game draws (see KNOWN_ISSUES) | engine-wide; coordinate before touching shared files |

### Shared task — Chart Editor Esc (implementer: done; reviewer: **Claude B**)

Implemented and tested before the split (commits around `4176e50`): Esc → Editors hub; with unsaved
changes a dialog offers **Yes = save then leave** (asks where if never saved), **No = leave without saving**
(= Discard; autosave backup kept, the saved chart is unchanged), **Cancel = stay**. Esc on the start-up welcome
dialog also returns to the hub. Test: `golden/tests/chart-esc-linux.sh` (26/26 on d110a5e). Code:
`ChartEditorState.hx` (Esc handler near `criticalFailure`), `handlers/ChartEditorDialogHandler.hx`
(`openLeaveConfirmationDialog`). Claude B: please review and record the result here.

## Shared files (change only after telling the other developer here)

- `source/golden/editor/EditorUI.hx` (kit widgets + themes) — used by every Golden editor, the Event System
  and the Chart Editor sidebar. A owns visual changes; B tells A before changing behaviour.
- `source/golden/editor/GoldenEditorState.hx` (base of all Golden editors).
- `golden/tests/lib-editor.sh` (test helpers; every test sources it). Do not edit while tests are running.
- `source/funkin/ui/debug/charting/ChartEditorState.hx` (upstream file, both may touch: keep Golden changes
  marked with `// Golden` comments and listed in `golden/UPSTREAM_CHANGES.md`).
- `project.hxp`, `hmm.json`, `.github/workflows/*` — discuss first. `golden-release.yml` publishes releases.

## Dependencies

- Per-editor Psych layouts (A) depend on the kit in `EditorUI.hx`; the Event System (B) uses the same kit in
  'studio' theme. Theme colours are variables set by `EditorUI.useTheme()`.
- 3D Studio (B) should reuse `GoldenEditorState` only if its Godot layout fits; it may build its own layout
  (it is the exception to the FNF look) but must keep the UI-map ids for tests.
- Any change to the test helper or to window/mouse mapping affects every test (both developers).

## Log (append: date, developer, branch, commits, what, tests)

- 2026-11-29, previous developer, `golden-engine`: b24434e … 2621f53 (see `CLAUDE_HANDOFF.md` §3). Full Linux
  suite + Windows CI results in `REGRESSION_REPORT.md`.

## Next tasks

- Claude A: finish the Chart Editor redesign (§ table) on `claude-a-editors`, then Character Editor (Psych).
- Claude B: review Chart Editor Esc + Event System audio/preview on the current build (manual playback and
  seeking), then start `ENGINE_AUDIT.md`, then the 3D Studio phase 1 (GPU viewport + scene tree + inspector).
