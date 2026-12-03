#!/bin/sh
# Ship of Harkinian (Zelda: Ocarina of Time PC port) for NextUI on H700 (Anbernic RG SP and friends).
# Pak version @VERSION@, Ship of Harkinian @SOH_VERSION@

PAK="$(cd "$(dirname "$0")" && pwd)"
LOG="$PAK/log.txt"
exec >"$LOG" 2>&1

echo "== Ship of Harkinian pak @VERSION@ (SoH @SOH_VERSION@) $(date)"
echo "pak: $PAK  device: $DEVICE  system: $SYSTEM_PATH"
cd "$PAK" || exit 1
echo "-- pak folder:"; ls -la "$PAK" "$PAK/mods" 2>&1 | head -40

export HOME="$PAK"
export SHIP_HOME="$PAK"
export SOH_HANDHELD=1
export SOH_SHADER_CACHE="$PAK/shadercache"
mkdir -p "$SOH_SHADER_CACHE"
export LD_LIBRARY_PATH="$PAK/libs:$SYSTEM_PATH/lib:/usr/lib:/usr/lib/aarch64-linux-gnu:/lib/aarch64-linux-gnu:$LD_LIBRARY_PATH"
[ -n "$SDL_VIDEODRIVER" ] || export SDL_VIDEODRIVER=mali
[ -n "$SDL_AUDIODRIVER" ] || export SDL_AUDIODRIVER=alsa

SHOW="$SYSTEM_PATH/bin/show2.elf"
ICON="$PAK/icon.png"
message() {
	# message "text" -> shows a full-screen notice until the next message/kill
	[ -n "$SHOW_PID" ] && kill "$SHOW_PID" 2>/dev/null
	SHOW_PID=""
	if [ -x "$SHOW" ] || [ -f "$SHOW" ]; then
		"$SHOW" --mode=progress --image="$ICON" --bgcolor=0x000000 --fontcolor=0xFFFFFF --text="$1" --progress="${2:-0}" &
		SHOW_PID=$!
	fi
}
message_done() {
	[ -n "$SHOW_PID" ] && kill "$SHOW_PID" 2>/dev/null
	SHOW_PID=""
}

run_elf() {
	# FAT32 cards may not keep the executable bit; fall back to the dynamic loader.
	if [ -x "$1" ]; then
		"$@"
	else
		/lib/ld-linux-aarch64.so.1 "$@"
	fi
}

# ---- first launch: build oot.o2r from the user's own ROM -------------------
if [ ! -f oot.o2r ] && [ ! -f oot-mq.o2r ]; then
	ROM=""
	for f in *.z64 *.n64 *.v64 *.Z64 *.N64 *.V64; do
		[ -f "$f" ] && { ROM="$f"; break; }
	done
	if [ -z "$ROM" ]; then
		echo "ERROR: no oot.o2r and no ROM (.z64/.n64/.v64) in $PAK"
		message "Copy your Ocarina of Time ROM (.z64) into the Ship of Harkinian.pak folder" 0
		sleep 6
		message_done
		exit 1
	fi
	echo "extracting assets from: $ROM"
	message "Extracting game files..." 20
	if [ ! -f assets/yml/config.yml ]; then
		run_elf ./pakunzip "$PAK/assets.zip" "$PAK/assets" || echo "pakunzip failed"
	fi
	message "Extracting game files (5-15 min)..." 40
	# The extractor peaks at ~1 GB of RAM: give it a temporary swap file on the SD card.
	SWAP="$PAK/extract.swap"
	SWAP_ON=0
	if [ -w /proc/swaps ] || [ -r /proc/swaps ]; then
		free -m 2>/dev/null
		if dd if=/dev/zero of="$SWAP" bs=1M count=1024 2>/dev/null && mkswap "$SWAP" >/dev/null 2>&1 && swapon "$SWAP" 2>/dev/null; then
			SWAP_ON=1
			echo "temporary swap enabled"
		else
			echo "could not enable temporary swap (extraction may run out of memory)"
		fi
	fi
	run_elf ./soh-torch --src "$PAK/assets/yml" --dest "$PAK" --version "@SOH_VERSION@" "$PAK/$ROM"
	rc=$?
	if [ "$SWAP_ON" = 1 ]; then swapoff "$SWAP" 2>/dev/null; fi
	rm -f "$SWAP"
	rm -f torch.hash.yml
	# the extraction descriptions are only needed once; keep the zip, free ~120 MB
	[ -f oot.o2r ] || [ -f oot-mq.o2r ] && rm -rf assets/yml
	echo "extraction exit code: $rc"
	# never keep a half-written archive
	[ "$rc" -ne 0 ] && rm -f oot.o2r oot-mq.o2r
	if [ ! -f oot.o2r ] && [ ! -f oot-mq.o2r ]; then
		message "Could not extract the ROM. Supported: original N64 / GameCube OoT dumps. See log.txt" 0
		sleep 8
		message_done
		exit 1
	fi
	message "Done! Starting the game..." 100
	sleep 1
	message_done
fi

# ---- default settings for a 640x480 handheld (only on the very first start) --
if [ ! -f shipofharkinian.json ]; then
	cat > shipofharkinian.json <<'EOF'
{
    "Window": {
        "Width": 640,
        "Height": 480,
        "PositionX": 0,
        "PositionY": 0,
        "Fullscreen": { "Enabled": false },
        "Backend": { "Id": 2, "Name": "OpenGL" }
    }
}
EOF
fi

# ---- memory preparation ------------------------------------------------------
# 1 GB and no swap: flush the file cache and compact memory before start, so the GPU driver
# finds the big contiguous blocks it needs for screen buffers. NextUI already runs the CPU at
# its top clock (governor "performance"), so the governors are left alone. An empty file named
# "no-tuning" in the pak folder (or SOH_TUNING=0) skips this step.
[ -f "$PAK/no-tuning" ] && SOH_TUNING=0
echo "tuning: ${SOH_TUNING:-1}"
for g in /sys/devices/system/cpu/cpufreq/policy*/scaling_governor; do
	[ -f "$g" ] && echo "cpu $(basename "$(dirname "$g")"): $(cat "$g" 2>/dev/null) $(cat "$(dirname "$g")/scaling_cur_freq" 2>/dev/null) kHz"
done
if [ "${SOH_TUNING:-1}" != 0 ]; then
	sync
	echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
	echo 1 > /proc/sys/vm/compact_memory 2>/dev/null
fi
echo "memory before start: $(awk '/MemAvailable/ {print $2" kB available"}' /proc/meminfo)"

echo "starting soh.elf"
if [ -x ./soh.elf ]; then
	nice -n -19 ./soh.elf &
else
	nice -n -19 /lib/ld-linux-aarch64.so.1 ./soh.elf &
fi
GAME_PID=$!
# hang-proof quit: Select+Start held for 2 s ends the game even if it stopped responding
WATCH_PID=""
if [ -f ./padwatch ]; then
	run_elf ./padwatch "$GAME_PID" &
	WATCH_PID=$!
fi
wait "$GAME_PID"
rc=$?
echo "soh.elf exit code: $rc"
[ -n "$WATCH_PID" ] && kill "$WATCH_PID" 2>/dev/null

sync
exit 0
