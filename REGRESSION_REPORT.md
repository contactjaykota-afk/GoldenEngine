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
- **2621f53** (Chart Editor redesign WIP): chart-keys **11/11**; chart-esc and chart-midi were running at
  hand-off (see `golden/tests/results/chartesc`, `chart-midi`). Chart Editor screenshot checked.

## Windows (GitHub Actions, windows-2022)

| Commit | Build | Package check | Automated runtime test | Startup test |
|---|---|---|---|---|
| b24434e | pass | pass | pass | pass |
| d110a5e | pass | pass | pass | pass |

Download of the d110a5e Windows build:
https://github.com/contactjaykota-afk/GoldenEngine/actions/runs/46294141559/artifacts/15323884495
**Not manually tested on Windows.** Commits after d110a5e: check the CI runs.

## Hands-on (screenshots of the running game, Linux)

- Event System: gameplay preview (stage, three characters, strumlines, scrolling notes, splashes, health
  bar with icons, score) while playing; Rain effect dropped on the timeline falls over the gameplay; tile
  browser, timeline, inspector, charcoal theme.
- Chart Editor (2621f53): new sidebar, note inspector, charcoal grid with gold dividers. Inspector editing
  with a selected note **not yet checked**.
- Character / Stage editors: Psych-style kit look. Main menu / Main Menu Editor: earlier in the session.
- Audio: playback code paths run (logs), but the test machine has no audible output — **not listened to**.
