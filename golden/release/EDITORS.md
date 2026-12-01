# Golden Engine 0.3.0-rc1 — Editors guide

Open them from **Main menu → Editors** (Developer Mode; you are asked to turn it on). The Editors list
groups them by what they are for: **Characters and Art** (Character Editor, Animation Studio, Note Skin
Editor), **Level and Gameplay** (Stage Editor, Chart Editor, Event System — also makes cutscenes), **Story and
Presentation** (Week, Song, Game Over and Main Menu editors) and **Development** (Script Editor, 3D Model
Viewer, Mod Asset Manager, FNF's classic tools). Arrows move within and between the columns.

Properties panels use plain names (Transparency, Background movement, Rotation point, Smooth animation,
Position fix…); hover a label to see the technical name and what it does. Click a section header to fold
or unfold it; advanced sections start folded. Every Golden editor
has the same layout: **toolbar** (top), **browser** (left, with search), **preview / workspace**
(middle), **properties** (right), status bar (bottom).

Common controls in all Golden editors:

| Key / mouse | Action |
|---|---|
| Ctrl+S | Save into the target mod (also works while typing in a field) |
| Ctrl+Z / Ctrl+Y | Undo / redo |
| Esc | Back to the **main menu** (asks first if there are unsaved changes); the *Editors* toolbar button goes back to the Editors list |
| Mouse wheel over the workspace | Zoom · middle/right drag (or Space + drag) = pan |
| Ctrl + - / Ctrl + = | Zoom out / in |
| "Mod:" button (toolbar) | Choose which mod folder the editor saves into |

The main-menu music stops while an editor is open and starts again on the main menu.

Editors never change the base game files. They save into the **target mod** (shown in the toolbar);
the mod must be enabled (Main menu → Mods) for the game to load what you made.

## Character Animation Studio
Animate characters from separate body-part PNGs, without Adobe Animate.

- Opens with **Boyfriend**, imported from the game's own Animate atlas (his real pieces: head, face,
  body, arm, mic hand, plus the drawings swapped per frame) with his real poses and animations.
  "Restore default Boyfriend" (Projects) brings him back; "Goldie" is a drawn example; "New empty
  character" starts from nothing.
- **Import PNG folder…** / **Import PNGs…**: same-size PNGs are treated as layers of one drawing and keep
  their positions; a `positions.json` (`{"Head.png": [x, y]}`) is used when present; otherwise parts are
  placed by name (Head, Body, LeftArm…) and you drag them into place in the *Setup pose*.
  Parts are auto-rigged by name (arms/head to body, hands to arms, face/eyes/mouth to head).
- **Browser**: Setup pose, Body Parts, Poses (Idle, Dance, Sing LEFT/DOWN/UP/RIGHT, Miss, Special,
  custom folders) and Animations, all with thumbnails; Presets; Projects; Import.
- **Exact import check**: when an Animate-atlas character is opened (Boyfriend, or *Open in Animation
  Studio* from the Character Editor), every frame of every animation is compared with the original atlas
  (where each drawing lands and which drawing is shown) and the result is logged. All 14 FNF atlas
  characters (BF, GF, Dad, Pico, Darnell, Nene, Monster, Mom car, Otis…, 2,000+ frames) match with
  0 px error. Animate colour effects on instances are not imported.
