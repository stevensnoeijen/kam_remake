KaM Remake for Linux
====================

Start:   ./bin/kam-remake      (or install, see below)

On the first start the launcher looks for Knights and Merchants in your Steam
libraries (e.g. "Knights and Merchants Historical Version") and in ~/Games.
If it finds nothing it asks for the folder of your KaM install or a ZIP of it.
Your files are linked (not copied) into ~/.local/share/kam_remake/game; saves
and logs go there too. Settings are in "~/My Games/".

  bin/kam-remake --import /path/to/KaM   use another folder or ZIP
  bin/kam-remake --reset                 forget the folder and ask again

Install for your user (menu entry):
  cp -r . ~/.local/opt/kam_remake
  ln -s ~/.local/opt/kam_remake/bin/kam-remake ~/.local/bin/kam-remake
  cp share/applications/kam-remake.desktop ~/.local/share/applications/
  cp share/icons/hicolor/256x256/apps/kam-remake.png ~/.local/share/icons/hicolor/256x256/apps/

Needs: GTK 2 (libgtk2.0-0), OpenGL, libvorbisfile. OpenAL is bundled.
