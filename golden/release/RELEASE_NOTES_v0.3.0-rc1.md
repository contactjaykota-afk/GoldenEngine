# Golden Engine 0.3.0-rc1 — Windows x64 (release candidate, DRAFT — not published)

> Draft notes for the next release. It is **not published**: publishing needs the owner's approval, then
> `golden/release/RELEASE_VERSION` is changed to `v0.3.0-rc1` and these notes replace
> `RELEASE_NOTES.md` (the release workflow publishes on that change).

Golden Engine is a modified build of **Friday Night Funkin'** (official FunkinCrew source, FNF v0.8.7)
with a mod manager, visual editors for making mods, Lua/HScript scripting and developer tools. This is a
**release candidate**: everything under "New" was built and tested with automated runtime tests on Linux,
and the Windows build is built, launched and driven on a GitHub-hosted Windows machine, but it has **not
been tested on a Windows PC with a real GPU, speakers and keyboard** (see "Known limitations").

## Download and install

1. Download `GoldenEngine-v0.3.0-rc1-windows-x64.zip` (and the `.sha256` file to verify it).
2. Extract the whole zip to a folder you can write to (for example `Documents\GoldenEngine`). Do not run
   it from inside the zip, and avoid `Program Files` (mods and settings are saved next to the game).
3. Run `GoldenEngine\Funkin.exe`. SmartScreen may warn (not code-signed): **More info → Run anyway**.

`EDITORS.md` (in the zip) explains every editor; `MODDING.md` explains the mod folder.

## New since 0.2.0-alpha

- **New main menu**: a black-and-white scene with BF & GF on a bench, the Golden Engine logo on a slowly
  turning gear, slanted **Story Mode / Freeplay / Editor / Mods** buttons (the selected one turns light and
  shows an arrow) and an **options gear in the top-right corner**. Rain that leans with gusts of wind,
  leaves blown across the screen and butterflies around the bench. From the title screen the menu makes an
  entrance: the title fades out, the landscape glides in, the dark panel sweeps in from the right, the logo
  gear rolls in, the logo and the buttons slide in and the options gear spins into its corner (about 1.4 s;
  ~0.8 s when you come back to the menu).
  - Controls: Up/Down move between the buttons (the gear comes after Mods), Enter opens, hover + click with
    the mouse, the wheel moves the selection, Esc goes back to the title screen. Coming back from a screen
    keeps the entry you left from selected.
  - Credits is hidden by default and can be shown again in the Main Menu Editor; `"theme": "classic"` in
    `data/golden/mainmenu.json` brings back FNF's own menu layout. The pictures are in
    `images/mainmenu/golden` (a mod can replace them).

- **New editors**: **Stage Editor** (Psych-style visual stage building: object list with hide/lock,
  move/scale/rotate with the mouse, characters, camera, background-movement presets, animated props,
  Test Stage; saves normal FNF stage files), **Song Editor** (Freeplay name, artist, album, stars,
  difficulties, preview clip, characters, stage, note style), **3D Model Viewer** (OBJ models drawn by a
  CPU renderer, `Model3DSprite` for scripts — a foundation, not a 3D editor). FNF's own stage editor stays
  as *Stage Editor (FNF)*.
- **Editors hub** grouped into Characters and Art / Level and Gameplay / Story and Presentation /
  Development, with FNF artwork on each card. Esc in an editor goes back to the main menu; the menu music
  stops while you edit.
- **All Golden editors**: plain-language labels (technical names in the tooltips), rows that fit their
  labels, foldable sections with the advanced ones folded.
- **Event System** (the one video-editor-style editor): effect tabs, timeline toolbar (undo/redo, split,
  duplicate, delete, play/pause, snap, zoom, fit), coloured named clips, preview zoom/pan; extra
  characters and stage props per song; swap a character mid-song; *Stage Object Move / Fade*.
- **Animation Studio**: Adobe Animate atlas import that matches the game frame by frame (all 14 FNF atlas
  characters checked, 0 px error); symbols; generated animations (bounce, nod, wave, jump, shake,
  breathe), generated characters, open mouths and automatic talk animations; labelled Tools panel. The
  "AI pose generation" section says plainly that it is **not available** (no AI model is included).
- **Character Editor** (new layout): stage background, animation list, health bar preview, keyboard
  offsets, drag to move, prefix picker, add/remove animations, new character from a sprite sheet,
  library with health-icon thumbnails.
- **Note Skin Editor**: a whole skin from one note image (four directions, colours, receptors with glow,
  holds, note splashes), paint/erase with undo.
- **Main Menu Editor**: move, resize and colour menu entries with the mouse, import your own background,
  logo and button art, rename built-in entries (FNF lettering), Undo/Redo.
