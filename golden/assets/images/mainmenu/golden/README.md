# Golden main menu pictures

Put these PNG files in this folder (any size; they are scaled to fit). Pictures drawn on a plain white
background are fine: the game cuts the white away from the edges inwards.

| File | What it is | Where it goes |
|---|---|---|
| `background.png` | the scene (sky, hills, grass) | whole screen, behind everything |
| `texture1.png` ... `texture5.png` | soft glows / paper grain | over the scene (normal; change per file with `"textureBlend": {"texture1": "screen"}` — add, screen, overlay, multiply in `data/golden/mainmenu.json`) |
| `bench.png` | BF & GF on the bench | left side (move with `"bench": {"x":130,"y":312,"width":445}`) |
| `logo.png` | the GOLDEN ENGINE lettering | right side, top |
| `logo-gear.png` | the gear behind the logo | behind the logo, turns slowly |
| `options.png` | optional own picture for the options gear | top-right corner (a gear is drawn when missing) |

The buttons (Story Mode, Freeplay, Editor, Mods), the dark panel, rain, wind-blown leaves and butterflies
are drawn by the game. `"theme": "classic"` in `data/golden/mainmenu.json` brings back FNF's menu layout.
