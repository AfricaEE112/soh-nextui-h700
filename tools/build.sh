#!/bin/bash
# Full build of the Ship of Harkinian pak for NextUI on H700 (aarch64).
#
#   tools/build.sh            build everything into ./work and the zip into ./dist
#
# Needs on the build machine (Ubuntu 24.04 tested):
#   - the packages from Shipwright's linux-build-deps/apt.txt (host build of the asset tools)
#   - libgles-dev, cmake, ninja-build, git, zip, python3, llvm (llvm-strip)
#   - zig via `pip install ziglang` (used as the aarch64 cross compiler, glibc 2.28 target)
#
# Steps can be re-run: finished steps are skipped (delete ./work/<step>.done to redo one).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-$ROOT/work}"
DIST="${DIST:-$ROOT/dist}"
JOBS="${JOBS:-$(nproc)}"
# shellcheck disable=SC1091
. "$ROOT/UPSTREAM"

mkdir -p "$WORK" "$DIST"
SRC="$WORK/Shipwright"
XTC="$WORK/xtc"          # cross toolchain: wrappers, sources, prefix
PREFIX="$XTC/prefix"
done_step() { touch "$WORK/$1.done"; }
is_done() { [ -f "$WORK/$1.done" ]; }
log() { echo; echo "=== $*"; }

# ---------------------------------------------------------------- 1. sources
if ! is_done sources; then
	log "fetching Ship of Harkinian $SHIPWRIGHT_COMMIT"
	rm -rf "$SRC"
	git init -q "$SRC"
	git -C "$SRC" remote add origin "$SHIPWRIGHT_REPO"
	git -C "$SRC" fetch -q --depth 1 origin "$SHIPWRIGHT_COMMIT"
	git -C "$SRC" checkout -q FETCH_HEAD
	git -C "$SRC" submodule update --init --depth 1 || git -C "$SRC" submodule update --init
	log "applying handheld patches"
	git -C "$SRC" apply "$ROOT/patches/shipwright.patch"
	git -C "$SRC/libultraship" apply "$ROOT/patches/libultraship.patch"
	done_step sources
fi

# ------------------------------------------- 2. host tools: soh.o2r (port assets)
if ! is_done host; then
	log "host build of the asset tools (soh.o2r, extractor)"
	cmake -S "$SRC" -B "$WORK/build-host" -GNinja -DCMAKE_BUILD_TYPE=Release -DSOH_TOOLS_ONLY=ON
	cmake --build "$WORK/build-host" -j"$JOBS" --target GenerateSohOtr soh-torch
	test -f "$WORK/build-host/soh/soh.o2r"
	done_step host
fi

# ---------------------------------------------------- 3. zig cross toolchain
if ! is_done toolchain; then
	log "zig aarch64 cross toolchain"
	mkdir -p "$XTC/bin" "$XTC/src" "$PREFIX/lib" "$XTC/glinc"
	for t in cc c++ ar ranlib; do
		case $t in
		cc | c++) extra='-target aarch64-linux-gnu.2.28 -mcpu=cortex_a53' ;;
		*) extra='' ;;
		esac
		printf '#!/bin/sh\nexec python3 -m ziglang %s %s "$@"\n' "$t" "$extra" > "$XTC/bin/z$t"
		chmod +x "$XTC/bin/z$t"
	done
	sed -e "s#@XTC@#$XTC#g" -e "s#@PREFIX@#$PREFIX#g" "$ROOT/tools/zig-aarch64.cmake.in" > "$XTC/zig-aarch64.cmake"
	# GLES/EGL/KHR headers are architecture independent
	cp -r /usr/include/GLES2 /usr/include/GLES3 /usr/include/KHR /usr/include/EGL "$XTC/glinc/"
	cp -r /usr/include/alsa "$XTC/glinc/" 2>/dev/null || true
	# link-time stub of libGLESv2.so.2; the device's Mali driver provides the real one
	grep -ohE "GL_APIENTRY gl[A-Za-z0-9_]+" /usr/include/GLES3/gl32.h /usr/include/GLES2/gl2ext.h |
		awk '{print $2}' | sort -u | sed 's/.*/void &(void) {}/' > "$XTC/src/glesv2-stub.c"
	"$XTC/bin/zcc" -shared -fPIC -Wl,-soname,libGLESv2.so.2 -o "$PREFIX/lib/libGLESv2.so" "$XTC/src/glesv2-stub.c"
	done_step toolchain