- **Tools panel** (left of the workspace, like Animate's): Select, Rotate, Scale, Pivot, Hand, Zoom,
  Brush, Eraser, with their keys.
- **Talking**: a *talk* animation is made automatically when a character is imported (PNG parts, the
  default Boyfriend, or an atlas character). It uses an open-mouth drawing it finds (a mouth part's
  variant, or the face drawing the character uses while singing) or draws one. *Generate open mouth*
  (part properties) draws an open mouth as a new drawing of a mouth, face or head part; repaint it with
  the Brush if you like.
- **Generate animation** (Presets): Bounce, Nod, Wave, Jump, Shake, Breathe, built from the parts' roles
  and fully editable on the timeline.
- **Generate a character** (Setup pose properties, or Presets): a new character made of generated body
  parts in the colours you pick (skin, clothes, pants, hair, shoes), with poses and FNF animations.
- **Workspace**: click a part to select it. Handles: circle = rotate, square = scale, pink cross = pivot
  (drag with the Pivot tool or Alt). Tools: V select/move, R rotate, S scale, P pivot, H pan, Z zoom.
  Arrow keys nudge (Shift = 10), [ / ] rotate, PageUp/PageDown change layer order, F frames the
  character, Ctrl+C / Ctrl+V copy/paste a part's transform.
- **Poses**: click a thumbnail to load it, edit any part. *Save as new pose* keeps the original;
  *Revert*, *Duplicate*, *Delete*, *New folder*, *Export pose* (`.pose.json`) / *Import pose*.
- **Timeline** (bottom): one row per part (yellow square = visible), keyframes per part, playhead.
  Editing a part on a frame creates a key (auto-key). K = key (Shift = all parts), Delete = remove key,
  Ctrl+D = copy keys to the next frame, drag a key to move it, click/drag the ruler to scrub,
  `,` / `.` step frames, Enter play/pause, O onion skin (frames before/after and opacity in the
  properties). Keyframes interpolate linearly; image swaps (variants) switch at the key.
- **Tweens**: select a part (or none = all parts) on a keyed frame and choose *Tween (key at frame)*:
  linear, quad/cube/sine in/out/in-out, back, elastic, bounce, or *hold* (no tween, frame by frame).
- **Fixing artwork**: Paint (B) and Erase (E) tools draw on the selected part's image (or the variant
  shown); brush colour/size in the properties; *Undo stroke* (paint strokes have their own undo).
- **Face**: give a part variants (*Add variant*: open mouth, closed eyes…) and key the *Variant*.
  Presets *Blink* and *Talk* build those animations.
- **Generate** adds the missing standard poses/animations (idle, sing, miss, hey, death) as editable
  starting points; it never overwrites existing ones (*Regenerate all* does, after asking). Results
  depend on how the parts were drawn; adjust them by hand.
- **Sprite sheets**: *Frame spacing* sets the gap between packed frames. *Add to existing sheet…* takes a
  Sparrow PNG (with its XML next to it), keeps all its frames and adds this project's animations
  (prefixes `golden <animation>`; numbered if the name is taken), repacked into one sheet: with
  *Replace original* the files are overwritten after a timestamped `.bak` copy, otherwise
  `<name>-golden.png/.xml` is written next to them.
- **Symbols** (like Animate graphic symbols): select a part, type a *Symbol name* and *Make symbol*: the
  part and its children become a reusable symbol (Browser > Character > Symbols). Click the symbol to
  place another instance (under the selected part, or next to the first one). Instances are normal parts
  you can pose and key; *Apply to all instances* copies an edited instance's images, pivots and inner
  layout to the symbol and every other instance (their placement and keys are kept). *Delete symbol*
  removes it from the library (placed parts stay). Instances are copies kept in sync by that button,
  not live links.
- **Open from the Character Editor**: *Open in Animation Studio* opens the character's saved Studio project,
  or imports an Animate-atlas character (like BF) as editable parts. Sparrow characters are whole-body
  drawings per frame and cannot be split automatically.
- **Properties order**: Character, the selected **body part** (everyday transform first; role, parent,
  drawing/variant, tint and rotation point under the folded *Part details*), Symbol, Pose / Animation,
  **AI pose generation** (its own section), Onion skin, Paint / erase, Sprite sheet export.
- **AI pose generation is not available**: no image-generation model or API is included or reachable in this
  build. *Generate* is rule-based (it moves and rotates the parts you have); it does not draw new art.
- **Export** writes a normal FNF character into the mod: `images/characters/<id>.png/.xml`
  (several sheets for big characters, FNF "multisparrow"), `data/characters/<id>.json` and a health
  icon from the head (`images/icons/icon-<id>.png`). **Test Play** exports and plays a song with the
  character as the player (F9 returns).