- **Game Over Editor**: 70 ready-made assets (retry buttons, titles, backgrounds, overlays) plus your own
  pictures, used by the real Game Over screen.
- **Script Editor**: F1 help, F2 example scripts, Ctrl+Space completion, HScript error check with the
  line marked, find/replace, search all scripts, Output / Problems panel.
- **Mods screen**: Activate / Deactivate first, ACTIVE / OFF badge, other tools under "More tools".
- **Fixes**: scales and transparency values that were cut to whole numbers in editors, resized main-menu
  entries drawn off-centre, Game Over extras drawn behind the character, Game Over Editor thumbnails not
  freed when leaving the editor.
- **Fixes from release verification**:
  - Editors hub: a click or key press made while the hub was still appearing (its first frame takes about a
    second on software rendering) could open the wrong editor, go back to the main menu or be ignored. The
    hub now accepts input only once it is on screen, and quick clicks during a slow frame still count.
  - Main menu: coming back from the Editors hub now keeps "Editor" selected.
  - Main menu: smoother on slow renderers (the background and its light layers are drawn as one picture).
  - The automated test driver used by Windows CI no longer counts one key press twice (real keyboards were
    never affected).

## Testing done for this candidate

Linux x64 (final build, real X11 mouse and keyboard on a virtual display, software OpenGL, 4 CPU cores):
**1268 checks passed, 1 failed** in 5 unit-test groups and 41 runtime test scripts (every editor, gameplay, menus, Lua, MIDI,
Animation Studio, mods). Highlights:

- Main menu audit (all pictures load, intro, weather stays out of the buttons, every entry by keyboard and
  by mouse, back to the menu 30 times, memory flat over 3 rounds, no console errors): 89/89.
- Window sizes 960x560, 1280x720, 1366x768, 1920x1080: menu, intro, Editors hub and every Golden editor
  render (120/120); every menu button, the options gear and Editors hub cards open exactly what was
  clicked with the mouse (104/104).
- Note splashes with **real keyboard input** (X11 key presses at the notes' times): at 960x560, 1280x720 and
  1366x768 37-39 of 40 notes judged sick, splashes for all four directions at fixed spots over the
  receptors (39/39 checks). **At 1920x1080 only 28 of 40 notes were hit** (20 sick, 6 good, 2 bad, 12
  missed): on this GPU-less test machine full-HD software rendering uses 90% of the CPU (69% at
  1280x720), gameplay runs at 36 FPS and the song clock becomes irregular. Needs checking on a PC with a
  graphics card.
- Mods route (automated keyboard): 5/5 runs open the Mods screen; Editors hub opens only the editor that
  was clicked (Character Editor test 6/6 runs).

Windows x64: built on a GitHub-hosted Windows Server 2022 runner; the packaged game is launched there and
driven through the title screen, main menu, Mods screen, a song with Lua, and every Golden editor (Windows
runtime test). The release ZIP is built, extracted into an empty folder and checked file by file in CI.

## Known limitations

- **Not tested on a Windows PC with a real GPU, speakers and a physical keyboard.** Windows testing is a
  GitHub-hosted Windows Server 2022 runner (software OpenGL, no audio device, input generated inside the
  game).
- Shader screen effects (colour grading, blur, glitch, pixelate) are off on software renderers and not
  verified on a real GPU — if they look wrong, set Screen Shaders to Off.
- No AI pose/art generation. The 3D Model Viewer is a viewer and script foundation, not a 3D editor.
- The Chart Editor is FNF's own editor with Golden additions (keys, info panel, MIDI import); its layout
  is unchanged.
- **Main Menu Editor preview still shows FNF's classic layout**, not the new Golden menu. Entry order,
  visibility, renamed labels, custom entries and position nudges do apply to the Golden menu; dragged sizes
  and the classic background/logo settings only apply with `"theme": "classic"`.
- **The crown** above the logo gear in the menu design is not included yet (planned for a later update).
- Esc in the Script Editor goes to the Mods screen, also when it was opened from the Editors hub.
- Window sizes checked: 960x560, 1280x720, 1366x768 and 1920x1080 (other sizes scale the same way but were
  not tested). On a computer without a graphics card (software rendering), 1920x1080 gameplay drops to
  about 36 FPS and note timing suffers; not checked on real graphics hardware.
- The SHA-256 below is the checksum of the ZIP CI built and checked for this candidate. The release
  workflow compiles the game again when it publishes, so the published ZIP's checksum can differ; it is
  shown on the release page (`.sha256` file).
- Not code-signed. Large download (contains the FNF assets).
- See `golden/KNOWN_ISSUES.md` for everything else.