fi
ZCC="$XTC/bin/zcc"
TOOLCHAIN="$XTC/zig-aarch64.cmake"

# ------------------------------------------------ 4. NextUI's SDL2 (link only)
if ! is_done sdl; then
	log "SDL2 mali-fbdev fork used by NextUI"
	rm -rf "$XTC/src/sdl" "$XTC/src/h700-toolchain"
	git clone -q "$SDL_REPO" "$XTC/src/sdl"
	git -C "$XTC/src/sdl" checkout -q "$SDL_COMMIT"
	git clone -q --depth 1 "$H700_TOOLCHAIN_REPO" "$XTC/src/h700-toolchain"
	git -C "$XTC/src/sdl" apply "$XTC/src/h700-toolchain/support/sdl2-h700.patch"
	mkdir -p "$XTC/src/sdl/b"
	(cd "$XTC/src/sdl/b" &&
		CC="$ZCC" AR="$XTC/bin/zar" RANLIB="$XTC/bin/zranlib" CPPFLAGS="-I$XTC/glinc" \
			../configure --host=aarch64-linux-gnu --prefix="$PREFIX" --enable-video-mali \
			--enable-video-opengles --disable-video-opengl --disable-video-x11 --disable-video-wayland \
			--disable-video-kmsdrm --disable-video-vulkan --disable-pulseaudio --disable-pipewire \
			--disable-jack --disable-esd --disable-arts --disable-nas --disable-sndio --disable-dbus \
			--disable-ibus --disable-fcitx --disable-hidapi --disable-libudev --disable-sensor \
			--enable-shared --disable-static > ../configure.log &&
		make -j"$JOBS" > ../make.log && make install > /dev/null)
	done_step sdl
fi

# --------------------------------------------- 5. static aarch64 dependencies
cdep() {
	local name=$1 repo=$2 ref=$3
	shift 3
	if is_done "dep-$name"; then return; fi
	log "dependency $name ($ref)"
	rm -rf "$XTC/src/$name"
	git -c advice.detachedHead=false clone -q --depth 1 -b "$ref" "https://github.com/$repo.git" "$XTC/src/$name"
	if [ "$name" = opusfile ]; then
		# a shallow clone has no tags for its version detection
		rm -rf "$XTC/src/$name/.git"
		echo 'PACKAGE_VERSION="0.12.1"' > "$XTC/src/$name/package_version"
	fi
	cmake -S "$XTC/src/$name" -B "$XTC/src/$name/xb" -GNinja -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
		-DCMAKE_INSTALL_PREFIX="$PREFIX" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF "$@" > /dev/null
	cmake --build "$XTC/src/$name/xb" -j"$JOBS" > /dev/null
	cmake --install "$XTC/src/$name/xb" > /dev/null
	done_step "dep-$name"
}
cdep zlib madler/zlib v1.3.1 -DZLIB_BUILD_EXAMPLES=OFF
rm -f "$PREFIX"/lib/libz.so*
cdep libzip nih-at/libzip v1.10.1 -DENABLE_BZIP2=OFF -DENABLE_LZMA=OFF -DENABLE_ZSTD=OFF -DENABLE_GNUTLS=OFF \
	-DENABLE_MBEDTLS=OFF -DENABLE_OPENSSL=OFF -DENABLE_COMMONCRYPTO=OFF -DENABLE_WINDOWS_CRYPTO=OFF \
	-DBUILD_TOOLS=OFF -DBUILD_REGRESS=OFF -DBUILD_EXAMPLES=OFF -DBUILD_DOC=OFF -DBUILD_OSSFUZZ=OFF
