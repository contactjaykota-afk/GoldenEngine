#!/usr/bin/env bash
# Golden Engine — check that a packaged Windows folder has everything a player needs, and that its
# Funkin.exe is the build of this commit. Used by the build and release workflows (CI cannot be
# downloaded from every environment, so the check runs where the package is made).
# Usage: verify-windows-package.sh <bin folder> [expected commit]
BIN="${1:?bin folder}"; COMMIT="${2:-}"
ERR=0
need() { if [ -e "$BIN/$1" ]; then echo "ok       $1"; else echo "::error::missing from the package: $1"; ERR=1; fi; }
want() { if [ -e "$BIN/$1" ]; then echo "ok       $1"; else echo "::warning::not in the package: $1"; fi; }

echo "== program"
need Funkin.exe
need libvlc.dll
need libvlccore.dll
need plugins/plugins.dat
NPLUG=$(find "$BIN/plugins" -name "*.dll" 2>/dev/null | wc -l)
[ "$NPLUG" -gt 10 ] && echo "ok       plugins/: $NPLUG VLC plugin DLLs (video playback)" || { echo "::error::only $NPLUG VLC plugin DLLs"; ERR=1; }
want lime.ndll
echo "DLLs next to Funkin.exe: $(cd "$BIN" && ls *.dll *.ndll 2>/dev/null | tr '\n' ' ')"

echo "== this commit's build"
VER=$(sed -nE "s/.*VERSION:String = '([^']+)'.*/\1/p" source/golden/GoldenVersion.hx)
if grep -aq "$VER" "$BIN/Funkin.exe"; then echo "ok       Funkin.exe contains Golden Engine version $VER"; else echo "::error::Funkin.exe does not contain version $VER (stale build?)"; ERR=1; fi
grep -aq "Golden Engine" "$BIN/Funkin.exe" && echo "ok       window title string" || { echo "::error::'Golden Engine' not in Funkin.exe"; ERR=1; }
grep -aq "golden.editor.stage.StageEditorState" "$BIN/Funkin.exe" && echo "ok       Golden editors compiled in (Stage Editor class found)" || { echo "::error::Golden editor classes not in Funkin.exe"; ERR=1; }
if [ -n "$COMMIT" ]; then
  [ "$(tr -d ' \r\n' < "$BIN/BUILD_COMMIT.txt" 2>/dev/null)" = "$COMMIT" ] && echo "ok       BUILD_COMMIT.txt = $COMMIT" || { echo "::error::BUILD_COMMIT.txt does not match $COMMIT"; ERR=1; }
fi

echo "== game content"
need manifest/default.json
need manifest/songs.json
need assets/data/songs/bopeebo/bopeebo-chart.json
need assets/songs/bopeebo/Inst.ogg
need assets/music/freakyMenu/freakyMenu.ogg
need assets/music/goldenMenu/goldenMenu.ogg
need assets/images/mainmenu/editors.png
for f in background bench logo logo-gear texture1 texture2 texture3; do need "assets/images/mainmenu/golden/$f.png"; done
need assets/sounds
need assets/videos
for w in week1 week2 week3 week4 week5 week6 week7 weekend1 tutorial; do need "assets/$w"; done
echo "songs: $(ls "$BIN/assets/songs" 2>/dev/null | wc -l) folders, $(find "$BIN/assets" -name '*.ogg' | wc -l) .ogg, $(find "$BIN/assets" -name '*.png' | wc -l) .png, $(find "$BIN/assets" -name '*.mp4' | wc -l) .mp4"
# Fonts are embedded in Funkin.exe by the build (project.hxp: shouldEmbedFonts), not shipped as files.
grep -aqi "vcr" "$BIN/Funkin.exe" && echo "ok       VCR font reference in Funkin.exe (fonts are embedded)" || echo "::warning::no VCR font reference found in Funkin.exe"

echo "== mods and docs"
need mods/README.txt
need mods/_ModTemplate/README.md
need mods/_ModTemplate/_polymod_icon.png
# the template ships a manifest marked "golden_template": true (copies are finished automatically); the game
# never loads the _ModTemplate folder itself
grep -q '"golden_template": *true' "$BIN/mods/_ModTemplate/_polymod_meta.json" 2>/dev/null && echo "ok       template manifest is marked as the template" || { echo "::error::mods/_ModTemplate/_polymod_meta.json missing or not marked golden_template"; ERR=1; }
for f in README.txt MODDING.md EDITORS.md GOLDEN-CHANGELOG.md LICENSE.md; do need "$f"; done
for f in golden-settings.json golden-mods.json; do [ -e "$BIN/$f" ] && { echo "::error::developer file $f must not ship"; ERR=1; }; done
[ -z "$(ls "$BIN/mods" | grep -v -e '^README.txt$' -e '^_ModTemplate$')" ] && echo "ok       no test mods in mods/" || { echo "::error::unexpected mods: $(ls "$BIN/mods")"; ERR=1; }

echo "== size: $(du -sm "$BIN" | cut -f1) MB, $(find "$BIN" -type f | wc -l) files"
[ $ERR = 0 ] && echo "PACKAGE OK" || echo "PACKAGE CHECK FAILED"
exit $ERR
