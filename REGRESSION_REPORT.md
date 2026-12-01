# Golden Engine — regression report

Automated results and hands-on checks are listed separately. "Hands-on" in this project so far means a
developer looking at screenshots of the real running game driven by real X11 input on Linux; **no person
has manually played these builds, and nothing has been manually tested on Windows.**

## Linux (Xvfb, software OpenGL, real X11 mouse/keyboard input from test scripts)

Build: commits **d110a5e / 9fdde22** (2026-11-29). Unit tests: **67/67**.

| Test | Result | Test | Result |
|---|---|---|---|
| startup | 12/12 | smoke | 13/13 |
| autotest | 22/22 | golden-ui | 48/48 |
| mods-simple | 12/12 | mods-extra | 29/29 |
| mod-enable | 23/23 | mod-template | 18/18 |
| freeplay | 11/11 | ghosttap | 7/7 |
| lua | 18/18 | splash-hits | 32/32 |
| chart-keys | 11/11 | chart-midi | 7/7 |
| chart-esc | 26/26 | menu-mouse | 18/18 |
| menu-editor-golden | 16/21, then **21/21** on rerun (timing-sensitive, GE-032) | menu-gameover-import | 15/15 |
| menu-audit | 89/89 | resolution-clicks | 960x560 26/26, **1280x720 17/26**, 1366x768 26/26, 1920x1080 26/26 |
| symbols | 12/12 | ui-kit | 13/13 |
| animstudio | 46/46 | char-editor | 22/22 |
| cutscene | 18/18 | editors2 | 27/27 |
| editors3 | 28/28 | editors4 | 26/26 |
| eventsystem | 32/32 | eventsystem-studio | 25/25 |
| eventsystem-ux | 26/26 | extras | 21/21 |
| gameover-assets | 18/18 | model3d | 15/15 |
| noteskin-gen | 24/24 | script-editor2 | 16/16 |
| script-examples | 13/13 | scripts-presets | 16/16 |
| song-editor | 12/12 | stage-editor | 30/30 |
| studio | 26/26 | studio2 | 18/18 |
| studio3 | 23/23 | | |

Not run in this pass: `profile-linux.sh`, `resolutions-linux.sh`, `splash-realkeys-linux.sh` (long
performance / timing runs; last results in `golden/PERFORMANCE.md`; GE-026 at 1920x1080).

After later commits:
- **73135dd** (FNF colours, tool buttons 26 px): resolution-clicks 1280x720 **26/26** (fixed); Character /
  Event System / Stage editor screenshots checked. Other tests not re-run on this build.
- **2621f53** (Chart Editor redesign WIP): chart-keys **11/11**, chart-esc **26/26**, chart-midi **7/7**.
  Chart Editor screenshot checked.

## Windows (GitHub Actions, windows-2022)

| Commit | Build | Package check | Automated runtime test | Startup test |
|---|---|---|---|---|
| b24434e | pass | pass | pass | pass |
| d110a5e | pass | pass | pass | pass |

Download of the d110a5e Windows build:
https://github.com/contactjaykota-afk/GoldenEngine/actions/runs/46294141559/artifacts/15323884495
**Not manually tested on Windows.** Commits after d110a5e: check the CI runs.

## Windows — local build and hands-on (Claude B, 2026-11-29)

First Golden Engine build on a real Windows PC: Windows 11, AMD Radeon RX 5500 XT, real speakers / audio
device, 1920x1080 desktop, game window 1280x720. Built locally (Haxe 4.3.7, VS 2022): `lime rebuild windows
-64 -release` ~3 min, `lime build windows -release` ~14 min, `Funkin.exe` 94 MB. Source: `golden-engine`
3dc027d + the uncommitted Event System seek fix (now commit on `claude-b-gameplay-3d`).

**Automated (Windows):**
- Unit tests (`golden/tests/unit/run-unit-tests.sh` in Git Bash): **141 passed, 0 failed** (MIDI 30, highlight
  21, voices 11, rig 67, 3D 12).