- Projects are saved in `mods/<mod>/golden/animstudio/<id>/` (project.json + parts/) and reopen from
  *Projects*. Custom keys: create `golden-animstudio-keys.json` next to the mods folder, e.g.
  `{"rotate": "E", "play": "SPACE"}` (actions: move, rotate, scale, pivot, pan, zoom, play, prevFrame,
  nextFrame, firstFrame, lastFrame, key, deleteKey, onion, layerUp, layerDown, rotLeft, rotRight, focus).

## Event System (replaces the Camera Editor)
Golden Engine's song editing workspace (FNF black, charcoal and grey with gold accents), laid out like a video
editor:

- **Preview monitor** (centre): the song's **real gameplay**: the stage, Boyfriend, the opponent and
  Girlfriend, FNF's own strumlines with the chart's notes and sustains scrolling, note splashes and hold
  covers, the health bar with both icons, the score and the *Sick!*/combo pop-ups. Press **PLAY** (or
  Space): an autoplay bot hits every note for both sides, the characters sing, and the instrumental and
  vocals play together, from the first note to the end of the song. Everything follows the playhead:
  pause, scrub or jump anywhere and the preview shows that exact moment. Effects play in it as they will
  in game. Under the monitor: the time, bar/beat/BPM, start / step / **PLAY-PAUSE** / step / stop, and
  **Game view** (F) and zoom **- / +**. Wheel zooms, right/middle drag pans.
- **Select and move things in the preview**: click a character or a stage object and drag it. This adds
  a *Character Move* / *Stage Object Move* effect at the playhead (or adds to the selected one); a
  selected text or image effect is dragged to a new screen position; extra props move directly. A gold
  frame shows what is selected.
- **Asset browser** (left): a category rail (**All, Camera, Effects, Text, Characters, Stage, Audio,
  Presets**) and picture tiles with icons in the colour of the track they land on, a search box and
  folding sections. Click a tile to add it at the playhead, or drag it onto a track to drop it at that
  time.
- **Effects tab**: the effects library, CapCut-style: **Camera Effects** (shake, zoom, bounce,
  rotation, tilt, focus, movement), **Screen Effects** (flash, fade, vignette, darkness, blur, chromatic
  aberration, colour grading, glitch), **Lighting Effects** (red / blue lighting, spotlight, flickering
  lights, light pulses, screen glow), **Visual Effects** (particles, smoke, sparks, rain, snow,
  distortion, static, VHS) and **Transition Effects** (fade in, fade out, crossfade, glitch, flash and
  blackout transitions). Resting the mouse on a tile shows what it does and its duration and plays it
  once in the preview (not added); Shift+click also previews. Every library effect becomes normal event
  data (its settings stay editable), is saved with the song and runs in game; no Lua needed.
- **Inspector** (right): what is selected, with its icon, track and time; *Timing* (start, duration,
  **Start / End at playhead**), then its properties with sliders for ranged values, colour pickers
  (swatch, hex, quick colours) and drop-down lists (click the value). Nothing selected: song, difficulty,
  keyboard keys, extra characters and props.
- **Timeline** (bottom): tracks **Camera, Character Animation, Character Movement, Screen Effects,
  Overlays, Text, Stage Objects, Note Layout, Audio, Scripts**, then **Player notes, Opponent notes,
  Chart events**. Clips are coloured per track with their icon and name; overlapping clips stack in
  lanes; the selected clip has a gold outline. Drag a clip to move it, drag its end to change its
  duration; click a track name to fold / unfold it, its lock to lock / unlock it; click the ruler to
  scrub (gold playhead); Ctrl+wheel zooms around the mouse, wheel / the scrollbar scrolls, Shift+wheel
  scrolls the tracks; **Snap**: beat / step / 0.1 s / off. Toolbar: **Undo, Redo, Split** (S), **Dup**
  (Ctrl+D), **Del**, **+Event** (an FNF chart event), **Fit**, **Zoom -/+**. Ctrl+C / Ctrl+V copy a clip
  and paste it at the playhead. **Drag the bar above the timeline** to make it taller or shorter.
