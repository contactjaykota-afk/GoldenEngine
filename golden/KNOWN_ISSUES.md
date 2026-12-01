# Golden Engine — known issues

Severity: **critical** (crash/data loss) · **high** (feature unusable for some users) · **medium** · **low**.
A bug is only marked fixed after its regression test has been re-run.

## Open

### GE-029 — Event System preview: camera rotation turns around the window centre — low
- The preview cameras cover the whole window (zoomed into the preview monitor), so a *Camera Rotation /
  Tilt* effect turns the preview around the window centre instead of the monitor centre. In game it is
  correct. Everything else (zoom, focus, shake, overlays) is framed correctly in the monitor.

### GE-030 — Event System gameplay preview is a bot preview — by design
- The autoplay bot hits every note (all *Sick*), so score, combo and health in the preview are what a
  perfect run gives at that moment; misses are not simulated. The chart itself is never changed.
- Hovering an effects-library tile replaces the preview that is playing (one live preview at a time).

### GE-031 — Psych Engine look: per-editor layouts in progress — medium (in progress)
- Done (Psych floating grey boxes, `golden.editor.PsychBox`): Character Editor (batch 1), Stage Editor
  (Sprite List / Stage / Meta|Data|Object, Camera Target, F1 help, grid checks) and Week Editor (story-menu
  preview + Lock|Week box + Load Week / Story Mode / Save Week) — Windows hands-on 13/13 (batch 2).
- Floating boxes only (generic layout, not yet a Psych-specific layout): Animation Studio, Note Skin, Main
  Menu, Game Over, Mod Asset Manager. Next: Main Menu Editor (Iris-style), new Dialogue Editor, Script Editor.

