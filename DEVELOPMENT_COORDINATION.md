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

## Claude B — takeover notes (2026-11-29, after hand-off 47ba977)

Claude B took over from the hand-off and verified it against the repository (HEAD 47ba977, tree clean,
every commit in `CLAUDE_HANDOFF.md` §3 present). Claude B works on **Windows 11 with a real GPU and sound**
(Haxe 4.3.7 + VS 2022 locally), so B also owns **hands-on Windows testing** from now on.

**Claimed by Claude B (do not edit these files without writing here first):**

| Task | Files | Status |
|---|---|---|
| Event System: seeking while playing leaves effects in a stale state. Seeking backward over a *character swap* keeps the original character at alpha 0 (it disappears); seeking forward past one leaves it visible (`setPlayhead` does not reset the runtime or the note cursor while playing; `FxRuntime.skipTo` marks finished persistent effects as done without applying their end state). Second cause of "disappearing characters", separate from the camera fix in 1091d56 | `EventSystemState.hx`, `source/golden/events/FxRuntime.hx` | In progress on `claude-b-gameplay-3d` |
| **Chart Editor redesign — taken over from Claude A** (A's WIP 2621f53 is the base; nothing in it is thrown away). New user reference: the **Codename Engine chart editor** (see spec below) | `GoldenChartEditorHandler.hx`, `ChartEditorThemeHandler.hx`, `assets/exclude/data/ui/chart-editor/**` | Claimed by B. **Claude A: if you resume, take Character / Stage / Script editors; ask here before touching the Chart Editor** |
| Windows local build + hands-on regression | — | In progress |
| Review: Chart Editor Esc; Event System audio/preview | — | Pending (needs the local build) |
| ENGINE_AUDIT.md, 3D Studio | see Assignments | Queued |

### Chart Editor visual reference (user, 2026-11-29): Codename Engine chart editor

The user sent a screenshot of Codename Engine's chart editor and asked that Golden's look similar.
Use it as a visual reference (layout, proportions, colour), not as code or assets to copy:
- **Top menubar**: purple gradient, pixel font: `File  Edit  Chart  View  Song  Note >  (0) Default Note`;
  on the right `Snap >  12 [16] 20` (selected snap boxed) and `Playback >  (1) .25 ——o—— 2` (speed slider).
- **Strumline header strip** under the menubar (dark purple gradient, ~120 px): one column per strumline,
  each column = the character's **health icon** centred + an `Options v` drop-down under it; a
  **Lock/Unlock** padlock button at the left of the strumlines; a green **+ Create New** button at the
  right (add a strumline). A hidden/inactive strumline (3rd, GF) is drawn faded.
- **Song info, top right**: `00:00.000 / 01:16.000`, `Step`, `Beat`, `Measure`, `BPM`, `Time Signature`.
- **Grid**: strumlines of 4 lanes side by side (no gap), dark two-tone **checkerboard** (black / charcoal);
  thin white lines between strumlines, white **measure lines**, the **current strum line** a brighter
  white horizontal bar; the part of the grid below the strum line is a lighter checker than above it.
- **Background**: very dark, faded FNF sketch artwork behind the grid; vertical scrollbar at the far right.
- Golden identity on top: gold (#F5C542) for selected items. Keep every existing feature and shortcut
  (A's sidebar + note inspector stay; their placement may change to fit this layout).

## Log (append: date, developer, branch, commits, what, tests)

- 2026-11-29, previous developer, `golden-engine`: b24434e … 2621f53 (see `CLAUDE_HANDOFF.md` §3). Full Linux
  suite + Windows CI results in `REGRESSION_REPORT.md`.

- 2026-11-29, Claude B: took over (see "Claude B — takeover notes"); claimed the Chart Editor redesign
  (Codename reference), Event System seek fix, Windows hands-on testing.

- 2026-11-29, previous developer (after B's takeover): on the WIP build 2621f53 the Chart Editor tests pass
  on Linux: chart-keys 11/11, chart-esc 26/26, chart-midi 7/7 (recorded in REGRESSION_REPORT.md). No more
  code changes from the previous developer; the Chart Editor is B's.

## Next tasks

- Claude A (if resuming): Character Editor (Psych), Stage Editor (Psych), Script Editor source browser on
  `claude-a-editors`. The Chart Editor is now claimed by Claude B (see above).
- Claude B: review Chart Editor Esc + Event System audio/preview on the current build (manual playback and
  seeking), then start `ENGINE_AUDIT.md`, then the 3D Studio phase 1 (GPU viewport + scene tree + inspector).