cdep libpng pnggroup/libpng v1.6.43 -DPNG_SHARED=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_ARM_NEON=on
cdep tinyxml2 leethomason/tinyxml2 10.0.0 -Dtinyxml2_BUILD_TESTING=OFF
cdep spdlog gabime/spdlog v1.15.3 -DSPDLOG_BUILD_EXAMPLE=OFF -DSPDLOG_BUILD_TESTS=OFF
cdep json nlohmann/json v3.11.3 -DJSON_BuildTests=OFF
cdep ogg xiph/ogg v1.3.5 -DINSTALL_DOCS=OFF
cdep vorbis xiph/vorbis v1.3.7
cdep opus xiph/opus v1.5.2 -DOPUS_BUILD_TESTING=OFF -DOPUS_BUILD_PROGRAMS=OFF
cdep opusfile xiph/opusfile master -DOP_DISABLE_HTTP=ON -DOP_DISABLE_EXAMPLES=ON -DOP_DISABLE_DOCS=ON
cdep SDL_net libsdl-org/SDL_net release-2.2.0 -DSDL2NET_SAMPLES=OFF -DSDL2NET_INSTALL=ON

# ---------------------------------------------------- 6. cross build the game
if ! is_done cross; then
	log "cross build: soh.elf and soh-torch (this is the long part)"
	cmake -S "$SRC" -B "$WORK/build-a64" -GNinja -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
		-DCMAKE_BUILD_TYPE=Release -DUSE_OPENGLES=ON -DCMAKE_CXX_SCAN_FOR_MODULES=OFF \
		-DPython3_EXECUTABLE="$(command -v python3)" \
		-DOPENGL_GLESv2_LIBRARY="$PREFIX/lib/libGLESv2.so" -DOPENGL_opengl_LIBRARY="$PREFIX/lib/libGLESv2.so" \
		-DOPENGL_INCLUDE_DIR="$XTC/glinc" -DOPENGL_GLES3_INCLUDE_DIR="$XTC/glinc" \
		-DGLES_EXTRA_INCLUDE_DIR="$XTC/glinc"
	cmake --build "$WORK/build-a64" -j"$JOBS" --target soh soh-torch
	done_step cross
fi

# ------------------------------------------------- 7. pakunzip and padwatch
"$ZCC" -O2 -I"$PREFIX/include" "$ROOT/tools/pakunzip/pakunzip.c" "$PREFIX/lib/libzip.a" "$PREFIX/lib/libz.a" \
	-o "$WORK/pakunzip"
"$ZCC" -O2 "$ROOT/tools/padwatch/padwatch.c" -o "$WORK/padwatch"

# ------------------------------------------------------------- 8. package
log "packaging"
"$ROOT/tools/package.sh" "$SRC" "$WORK/build-a64" "$WORK/build-host/soh/soh.o2r" "$WORK/pakunzip" "$DIST"

# PC helper: extractor (Linux x86_64) + translation tools, for making oot.o2r / mods on a computer
VERSION="$(cat "$ROOT/VERSION")"
PCX="$WORK/pc-tools/soh-pc-tools"
rm -rf "$WORK/pc-tools"
mkdir -p "$PCX"
cp "$WORK/build-host/soh-torch" "$PCX/"
cp -r "$SRC/soh/assets/yml" "$PCX/yml"
cp "$ROOT"/tools/translation/*.py "$ROOT/tools/translation/README.md" "$PCX/"
sed "s/@SOH_VERSION@/$SOH_VERSION/" "$ROOT/tools/pc-extract.sh" > "$PCX/extract.sh"
chmod +x "$PCX/extract.sh" "$PCX/soh-torch"
(cd "$WORK/pc-tools" && zip -qr9 "$DIST/soh-pc-tools-linux-x86_64-v$VERSION.zip" soh-pc-tools)
ls -l "$DIST"
