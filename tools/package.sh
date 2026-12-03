#!/bin/sh
# Assemble the NextUI pak zip.
# usage: tools/package.sh <Shipwright src> <aarch64 build dir> <soh.o2r> <pakunzip> <out dir>
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$1"; BUILD="$2"; SOHO2R="$3"; PAKUNZIP="$4"; OUT="$(mkdir -p "$5" && cd "$5" && pwd)"
VERSION="$(cat "$HERE/VERSION")"
. "$HERE/UPSTREAM"
STRIP="$(command -v llvm-strip || command -v llvm-strip-18 || command -v llvm-strip-17 || echo true)"
STAGE="$OUT/stage"
PAK="$STAGE/Tools/h700/Ship of Harkinian.pak"
rm -rf "$STAGE"
mkdir -p "$PAK/assets" "$PAK/mods" "$PAK/licenses" "$STAGE/Tools/h700/.media"

sed -e "s/@VERSION@/$VERSION/g" -e "s/@SOH_VERSION@/$SOH_VERSION/g" "$HERE/packaging/pak/launch.sh" > "$PAK/launch.sh"
cp "$HERE/packaging/pak/README.txt" "$PAK/"
cp "$BUILD/soh/soh.elf" "$PAK/soh.elf"
cp "$BUILD/soh-torch" "$PAK/soh-torch"
cp "$PAKUNZIP" "$PAK/pakunzip"
cp "$(dirname "$PAKUNZIP")/padwatch" "$PAK/padwatch"
"$STRIP" "$PAK/soh.elf" "$PAK/soh-torch" "$PAK/pakunzip" "$PAK/padwatch"
chmod +x "$PAK/launch.sh" "$PAK/soh.elf" "$PAK/soh-torch" "$PAK/pakunzip" "$PAK/padwatch"
cp "$SOHO2R" "$PAK/soh.o2r"
# extraction descriptions as one zip (20k small files are slow to copy to FAT32);
# the game itself only needs the assets/ folder to exist
(cd "$SRC/soh/assets" && zip -qr9 "$PAK/assets.zip" yml)
touch "$PAK/assets/.keep" "$PAK/mods/.keep"
cp "$HERE/packaging/media/Ship of Harkinian.png" "$PAK/icon.png"
cp "$HERE/packaging/media/Ship of Harkinian.png" "$STAGE/Tools/h700/.media/Ship of Harkinian.png"
cp "$HERE/THIRD_PARTY.md" "$SRC/CREDITS.md" "$SRC/ASSETS-LICENSE.md" "$PAK/licenses/"

ZIP="$OUT/Ship-of-Harkinian-NextUI-h700-v$VERSION.zip"
rm -f "$ZIP"
(cd "$STAGE" && zip -qr9 "$ZIP" Tools)
ls -l "$ZIP"
