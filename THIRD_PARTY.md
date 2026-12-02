# Third-party software

This repository contains build scripts, packaging and patches. The release zip additionally contains
binaries built from:

| Component | Use | License |
|---|---|---|
| [Ship of Harkinian](https://github.com/HarbourMasters/Shipwright) (+ libultraship, Torch) | the game, the asset extractor | see upstream; its original assets: CC BY-NC 4.0 with the Ship-project exception (`ASSETS-LICENSE.md`, `CREDITS.md` are shipped in the pak) |
| LLVM libc++ (via zig) | C++ runtime, static | Apache-2.0 WITH LLVM-exception |
| zlib, libzip, libpng | archives, images | zlib, BSD-3-Clause, libpng |
| tinyxml2, spdlog/fmt, nlohmann/json | data, logging | zlib, MIT, MIT |
| libogg, libvorbis, opus, opusfile | audio | BSD-3-Clause |
| SDL2_net | networking features | zlib |
| Dear ImGui, StormLib, yaml-cpp, stb_image | menu, archives, config, images | MIT / public domain |

At runtime the game uses NextUI's own SDL2 (mali-fbdev, by JohnnyonFlame, patched by LoveRetro) and the
console's Mali GLES driver.

No Nintendo data is included in this repository or its releases.