### GE-037 — Main Menu Editor (Iris layout) and Dialogue Editor not run yet — high (process)
- Batch 3 was checked by the Haxe type-check of the whole game and the unit tests (190/190) only. The user
  asked not to launch the game on their PC; the Windows runtime workflow (GitHub Actions) must be run on
  `claude-b-gameplay-3d`, and nobody has opened these two editors yet. The Windows runtime test now opens both
  (screenshots 08 / 09) and presses P / A / D / W in the Dialogue Editor (step "Check: Main Menu Editor and
  Dialogue Editor ..."). Not verified: the Menu / Add / File
  box, BG Move / Item Move, Test Flash, added images / sprites / overlays in the editor and the real main
  menu (both looks), the flash picture in the game, the Dialogue Editor preview (speaker portrait + speech
  box), A / D / W / S / O / P / Enter, Save, song link (dialogue before the countdown), Test in Song.

### GE-038 — Song Lighting not run yet; Song Editor removed — medium (process)
- Song Lighting (editor + `golden.GoldenLighting` in PlayState) passed the whole-game type-check only. Not
  verified: the stage preview, adding / dragging lights and dark areas, sprite-sheet bulbs swinging, flicker,
  shadows following the characters, saving, Test Song, and the look in game (zIndex order on every stage).
- The Song Editor (Freeplay metadata) was removed at the user's request (2026-11-30); its Linux test
  song-editor-linux.sh was deleted. Song metadata is edited in the JSON files (or the Chart Editor).

### GE-036 — Linux e2e editor scripts use the old editor UI ids — medium (test-only)
- The Character / Stage / Week editor Psych layouts replaced the toolbar, Browser and Inspector ids the Linux
  scripts click (char-editor-linux.sh, stage / week editor scripts, editors3-linux.sh). They need new ids
  (`item:sprites/...`, `button:spritebuttons/Buttons/...`, `tab:stagetabs/...`, `dropdown:week/...`).
  **Not updated, not run.**

### GE-032 — Main Menu Editor test is timing-sensitive — low, test-only
- menu-editor-golden-linux.sh failed once in a full run (a click in the element list right after
  re-layering, during a slow frame, selected the previous row) and passed 21/21 when run again.


### GE-026 — 1920x1080 gameplay timing on software rendering — medium (environment)
- On the GPU-less test machine (4 cores, Mesa llvmpipe), full-HD gameplay uses 90% of the CPU, runs at
  ~36 FPS and the song clock (audio) becomes irregular, so real key presses timed to the chart were hit
  28/40 times (12 missed) vs 37-39/40 sick at 960x560-1366x768. Not seen at smaller sizes; not checked on
  a real graphics card, where rendering does not use the CPU. splash-realkeys-linux.sh reports it.

### GE-023 — Esc in the Script Editor goes to the Mods screen — low
- The Script Editor (opened from Mods or from the Editors hub) returns to the Mods screen on Esc, unlike
  the Golden-kit editors, which return to the main menu / have an *Editors* button. Not changed in this
  release candidate (editor behaviour is kept as it was).

### GE-022 — Crown from the menu mock-up not included — low (planned)
- The crown above the logo gear in the design was not among the supplied pictures; to be added later.

### GE-010 — Camera shader/filter effects render black on software OpenGL — high (mitigated)
- Event System colour grading (openfl ColorMatrixFilter), blur, glitch and pixelate (ShaderFilter) on a
  camera made that camera black under Mesa llvmpipe (test machines and the Windows CI runner). Not
  verified on a real GPU. FNF itself uses ColorMatrixFilter camera filters (RetroCameraFade), so GPUs
  probably work, but this is unconfirmed.
- Mitigation: Options > Golden Engine > Screen Shaders (default Auto = off on software renderers;
  colour grading then uses an overlay approximation, the other three are skipped with a log line).

### GE-016 — No AI pose/art generation — blocked
- Requested: AI that draws new poses of a reference character. No image-generation model or API key exists
  in this build environment, so nothing was implemented or faked. The Studio's *Generate* is rule-based
  (transforms existing parts). A future integration needs a chosen provider and a key.

### GE-017 — Layer folders and FLA compatibility not implemented — medium (symbols done)
- Symbols exist now (part + children as a reusable group, instances kept in sync by *Apply to all
  instances*; instances are copies, not live links). Still missing: layer folders in the timeline and Adobe
  Animate (.fla/.xfl) import/export. FNF Animate *texture atlases* import exactly; Sparrow sheets export.

### GE-020 — Chart Editor redesign: Codename look, zoom, no playbar, Psych keys done; strumline not mid-screen — low (Claude B)
- Done (2026-11-29/30, Windows hands-on): Codename-style layout — purple menubar with File, Edit, Chart, View,
  Song, Note, Audio, Test, Window, Help and Snap / Zoom / Speed controls; 120 px purple band (see-through)
  with song info, big character icons above their lanes, lane name labels under them (click = select that
  side's notes), and time / Step / Beat / Measure / BPM / Time Signature right-aligned; grey checkerboard
  without cell borders, light beat lines, light lane-group lines, dimmer event column, darker area above the
  playhead, white playhead, grey fade left of the grid, dark grey FNF artwork; note minimap on the right edge;
  tabbed drawer (Song / Chart / Events) closed by default; note card only while notes are selected.
- **Grid zoom** (whole workspace: squares, beat / measure lines, notes, sustains, events, selection, playhead,
  ticks, lane labels, waveforms scale together; menus / band / panels do not): 100 % = 40 px squares (Codename
  scale; was 48 px), 50 %–200 %; Z / X, Ctrl+wheel, Ctrl+= / Ctrl+- / Ctrl+0, toolbar - / +, View > Zoom in /
  out / reset; saved in golden-settings.json as `chartGridZoom` (the older time-only `chartZoom` is ignored).
- **Bottom playbar removed** (user request): the grid reaches the bottom of the window. Play / pause = toolbar
  button + Space; start / end / sections / difficulty = Chart menu + Home / End / A / D; time, step, beat,
  measure, BPM, time signature = band; snap = toolbar; seeking = minimap, playhead handle, wheel, keys.
- **No chart auto-save** (user request): no timer backups, none before playtests or on exit; the chart stays
  "unsaved" until File > Save, so the leave dialog still asks. (Upstream wrote backup .fnfc files to `backups/`
  and marked the chart saved.) Existing backups are left alone; the "backup available" prompt can still show
  once for a backup made by an older build.
- **Psych-style charting keys** (Help > Charting Controls): W/S / wheel scroll, A/D previous / next section,
  Left/Right snap, Up/Down move by one snap, Shift 4x, Ctrl+click select, Z/X zoom, **Esc tests the chart from
  the strumline** (was: leave to the Editors hub — now File > Exit / Ctrl+Q; Esc still leaves from the welcome
  dialog), Enter plays from the start, Q/E sustain, Space play / pause.
  **The Linux `chart-esc` e2e test expects the old Esc behaviour and needs updating (GE-035).**
- Not like Codename yet: the strumline sits at the top of the grid area, not in the middle of the screen, so the
  darker "already played" area only shows when the playhead is dragged down.
- Small: two kit labels wrap to two lines ("Scroll speed", "Sustain (ms)"); Chart / Song / Note menus are
  270 px wide, upstream menus stay 160 px.
- Seen once, not reproduced or explained: after toggling fullscreen (F11) and back, the selected note's card
  showed "Up" where the note had been placed as "Down". Watch for it.

### GE-035 — Linux end-to-end tests not re-run after the Chart Editor redesign — medium (process)
- Only Windows hands-on and unit tests ran (see REGRESSION_REPORT.md). chart-keys / chart-esc use keys and
  UI-map ids, chart-midi clicks File (32,18) and the item at (60,95) = "Import MIDI (raw notes)..." — all
  expected to still pass, **not verified**.

### GE-014 — Event System preview has no scrolling notes — low
- The in-editor preview shows the real stage/characters/cameras/effects and characters sing on notes,
  but notes do not scroll; Bot Preview (real gameplay) shows everything.

### GE-015 — Not verified on Windows hardware — high (process)
- Every 0.2.0 feature is runtime-tested on Linux (virtual display, software GL). The Windows build is
  launched and driven on a GitHub-hosted runner (software GL, no audio, in-game input). Physical
  keyboard/GPU/speaker testing on a Windows PC has not been done by anyone yet.

### GE-004 — Windows build launched only on a CI runner — high (see GE-015)
- This environment is Linux-only. `.github/workflows/golden-build.yml` built Windows successfully on
  GitHub's `windows-2022` runner (run 45953618100, commit 8652421, artifact golden-engine-windows-x64).
  Nobody has launched that artifact on Windows yet, so Windows runtime behaviour is UNVERIFIED.
  The artifact can only be downloaded with a GitHub login (Actions tab of the repository).

### GE-005 — Linux toolchain needed local workarounds — low (build environment only)
- lib.haxe.org was blocked here; `golden/scripts/setup-deps-git.sh` installs every dependency from GitHub
  instead. lime's cairo/pixman submodules (gitlab.freedesktop.org) were blocked too and were replaced
  locally by Ubuntu's cairo 1.18.0 / pixman 0.42.2 sources (+ a `config.h` shim and empty
  `pixman-riscv.c`). CI on GitHub runners does not need this.

### GE-006 — File dialogs — mostly resolved (2026-11-27)
- Mod zip import/export and MIDI import are now tested through the real native dialogs (zenity on Linux).
  Windows dialogs (tinyfiledialogs/Win32) remain untested (see GE-004). Original note:
- They use lime's native dialogs; the automated tests cannot drive them. The underlying operations
  (zip import/export, MIDI parse/convert) are covered only partly (MIDI by unit tests; zip import/export
  not yet). Manual test needed.

### GE-002 — "Normal Conductor Update!! are you lagging?" warnings — low
- **Seen in:** upstream; Linux software-rendering test environment during gameplay.
- Logged by `PlayState` when the conductor falls back from audio-time sync. Gameplay continued normally.
  To re-measure on real Windows hardware before deciding whether action is needed.

### GE-003 — Memory usage ~1.1 GB RSS in gameplay — medium (measured, see golden/PERFORMANCE.md)
- Measured by `golden/tests/smoke-linux.sh` (1121–1140 MB). Includes software-renderer texture copies;
  must be re-measured on a real GPU on Windows before optimizing.

## Fixed

### GE-034 — MIDI import put notes at wrong (even negative) times after the first bars — high (FIXED, Claude B)
- `MidiFile.tickToMs` multiplied ticks by microseconds-per-quarter as 32-bit Ints, which overflows after
  ~4300 ticks (about 9 beats at 480 PPQ, ~45 beats at 96 PPQ): every later note landed at a wrong time.
  Found by the new Golden Charter tests. Fixed by doing the maths in Float; regression test in ChartGenTest
  (beat 200 at 120 BPM = 100 000 ms).

### GE-033 — Characters stayed hidden / visible at the wrong time after seeking — high (FIXED, Claude B)
- A *character swap* (or any Character / Stage Object Move-Fade, or note layout change) leaves a lasting
  state. Seeking backward while the Event System was playing kept the original character at alpha 0 (it
  disappeared before its swap); seeking forward while paused, starting playback after a swap, Bot Preview
  and any gameplay started mid-song (`startTimestamp`) skipped the fade without applying it (the character
  stayed visible). A forward seek while playing also fired every skipped note's sing animation at once.
- Fix: `FxRuntime.skipTo` applies finished lasting effects (`charMove`, `propMove`, `layout`) instantly, in
  time order; `EventSystemState.setPlayhead` rebuilds the runtime and the bot's note cursor on every seek,
  also while playing. Separate from the camera fix in 1091d56 (characters cut off by small preview cameras).
- Verified on **Windows 11 (Radeon RX 5500 XT), real mouse / keyboard input**: Bopeebo with an opponent fade
  at 10 s: seek forward while playing (hidden), Home while playing (visible again), seek while paused to 12 s
  (hidden), back to 8 s (visible), play across 10 s (fades), Bot Preview from 24 s in real gameplay (hidden).
  Screenshots w14–w23 in `golden/tests/results/windows/` (local, not in git).

### GE-021 — Main Menu Editor preview showed the classic layout — medium (FIXED, after 0.3.0-rc1)
- The editor now builds its preview with the same code and settings as the game's Golden menu (one menu
  system), so every element can be selected, dragged, rotated, re-layered and given a new picture there.
  The classic FNF layout is still available ("Menu style"). Verified: menu-editor-golden-linux.sh 21/21
  (incl. the saved menu after a restart), editors4 26/26, menu-gameover-import 15/15, menu-mouse 18/18.