- Old event files (tracks Zoom, Shake, Flash, Color, Screen FX, Characters) open with their effects
  moved to the new tracks.

- Pick the song/difficulty in the properties (nothing selected). Its chart (notes, sustains, FNF
  events), characters and stage load; the preview shows the real stage and characters.
- Player notes, Opponent notes and Chart events start **locked** (click the lock in the track header
  to unlock them).
- Add effects from the browser: click = at the playhead, or drag onto the timeline. Effects: camera
  focus/zoom/bop/rotation/drift/shake, flash (respects reduced flashing), fade, colour grading
  (brightness, contrast, saturation, hue, exposure, temperature, tint, sepia, invert + 10 grade
  presets), vignette, cinematic bars, blur, glitch/RGB split/VHS, pixelate, image overlays, text (fonts,
  outline, animations, 10 style presets, layers incl. behind characters), jumpscares, character
  animation/move/fade, note layout (middle scroll, swap, offset — the notes follow), scroll speed,
  sound effects, Lua calls. Presets combine several editable effects.
- Unlocked notes can be dragged, retimed, re-laned (Up/Down), resized (sustain), duplicated and
  deleted; the gameplay preview shows the change at once. *+Event* adds an FNF chart event; its value is
  editable as JSON.
- **Extra characters and stage props** (song properties, nothing selected): *Add character* puts any
  character on the stage (feet position X/Y, scale, flip, in front of / behind the main characters,
  shown from Start to End ms, optionally *Sings with* the player or opponent: it copies their sing
  animations); *Add prop* places an image from `images/` (position, scale, angle, alpha, scroll factor,
  layer, show window). They appear in the preview and are spawned by the real game.
- **Swap a character mid-song**: choose *Swap who* (player / opponent / girlfriend) and a *New character*,
  move the playhead and press *Swap at playhead*: the new character appears where the old one stands from
  then on (singing with the same side) and the original fades out. It is made of an extra character and a
  Character Move / Fade effect, both editable.
- **Stage Objects** tab: *Stage Object Move / Fade* moves, resizes, turns, shows or hides a stage object
  over time (its Stage Editor name, e.g. `stageBack`) or an extra prop (its image name).
- *Convert to chart event* turns a camera focus/zoom/bop/animation/speed effect into the FNF event.
- **Bot Preview** saves and plays the real song with Bot Play from the playhead (practice + bot:
  no scores are saved); F9 returns. *Validate* lists missing images/sounds and conflicting effects.
- Saved non-destructively: effects → `data/golden/events/<song>.json`; note/event edits → a copy of the
  chart in the mod (`data/songs/<song>/<song>-chart.json`). **Reset to Original** deletes both.
- Scripts: *New Lua event script* creates `scripts/events/eventN.lua`; drag it onto the timeline to call
  its `onEvent` at that time. *Open Script Editor* edits Lua/HScript files (Haxe scripting is FNF's
  HScript through Polymod, `.hxc` files).

