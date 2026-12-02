# Translation patches → Ship of Harkinian mods

Fan translations of Ocarina of Time are usually distributed as ROM patches (`.bps`).
Ship of Harkinian does not run patched ROMs, but it loads mods (`.o2r`) on top of the game.
`make_mod.py` converts one into the other, using your own ROM:

```sh
python3 make_mod.py "Legend of Zelda, The - Ocarina of Time (USA).z64" translation-ntsc.bps ukrainian.o2r \
    --torch ./soh-torch --yml ./yml
```

Put the resulting `.o2r` into `Tools/h700/Ship of Harkinian.pak/mods/`.

What carries over: dialogue, the font, item and place names, title cards, the title logo, button
labels and the credits — everything the patch stores as game data. Things the original game draws
in code (for example "PRESS START" on the title screen) and Ship of Harkinian's own menus stay in
English.

Tested with the Ukrainian translation by Rendaros UA (NTSC 1.0 patch). The mod you make contains the
translators' work — keep it for yourself and get the patch from the translators.

Files: `bps.py` (BPS patcher), `romfs.py` (N64 OoT file table + Yaz0), `remap.py` (moves the
extractor's ROM addresses to where the patch placed the edited files).