### GE-027 — Mouse ignored on the classic main menu, Options rows and the Script Editor file list — high (FIXED, after 0.3.0-rc1)
- These read `FlxG.mouse.screenX/screenY`, which this Flixel version never updates (always 0), so clicks
  were seen at the top-left corner. The classic menu also checked FNF's offset hit box (half an entry
  down-right of the picture) and treated camera movement as mouse movement, so hovering one entry chained
  the selection down the list. All fixed. Verified: menu-gameover-import 15/15, golden-ui 48/48,
  script-editor2 16/16, menu-mouse 18/18.

### GE-028 — Chart Editor Esc went to the main menu without the Editors hub — medium (FIXED, after 0.3.0-rc1)
- Esc returns to the Editors hub (also from the welcome dialog); unsaved changes: Save / Leave / Cancel.
  Verified: chart-esc-linux.sh 26/26.

### GE-024 — Editors hub opened the wrong editor / went back / ignored clicks — high (FIXED, 0.3.0-rc1)
- After entering from the main menu with the mouse, a click or key press made while the hub's first frame
  was still being drawn (~950 ms on software OpenGL) was merged (press and release in one frame), lost or
  turned into an Enter on the selected card. The hub now accepts input only after it has been drawn and
  records mouse-down events itself. Verified: Character Editor test 6/6 runs, every hub test, clicks at four
  window sizes.

