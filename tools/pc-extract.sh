#!/bin/sh
# Make oot.o2r on a Linux x86_64 PC (or WSL on Windows) from your own ROM.
#   ./extract.sh "Legend of Zelda, The - Ocarina of Time (USA).z64"
# Then copy oot.o2r into Tools/h700/Ship of Harkinian.pak/ on the SD card.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
[ -n "$1" ] || { echo "usage: $0 <rom.z64>"; exit 1; }
"$HERE/soh-torch" --src "$HERE/yml" --dest "$PWD" --version "@SOH_VERSION@" "$1"
rm -f "$PWD/torch.hash.yml"
echo "done: $PWD/oot.o2r (or oot-mq.o2r)"