- In-game AutoTest route `play`: title → main menu → Bopeebo gameplay → done; GL renderer "Radeon RX 5500 XT";
  Bopeebo vocals "separate (player 1, opponent 1)".
- The Linux end-to-end scripts (`*-linux.sh`) need X11 and were **not** run on Windows.

**Hands-on (real OS mouse / keyboard input, screenshots of the game window):**
- Title, Golden main menu, Bopeebo gameplay render correctly on the GPU (framing = stock FNF `mainStage`
  zoom 1.1).
- Main menu → Editor → Editors hub with keys; Event System opened by clicking its card.
- Event System on Bopeebo: stage, three characters, strumlines, notes, health bar, score in the preview.
  Play / pause / Home / ruler seeks; playhead matches wall-clock time within screenshot latency
  (e.g. 3.0 s played from 12.063 s → paused at 15.061 s); character visibility correct after every seek
  (GE-033); Bot Preview from the playhead into real gameplay.
- **Audio output measured** with the Windows session peak meter of `Funkin.exe` (no listening):
  gameplay peak 0.263 (sound in 60/60 samples), Event System playing 0.259 (60/60), paused 0.000 (0/40).
  **Not done: a person listening for vocal / instrumental sync.**
- Not yet tested on Windows by hand: the other editors, Chart Editor, mods screen, options, 1920x1080 window.

## Windows — Chart Editor redesign + Golden Charter (Claude B, 2026-11-29)

Same PC; local `lime build windows -release` (incremental ~2 min) of `claude-b-gameplay-3d` + this change.

**Automated:** unit tests **190 passed, 0 failed** (MIDI 30, **ChartGenTest 49** new, highlight 21, voices 11,
rig 67, 3D 12). ChartGenTest builds MIDI files byte by byte (verse with a repeated riff, quiet part, 2
silent measures, 16th-note chorus with chords and long notes, triplets; a 120 → 180 BPM + 4/4 → 3/4 file) and
learns from the 27 base-game songs (166 charts). It checks: every note is on a real onset, nothing in silence,
no stacked notes, no jacks faster than 1/2 beat, holds end before the next note, density and 1/16 runs rise
Easy → Expert, chords at the learned rate, call and response (opponent first, camera cues alternate),
repeated music repeats its pattern, all 4 lanes used, deterministic seeds, tempo change, GE-034.
Learned style (per side): notes/beat 1.19 / 1.45 / 1.71 / 1.90 and fast-gap share 0.10 / 0.17 / 0.32 / 0.46
for Easy / Normal / Hard / Expert (Expert = FNF "nightmare").

**Hands-on (real mouse / keyboard, Windows file dialogs, screenshots w42–w57):**
- Layout at 1280x720 and 1920x1080 (F11 fullscreen): menus File, Edit, Chart, View, Song, Note, Audio,
  Test, Window, Help; Snap / Speed in the toolbar; band with song / difficulty, icons above the lanes,
  time / step / beat / measure / BPM / time signature; drawer tabs; note card appears on selection. No overlap
  or clipping found except two wrapped labels (GE-020).
- Placing a note, selecting it, note card edits (sustain +), toolbar Snap (synced with sidebar / playbar),
  Speed slider (synced with Audio > Playback Speed), Space and playbar play / pause.
- Golden Charter with the user's `justplay.mid` (160 BPM, 104 notes, 1 vocal track): Chart > Generate from
  MIDI and Ctrl+Shift+M → file dialog → Generate dialog (track roles, difficulties, options, preview) →
  Easy 60 / Normal 72 / Hard 76 / Expert 76 notes, holds, 4 camera cues, BPM 160 applied; difficulty switching
  Normal → Hard → Expert ("expert" added to the song); Ctrl+Shift+R regenerate (seed 2: same rhythm, new
  lanes); File > Save Chart As → `.fnfc` with easy / normal / hard / expert, holds, FocusCamera events;
  Playtest of Expert in real gameplay: generated notes scroll, camera follows the cues.
