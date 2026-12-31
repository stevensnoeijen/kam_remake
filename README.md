# KaM Remake project


# 🏹 About

The KaM Remake mod reinvigorates the original “Knights and Merchants: The Shattered Kingdom” strategy game, adding extra features and modernizing the game.

See also our website: <http://www.kamremake.com/about/>

## 🗡️ Readme and installation guide

[🇬🇧 English](Docs/Readme/getting-started_eng.md)
[🇵🇱 Polski](Docs/Readme/getting-started_pol.md)
[🇩🇪 Deutsch](Docs/Readme/getting-started_ger.md)
[🇷🇺 Русский](Docs/Readme/getting-started_rus.md)

## 📜 Key features

- multiplayer with support for up to 12 players, spectators, map/save transfers in lobby, randomly generated maps - and much more...
- modern screen resolution and zoom in/out
- tons of community maps for singleplayer and multiplayer - including custom co-op maps and campaigns
- AI for scenarios and skirmish maps reworked from scratch
- scripting for deep customisation of "special maps"

## ⚔️ Downloads

The latest stable version is always available at <https://www.kamremake.com/download/>

## 🐧 Linux (native build)

The `linux` branch builds a native Linux x86_64 version, packaged as an AppImage and a tar.gz
(CI artifact **kam-remake-linux-x86_64** of the *Linux package* workflow).

**Run:** `chmod +x KaM_Remake-*.AppImage && ./KaM_Remake-*.AppImage`, or unpack the tar.gz and run `bin/kam-remake`.

**Game files:** you need your own Knights and Merchants files, which are not included. On the first start the
launcher looks in your Steam libraries (native, Flatpak and Snap, for example *Knights and Merchants Historical Version*,
which already contains a KaM Remake install) and in `~/Games`. If it finds nothing it asks for your KaM folder or a ZIP of it
(zenity, kdialog, or the terminal). Your files are linked into `~/.local/share/kam_remake/game`. Saves and logs go there too,
settings go in `~/My Games/`. `--import PATH` picks another folder or ZIP, and `--reset` makes it ask again.
Wine, Proton and Lutris are not needed.

**Menu entry:** the tar.gz has `share/applications/kam-remake.desktop` and an icon. See its `README.txt`.

**Requirements:** GTK 2 (`libgtk2.0-0`), OpenGL, `libvorbisfile3`. OpenAL is bundled.

**Build it yourself:** install `fpc lazarus libgtk2.0-dev libopenal-dev libvorbis-dev`, then run `packaging/linux/build-package.sh`.
The output goes in `dist/`.

## 🏰 Community and Feedback

Join our community at <https://discord.gg/UkkYceR>. We would love your comments, suggestions, compliments, etc.
If you can offer some help in Delphi coding, menu design, documentation, graphics, sounds, translation or ideas for improvement - please drop us an email or write on Discord. 

# ⛏️ Technical details and contributing code to KaM Remake

See [here](Docs/Readme/technical.md)







 


