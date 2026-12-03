# Ship of Harkinian for NextUI (H700)

A native build of [Ship of Harkinian](https://github.com/HarbourMasters/Shipwright) — the PC port of
**The Legend of Zelda: Ocarina of Time** — packaged as a NextUI pak for Allwinner H700 handhelds
(Anbernic RG SP, RG35XX family, RG40XX …). Not an emulator: the game is compiled for the console's
ARM CPU and draws through its Mali GPU.

**No game data is included.** You need a ROM dumped from your own cartridge.

[Українською ↓](#українською)

## Status

Tested on an Anbernic RG SP (H700, 720×480) with NextUI:

| | |
|---|---|
| Speed | full speed (20 game ticks/s), **40 fps** drawn with interpolation (default) |
| Memory | ~250 MB |
| Sleep | lid and power button, sound comes back after waking |
| Controls | full N64 layout on the pad, no analog stick needed |

30 fps is the safe choice for the heaviest areas; 60 fps slows the game down on this CPU.

## Install

1. Download `Ship-of-Harkinian-NextUI-h700-vX.Y.Z.zip` from [Releases](../../releases) and copy its
   `Tools` folder to the root of the SD card.
2. Put the game data into `Tools/h700/Ship of Harkinian.pak/`, either:
   - **your ROM** (`.z64`, `.n64` or `.v64`) — the first start extracts `oot.o2r` on the console.
     It needs about 1 GB of RAM, so the pak creates a temporary swap file on the SD card; expect
     5–15 minutes; **or**
   - **`oot.o2r` made on a PC** with `soh-pc-tools-linux-x86_64` from the same release
     (`./extract.sh your-rom.z64`, works in WSL on Windows). Faster and recommended.
3. Start **Ship of Harkinian** from Tools.

Supported ROMs: N64 NTSC 1.0/1.1/1.2, PAL 1.0/1.1, GameCube and Master Quest dumps.

## Controls

| Button | Game |
|---|---|
| D-pad / left stick | move |
| A / B | A (action) / B (sword) |
| Y / X | C-Left / C-Down |
| L2 / R2 | C-Up / C-Right (right stick works as C buttons too) |
| L1 / R1 | Z (target) / R (shield) |
| Start | Start |
| Menu (hold) | walk slowly |
| Select | Ship of Harkinian menu (D-pad, A = confirm, B = back) |
| Select + Start (hold) | quit to NextUI |
| Ocarina | notes also on D-pad + A |

Everything can be remapped in the menu (Settings → Controls).

## Translations

ROM translation patches can be turned into mods with [`tools/translation`](tools/translation)
(also included in the PC tools zip). Example: the Ukrainian translation by Rendaros UA works fully.

## What this repository changes in Ship of Harkinian

[`patches/`](patches) on top of the pinned upstream commit in [`UPSTREAM`](UPSTREAM):

- handheld mode (`SOH_HANDHELD=1`): pad layout without sticks, D-pad ocarina, slow walk on Menu,
  Select+Start to quit, window sized to the panel, 40 fps default, Nintendo-style menu buttons;
- lid / power button sleep with the audio device closed across suspend (H700 loses audio otherwise);
- on-disk GLES program binary cache (`SOH_SHADER_CACHE`) — Mali compiles shaders slowly, so NPCs
  appearing for the first time no longer stutter on later runs;
- GLES header path fix and a static SDL2_net target for the cross build;
- performance lines in `log.txt` every 10 s: game/drawn fps, frame-time percentiles, frames over 33/50 ms,
  work/spare/swap time per frame, game logic per tick, CPU per core, RAM, temperatures, GPU clock, battery,
  shader cache hits;
- `padwatch`: holding Select+Start for 2 s ends the game even if it stopped responding.

## Building

```sh
pip install ziglang
# the full package list is in .github/workflows/build.yml
sudo apt install libsdl2-dev libsdl2-net-dev libpng-dev libglew-dev nlohmann-json3-dev libtinyxml2-dev \
  libspdlog-dev ninja-build libogg-dev libopus-dev libopusfile-dev libvorbis-dev libespeak-ng-dev \
  libzip-dev zipcmp zipmerge ziptool cmake libgles-dev libegl-dev libasound2-dev llvm zip
tools/build.sh
```

`tools/build.sh` fetches Ship of Harkinian at the pinned commit, applies the patches, builds the
asset tools for the host, NextUI's SDL2 fork and all libraries for aarch64 with zig (glibc 2.28),
cross-compiles the game and packages `dist/*.zip`. GitHub Actions runs the same script on every
push; a release is created automatically when `VERSION` changes on `main`.

## Credits

Ship of Harkinian by HarbourMasters (and the Zelda Reverse Engineering Team's decompilation);
NextUI by LoveRetro; SDL mali-fbdev by JohnnyonFlame. See [THIRD_PARTY.md](THIRD_PARTY.md).
This project is not affiliated with Nintendo.

---

## Українською

Нативна збірка **Ship of Harkinian** (ПК-порт Zelda: Ocarina of Time) для NextUI на консолях з H700
(Anbernic RG SP, RG35XX, RG40XX…). Це не емуляція: гра скомпільована під процесор консолі.
**Файлів гри немає** — потрібен ROM з вашого картриджа.

**Встановлення**
1. Скачайте `Ship-of-Harkinian-NextUI-h700-vX.Y.Z.zip` з [Releases](../../releases) і скопіюйте
   папку `Tools` у корінь SD-карти.
2. Покладіть у `Tools/h700/Ship of Harkinian.pak/` або свій ROM (`.z64`) — перший запуск сам
   створить `oot.o2r` (5–15 хвилин, консоль використає тимчасовий файл підкачки на карті), або готовий
   `oot.o2r`, зроблений на ПК за допомогою `soh-pc-tools-linux-x86_64` з того ж релізу (швидше).
3. Запустіть **Ship of Harkinian** у Tools.

**Керування:** хрестовина — рух, A — дія, B — меч, Y/X — C-ліво/C-низ, L2/R2 — C-верх/C-право,
L1 — Z, R1 — щит, Menu (утримувати) — повільна хода, Select — меню, Select+Start — вихід,
кришка/живлення — сон, окарина — ноти також на хрестовині + A.

**Швидкість на RG SP:** повна швидкість гри, 40 кадрів/с за замовчуванням. 30 — із запасом для
найважчих локацій, 60 — гра сповільнюється.

**Українська мова:** переклад від Rendaros UA (патч `.bps` з gameshelf.com.ua) перетворюється на мод
інструментом із [`tools/translation`](tools/translation); готовий `.o2r` кладеться в папку `mods`
пака.