### GE-025 — CI test driver pressed keys twice — medium, test-only (FIXED, 0.3.0-rc1)
- The in-game test driver (Windows CI) dispatched key events inside a frame, so menus saw one press on two
  frames and the Mods route opened Freeplay. Events are now delivered between frames like real input.
  Real keyboards were never affected. Verified: Mods route 5/5 on Linux, Windows runtime test.

### GE-018 — Note splashes during real hits — (VERIFIED, 0.3.0-rc1)
- Checked with real X11 key presses (xdotool, at the notes' times): hits judged sick, splashes visible on
  screen for all four directions at fixed spots over the receptors, inside the HUD camera; a 30 fps
  recording shows them. See golden/tests/splash-realkeys-linux.sh.

### GE-019 — Window sizes — (VERIFIED, 0.3.0-rc1)
- 960x560, 1280x720, 1366x768 and 1920x1080: main menu, intro, Editors hub and all Golden editors render
  (resolutions-linux.sh, 120/120); menu buttons, the options gear and hub cards open exactly what was
  clicked with the mouse at each size (resolution-clicks-linux.sh, 104/104).

### GE-013 — Entering a song after the Event System crashed — critical (FIXED, 0.2.0)
- The editor preview used FNF's cached Stage instance and destroyed it on exit; PlayState then reused it.
  Fixed: stages are built/released exactly like PlayState (CREATE / DESTROY events). Regression: the
  Event System and Cutscene tests start real gameplay after the editor.

### GE-012 — Opening the Editors hub also opened the first editor — high (FIXED, 0.2.0)
- The Enter/click that opened the hub was read again (FNF's shared controls report stale presses).
  Fixed: frame-accurate keys, input armed after release, cards open only on press+release on the card.

### GE-011 — Crash when a Golden editor rebuilt its property panel — critical (FIXED, 0.2.0)
- Flixel 6 crashes destroying an FlxInputText inside an FlxSpriteGroup. Fixed in the editor kit (the
  field detaches its input before destroying it). Regression: Animation Studio test (pose switching).

### GE-009 — Game froze at the title screen when no audio output device exists — critical (FIXED)
- Found via the Windows CI runner (which has no audio device) and reproduced on Linux without an audio
  server: looped music "completed" instantly and Flixel restarted it in an endless synchronous loop.
  `FunkinSound.stopped()` now stops looping a sound that restarts more than 8 times in one frame and logs
  "Audio output unavailable". Retested: AutoTest "play" route completes with no audio server.
- Remaining limitation: without an audio device, songs cannot be timed (FNF syncs gameplay to the audio
  clock), so gameplay is not meaningful; menus and editors work.

### GE-007 — A mod with a missing dependency froze startup on a blocking popup — critical (FIXED)
- Upstream PolymodErrorHandler shows a native modal for every per-mod error; with zenity/message boxes
  the game waits. Golden now drops mods with unmet dependencies before loading (reason in the Mod
  Manager) and routes per-mod Polymod errors to the Mod Manager instead of popups. Script error
  popups are unchanged (upstream behaviour). Retested: mods-extra-linux.sh 29/29.

### GE-008 — MIDI import dialog showed empty track rows — high (FIXED)
- Percent widths collapse inside HaxeUI ScrollView; explicit widths now. Retested: chart-midi-linux.sh.

### GE-001 — Black screen on software OpenGL (Mesa llvmpipe) — high (FIXED)
- **Seen in:** upstream FNF itself (not a Golden change); Linux build under Xvfb + Mesa llvmpipe.
- **Symptom:** game runs normally (audio, input, logic, ~56 FPS) but every frame is black, including
  the in-game F3 screenshot. No GL errors are reported.
- **Cause (confirmed with apitrace):** FNF's patched OpenFL compiles every fragment shader with
  `layout(blend_support_all_equations) out` and enables `GL_BLEND_ADVANCED_COHERENT_KHR` when the
  driver advertises `GL_KHR_blend_equation_advanced`. llvmpipe advertises the extension but outputs
  nothing through that path.
- **Who is affected:** software renderers — VMs, remote desktop sessions, CI machines, and possibly
  Windows' "Microsoft Basic Render Driver". Real GPU drivers are not affected.
- **Repro:** run the build with `LIBGL_ALWAYS_SOFTWARE=1` (or on llvmpipe) → black frames.
- **Workaround:** `MESA_EXTENSION_OVERRIDE="-GL_KHR_blend_equation_advanced -GL_KHR_blend_equation_advanced_coherent"`.
  Verified: title, menus, Freeplay, gameplay, pause, game over and Chart Editor all render.
- **Fix:** `golden.render.RendererGuard` hides the extension before the GL context is created when
  the driver is very likely software Mesa (no GPU device node, `LIBGL_ALWAYS_SOFTWARE`, `GALLIUM_DRIVER=llvmpipe|softpipe|swrast`),
  and after context creation disables OpenFL's advanced-blend flags if `GL_RENDERER` names a software rasterizer. Overrides:
  `GOLDEN_SAFE_BLEND=1` forces it, `GOLDEN_ADVANCED_BLEND=1` disables it. Verification: `golden/tests/startup-linux.sh` in CI.
  **Retested 2026-11-27:** `golden/tests/smoke-linux.sh` (no Mesa override set) 22/22 on llvmpipe; log shows
  "Software renderer detected; advanced GL blending disabled (GE-001 fallback)" and all screenshots render.
  Windows "Microsoft Basic Render Driver" not tested (tier 2 only, no Windows machine).


### GE-000 — `-DSONG` / `-DLEVEL` debug boot did not compile (upstream) — low
- `InitState.startGame()` passed a nullable define to a non-nullable parameter (null-safety error).
- **Fix:** default to `bopeebo` / `week1` / `normal`. **Retested:** `-DSONG=bopeebo` build compiles
  and boots straight into Bopeebo.