## Stage Editor
Build FNF stages with the mouse (layout in the spirit of Psych Engine's stage editor). It saves a normal
FNF stage file, `data/stages/<id>.json`, into the target mod, so songs using that stage id get it; the
preview is a real FNF stage with real characters, built from the same data the game reads.

- **Left: hierarchy.** Characters, then objects front-to-back, in folders (Background / Middle Ground /
  Foreground + your own: *Create folder*, then *Folder* in an object's properties). Click to select.
- **Middle: preview.** Click an object to select it (Shift+click = several), drag to move (all selected
  objects move together), drag the yellow corner square to scale, drag the blue top handle to rotate
  (Shift = 15° steps). A click inside the selected object keeps dragging it even if something is drawn
  over it. Wheel = zoom, right/middle drag or Space + drag = pan. **Grid** (G) and **Snap** (N, 50 px).
  **Camera View** (C) / *Focus BF / Opp / GF* frames the preview like the gameplay camera and draws the
  camera's view (blue box); *Reset view* (Home) frames everything.
- **Right: properties**, in sections: **Object** (name, image, position, size, rotation, transparency,
  visible, layer order, duplicate/delete/reset), **Background movement** (parallax presets), **Animation**,
  and **Advanced** (folded: scale X/Y, scroll factors, smoothing, mix mode, flips, tint, lock, folder).
  Characters: **Character**, **Camera**, **Advanced**. H hides / shows and L locks the selection. In detail:
  name, image (or colour for a colour box), X/Y, scale X/Y or width/height in
  pixels, rotation, opacity, *Reset transform*; visible, locked (ignores the mouse), layer (*Bring forward*
  / *Send back*, PageUp/PageDown), smooth (antialiasing), blend mode, flip X/Y, tint; parallax scroll X/Y
  with presets (Static 0, Far 0.3, Slow 0.6, Normal 1, Fast front 1.3); animations (sheet type
  Sparrow/Packer, dance every N beats, per animation: name, prefix, frame rate, loop, offsets, *Play*;
  starting animation).
- **Adding objects** (properties with nothing selected): *Import images...* copies PNGs into
  `images/stages/<stage>/` in the mod (a Sparrow XML next to a PNG makes it animated, one animation per
  frame prefix); *Add existing image* by key (e.g. `stageback`); *Add colour box* (a solid rectangle).
  New objects appear in the middle of the view, behind the characters.
- **Characters** (bottom bar or hierarchy): select Boyfriend / Opponent / Girlfriend and drag them or type
  X/Y (feet position), scale, opacity, rotation, scroll; *Reset position*; *Preview character* only changes
  who is shown in the editor. **Camera**: default camera zoom of the stage and each character's camera
  offset, with *Preview camera*. (FNF has no stage camera bounds; songs and events move the camera.)
- **Edit**: Ctrl+Z/Y undo/redo, Delete, Ctrl+D duplicate, Ctrl+C/Ctrl+V copy/paste, arrows nudge
  (Shift = 10). **File**: *New*, *Load stage* (any stage in the game or mods), *Save* (Ctrl+S), *Save As*
  (new id). **Test Stage** saves and plays Bopeebo on this stage (F9 returns to the editor).
- Hidden objects are left out of the stage file (so the game does not show them) and kept, with folders,
  locks and preview characters, in `golden/stageeditor/<id>.json` in the mod.
- FNF's original stage editor is still available as *Stage Editor (FNF)*.

## Cutscenes (in the Event System)
There is no separate Cutscene Editor: open the **Event System**, pick the song and press **Cutscene** in
the toolbar. The timeline then holds the cutscene that plays **before the song's countdown** (Enter skips
in game), with the same effects (images, text, character animations, camera, sounds, fades). Set the
length and "Play before the song" in the properties. Saved as `data/golden/cutscenes/<song>.json`.
**Song Events** switches back to the song's own timeline (unsaved changes are asked about first).
Videos still play as before (FNF video cutscenes and the video effect).

## Character Editor
Opens any character (base game, mods, Studio exports) as the real game character, standing on the Main
Stage where Boyfriend stands (*Stage background* can be turned off). Over the preview: every animation
with its offsets (the current one marked), the current animation's name in big letters, a health bar
preview with the character's icon, and the controls: **W/S** previous/next animation, **Space** play,
**arrows** animation offset (Shift = 10), **drag** the character to change its position offset,
**E/Q** zoom, **I/J/K/L** move the camera.

- **Character** tab: name, image file (+ *Reload image*), health icon, sing time, flip X, scale, pixel (no
  antialiasing), position and camera offsets, health bar colour (hex or red/green/blue, *Colour from icon*
  picks the icon's main colour, *FNF default*).
- **Animations** tab: pick an animation; prefix (typed or picked from the frame prefixes found in the
  sheet's XML), frame indices, frame rate, loop, offsets, *Apply (reload)*, *Remove*; **Add animation**
  from any prefix in the sheet (the name is suggested: idle, singLEFT…).
- **New** tab: **New character from a sprite sheet** (Sparrow PNG + XML): the files are copied into the mod
  (`images/characters/<id>.png/.xml`) and the animations are named from their frame prefixes (idle,
  singLEFT/DOWN/UP/RIGHT, …miss, hey, death); then adjust offsets and save. *Save As* saves a copy under a
  new id.
- Saves a copy into the mod (`data/characters/<id>.json`); health colours go to
  `data/golden/healthcolors.json`. The preview uses unsaved edits without writing files (they are dropped
  when you leave without saving). *Test Play* plays a song with the character (F9 returns).

## Game Over Editor
**Asset library** (left, with thumbnails), for when you would rather not draw: 36 **retry buttons**
(RETRY, RETRY?, TRY AGAIN, PRESS ENTER, ONE MORE TIME, CONTINUE? in FNF's bold menu font, gold, red, a red
button, neon and pixel styles), 18 **titles** (GAME OVER, YOU DIED, BLUE BALLED…), 10 **backgrounds**
(gradients and spotlights) and 6 **overlays** (vignettes, scanlines, film grain, cinema bars, cracked
screen). Click one to use it in the current setup; it is written into the mod as
`images/gameover/library/<name>.png`. *Import retry... / title... / overlay... / background picture...* use your own PNGs (copied to
`images/gameover/custom/`). The setup's *Pictures* section has the retry button (X, Y, size;
it pulses in game), the title (Y, size) and the overlay (opacity); your own images work there too.

Opens with the **default setup** ready to edit: character, music (`music/<key>.ogg`, *Import music…*
copies a file there), retry music, death sound, background colour/image, camera zoom, text. Each asset
has a *Remove* button (back to FNF's). *New Setup* adds more setups; turn on **Per-song setups** and
*Assign* them to songs. *Play Death* / *Retry* preview. Saved as `data/golden/gameover.json`, used by the
real Game Over screen.

## Song Lighting
Light a song's real stage (with its characters). **Darkness** dims the whole stage in a colour.
**Dark areas** are rectangles with soft edges, behind the characters (only the background goes dark) or in
front of them. **Lights** are soft glows: fixed, following a character (*Glow on Boyfriend / Opponent*), or
hanging from a **sprite sheet** such as a light bulb (*Add Light > Light bulb (sprite sheet)...*; a PNG, plus
its Sparrow XML if animated): the glow sits at the bulb's lower end and follows its **swing**; lights can
**flicker**. **Shadows** under Boyfriend, the opponent and Girlfriend follow their feet. Drag lights and dark
areas on the stage (yellow corner = resize). *Test Song* saves and plays the song (F9 returns). Saved as
`data/golden/lighting/<song>.json`; the song applies it in game. (The old Song Editor card was removed:
Freeplay name / artist / album / difficulties are set in `data/songs/<id>/<id>-metadata.json`.)

## Dialogue Editor
Writes FNF conversations (`data/dialogue/conversations/<id>.json`) with a live preview of the real speaker
portrait and speech box. Psych keys: **A / D** previous / next line, **W / S** speaker animation, **O**
remove the line, **P** add a line after it, **Enter** next page. The *Dialogue Line* box sets the character,
the typing speed, the box (and *Angry Textbox* when the box has an angry animation), the box animation and
the text (`|` splits pages). The *Conversation* tab sets the file name, background colour, music, ending
and **Play before song** (`data/golden/songdialogue.json`): the dialogue then plays before that song's
countdown (optionally only in Story Mode). *Test in Song* saves and plays it.

## Week Editor
Story Mode weeks (`data/levels/<id>.json`): name, title graphic, background (colour or image), menu
characters, songs (add / remove / reorder), visibility and an unlock requirement (another week must be
beaten; `data/golden/weeks.json`). Live story-menu preview. *Open Story Mode* saves and opens it.

## Note Skin Editor
**Make a skin from ONE note image:** *Import note image...* (a PNG of one arrow; white/grey colours best),
say which way *the arrow points*, set the four note colours (FNF's by default) or *Keep the image's
colours*, and the glow strength. The editor generates the four directions, coloured notes, receptors
(grey static, darker pressed, a 4-frame glowing confirm), hold pieces + ends and **note splashes** (two
4-frame bursts per direction; *Press / Confirm* also shows them). *Press / Confirm* shows
the receptors static / pressed / glowing. **Draw on the skin:** pick the brush or eraser, a colour and a
size and paint on any receptor, note or hold in the preview (*Undo stroke*); *Generate skin* again to
start over. Saving packs everything into normal FNF sheets in the mod
(`images/notestyles/<id>/notes.png/.xml`, `strumline.png/.xml`, the 8-column `hold.png`,
`splashes.png/.xml`) and points the
note style at them; the separate parts are kept in `golden/noteskins/<id>/parts/` so you can open and
repaint the skin later.

New skins start from an existing note style. Edit name/author/fallback, per-direction **colours**
(applied in gameplay), texture paths, scales and animation prefixes; *Import … texture* copies a Sparrow
PNG + XML into the mod. Preview of all four directions (*Press / Confirm* toggles receptors).
*Use in song* writes a copy of the song's metadata into the mod with the new style. Saved as
`data/notestyles/<id>.json` (+ `data/golden/notecolors.json`).

## The main menu (Golden look)
The game's main menu: a black-and-white scene (BF & GF on a bench, rain, wind-blown leaves, butterflies),
the Golden Engine logo on a turning gear, and the buttons **Story Mode, Freeplay, Editor, Mods**. The
**gear in the top-right corner opens Options**.

| Key / mouse | Action |
|---|---|
| Up / Down | Move between the buttons (the options gear comes after Mods) |
| Enter | Open the selected entry |
| Mouse | Hover a button to select it, click it to open it; the wheel moves the selection |
| Esc | Back to the title screen |

Coming back from a screen keeps the entry you left from selected. From the title screen the menu plays a
short entrance (about 1.4 s); it does not block input. Credits (and custom entries) can be turned on in
the Main Menu Editor. The pictures are in `images/mainmenu/golden/` (see the README there; a mod can
replace them). `"theme": "classic"` in `data/golden/mainmenu.json` brings back FNF's own menu layout.

## Main Menu Editor
**Note:** the editor's preview still shows FNF's classic menu layout, not the Golden look. Order,
visibility, renamed labels, custom entries and position nudges are used by the Golden menu; dragged sizes
and the classic background/logo settings only apply with `"theme": "classic"` (known issue GE-021).

**Mouse editing:** click an entry, the logo or the background in the preview to select it (yellow box),
drag it to move it, drag the yellow corner square to resize it; arrow keys nudge (Shift = 10), + / -
resize. The selected item's properties show *Move X/Y*, *Size*, a *Tint colour* (swatches or a hex
colour; it multiplies the FNF artwork) and *Reset position/size*. Custom entries with a generated label
also have **letter colours**: text and selected colour. All of it is used by the real menu. The entries
list (left) and the preview select together; Undo / Redo are in the toolbar; the properties are split into
Selected entry, Background, Logo, Layout and Music.

*Import background...* / *Import logo...* copy your PNGs into the mod (`images/mainmenu/golden/`);
custom entries can *Import button art...* (a Sparrow PNG + XML). Built-in entries can be **renamed**
(*Rename*): the new name is drawn in FNF's bold menu lettering in the text / selected colours you choose.
Entries are removed from the menu with *Visible* off (custom entries with *Delete entry*).

Background image and tint, logo (image, position, scale), entry order and visibility, custom entries
(label + action: `song:<id>`, `state:freeplay|story|options|credits|mods|editors`, `url:<address>`;
button art is generated from the label unless you give a Sparrow atlas), spacing, X offset and menu
music (`music/<key>/<key>.ogg`). Live preview with the real menu art. Saved as
`data/golden/mainmenu.json`; *Open Main Menu* shows the real menu.

## Mod Asset Manager
All files of the target mod by folder, with search. Image preview (with pixel size), audio preview,
text preview, file size. Import (into the folder in the properties), Export, Rename, Replace, New
folder, Delete (asks; files go to `mods/.trash/` and can be recovered). **Scan** lists assets referenced
by the mod's data but missing, and images/sounds/music in the mod that nothing references.

## FNF editors
Chart Editor (with Golden: purple menubar + info panel, File → Import MIDI…, **E** = extend the selected
notes' sustain by one snap step (hold to repeat), **Shift+E** = extend by a beat, **Q** = shorten (never
below zero); one undo step each), Stage Editor (FNF) and Offset Editor are FNF's own.

**Esc in the Chart Editor** goes back to the Editors hub (Chart Editor card selected), also from the
welcome dialog. With unsaved changes it asks first: **Yes** saves (asks where if the chart was never
saved) and then leaves, **No** leaves without saving (an autosave backup is kept), **Cancel** keeps
editing. Esc does nothing while another dialog is open or you are typing in a text field.

## Script Editor
Edit your mod's Lua and Haxe (HScript `.hxc`) scripts, JSON and XML inside the game; no other program is
needed (you can still use one). File list on the left, tabs, line numbers, syntax highlighting, bracket
matching, auto-indent, undo/redo.

- **F1** explains the function under the cursor (every Golden Lua function and callback, with examples,
  and the common HScript module callbacks). **Ctrl+Space** completes the word you are typing (press again
  for the next suggestion).
- **Ctrl+S** saves (with a backup in `mods/.trash/backups/`) and **checks the file**: Lua with the Lua
  compiler, `.hxc` with the same HScript parser the game uses, JSON and XML; the line with the error is
  shown in red and named in the status bar.
- **Ctrl+F** find (Enter = next), **Ctrl+H** replace (Enter = next, Shift+Enter = all),
  **Ctrl+Shift+F** search every script of the mod (**F4** jumps to each result).
- **F2 examples**: commented, working scripts created with one key: camera effects, character behaviour,
  gameplay rules (Lua, every song), one song only (`data/songs/bopeebo/`), a stage interaction and a
  character module (Haxe). Read the comments, change them, Ctrl+S, F9.
- **Output / problems** panel under the code: save results, syntax errors (with the line), searches, and
  Lua errors from the last time the game ran.
- **Ctrl+N** new file from a template, **F9** saves, reloads mods and plays a song (F9 again returns),
  **Ctrl+R** reloads mods.

## 3D Model Viewer (first step of 3D)
Opens Wavefront **OBJ** models: built-in examples (cube, pyramid, an extruded FNF arrow) or `.obj` files
imported into the mod's `models/` folder (*Import OBJ...*). Drag to turn the model, wheel to zoom; turn,
tilt, distance, colour, wireframe and spin in the properties. The model is drawn on the CPU (no shaders),
so keep it to a few thousand triangles. To use a model in the game, an HScript module can add a
`golden.three.Model3DSprite("models/<name>.obj", w, h)` to the stage (the viewer shows the line).
Not there yet: 3D stages, cameras, lights, textures, materials beyond one colour each, animation, and
Blender export/import beyond OBJ geometry.

## Freeplay search
In Freeplay press **Ctrl+F** (or F3): type to search (name, id or artist), Up/Down to choose a row,
Left/Right to change *From* (all / base game / a mod) and *Sort* (week order / A-Z / recently played),
Ctrl+Backspace clears, Esc/Enter closes and keeps the filter.