- **Not done:** listening (the MIDI has no audio; the playtest used Bopeebo's audio); only one real MIDI
  available (other tempos / rhythms covered by the generated test MIDIs); grid zoom (not implemented); the
  other 10 Golden editors with the new kit palette; Linux e2e (GE-035).


## Windows — Chart Editor: Codename look, zoom, no playbar, Psych keys, no auto-save (Claude B, 2026-11-30)

Same PC, local `lime build windows -release` of `claude-b-gameplay-3d` + this change. Screenshots w60–w88.

**Hands-on (real keys / mouse, Bopeebo):**
- 1280x720 and 1920x1080 (F11): no bottom bar, grid to the bottom edge; grey checkerboard, beat / lane lines,
  120 px band with icons, lane labels and time / step / beat / measure / BPM / time signature; minimap on the
  right; drawer closed by default (">" tab opens it).
- Zoom with Z / X and Ctrl+- / Ctrl+= / Ctrl+0 (log: 100 → 125 → 150 → … → 75 → 100 %): squares, notes,
  sustains, events, ticks and lane labels scale together; a note placed by clicking at 75 % lands in the
  clicked cell (note card: Up, player, 600 ms) and stays there at 100 %; the song position stays after zooming
  (fixed: the scroll ease target was not rescaled).
- Keys: D, D, A → measure 2; Down x2 → step 16 → 18 (1/16 snap); Help > Charting Controls; Esc → playtest from
  the strumline, not paused (fixed: the playtest opened on Esc press and the same press paused it; now on
  release); toolbar play button plays (shows "||"), Space play / pause.
- Bopeebo "Daddy Dearest disappears": caused by Claude B's leftover test mod `mods/seektest` (opponent fade at
  10 s) in the local build folder — moved out; test settings (`editorTarget`) restored.
- **Not done:** Linux e2e (GE-035; `chart-esc` needs the new Esc behaviour); auto-save removal checked in code
  and by the absence of new backups only; the opponent-vocals report was not reproduced (no change).

## Windows — Psych-style Stage / Week editors, floating kit (Claude B, 2026-11-30, batch 2)

Same PC, local `lime build windows -release`. Screenshots r01–r09, q10–q12 (golden/tests/results/windows, not
in git).

- Stage Editor 1280x720 and 1920x1080: opens; Sprite List selects stageFront → Object tab with its
  properties; Move Up, Duplicate, Delete, New > Colour box, Data tab camera-offset stepper, Camera Target
  click (camera view on bf), Show Grid check, F1 help — all PASS. Fixed: Object-tab rows drew below and
  under the tab box (group `visible` setter re-showed hidden rows; draw order).
- Week Editor: opens (new week), Add song (blammed), Load Week week2 (preview SPOOKY MONTH / WEEK 2 /
  tracks), Lock tab — PASS; 1920x1080 screenshot checked.
- Animation Studio, Note Skin, Main Menu: open in the floating layout (q10–q12). Game Over and Mod Asset
  Manager were not re-opened after the last layout change (the user stopped local runs on their PC); the
  GitHub Windows runtime test opens the Game Over and Week editors.
- Linux e2e: see GE-036 (Linux editor scripts need the new ids).

## Main Menu Editor (Iris) + Dialogue Editor (Claude B, 2026-11-30, batch 3) — NOT RUN

- Automated only: Haxe type-check of the whole game (`haxe check.hxml`, no errors), unit tests 190/190.
- Not run on Windows or Linux (the user asked not to launch the game on their PC; GitHub Actions run
  pending). See GE-037 for the list of unverified behaviour.

## Hands-on (screenshots of the running game, Linux)

- Event System: gameplay preview (stage, three characters, strumlines, scrolling notes, splashes, health
  bar with icons, score) while playing; Rain effect dropped on the timeline falls over the gameplay; tile
  browser, timeline, inspector, charcoal theme.
- Chart Editor (2621f53): new sidebar, note inspector, charcoal grid with gold dividers. Inspector editing
  with a selected note **not yet checked**.
- Character / Stage editors: Psych-style kit look. Main menu / Main Menu Editor: earlier in the session.
- Audio: playback code paths run (logs), but the test machine has no audible output — **not listened to**.
