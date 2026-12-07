# 07 · Open-Source-Projekte für CC: Tweaked

Geprüft am 2026-12-07 (README und Lizenz direkt aus den Repos gelesen).
Vor dem Einbinden: Lizenz beachten, Code lesen, Größe gegen das 1-MB-Limit
pro Computer rechnen und Cobalt-Kompatibilität (02) prüfen.

## Grafik und UI

| Projekt | Lizenz | Was | Für CC-Arcade |
|---|---|---|---|
| [Pixelbox Lite](https://github.com/9551-Dev/pixelbox_lite) (9551-Dev) | MIT | Sehr schnelles Rendering mit Teletext-Zeichen 128–159, 2×3 Pixel pro Zeichen, < 5 kB minifiziert, Module unter `9551-Dev/pixelbox_modules` | **Bereits im Repo** als `lib/pixelbox_lite.lua`, genutzt von `src/pixel_arena.lua` |
| [Basalt 2](https://github.com/Pyroxenium/Basalt2) (Pyroxenium) | MIT | UI-Framework (Frames, Buttons, Listen, Animationen), LuaLS-Annotationen, GUI-Designer, Doku auf basalt.madefor.cc, auf PineStore | Für Admin-/Menü-Oberflächen, nicht fürs Spielfeld |
| [Basalt 1](https://github.com/Pyroxenium/Basalt) | MIT | Vorgänger, weit verbreitet | nur Altprojekte |
| [PrimeUI](https://github.com/MCJack123/PrimeUI) (JackMacWindows) | CC0 | Kleine UI-Bausteine zum Hineinkopieren (Bundler im Browser), EmmyLua-Doku | leichte Menüs ohne Abhängigkeit |
| [Pine3D](https://github.com/Xella37/Pine3D) (Xella37) | MIT | 3D-Engine, Doku pine3d.cc | Ideen für Effekte |
| [sanjuuni](https://github.com/MCJack123/sanjuuni) | GPL-2.0 | Konvertiert Bilder/Videos ins CC-Format (Desktop-Tool) | Sprite-Pipeline; Tool, nicht in den Code mischen (GPL) |

## Audio

| Projekt | Lizenz | Was |
|---|---|---|
| [AUKit](https://github.com/MCJack123/AUKit) (JackMacWindows) | MIT | Dekodiert WAV, AIFF, AU, FLAC, DFPWM, ADPCM, QOA u. a., resampled auf 48 kHz, Streaming-Player `austream`/`auplay` |
| `cc.audio.dfpwm` | in CC | eingebauter DFPWM-Codec, reicht für vorkonvertierte Dateien |

## Entwicklung, Tests, Tooling

| Projekt | Lizenz | Was | Hinweis |
|---|---|---|---|
| [CraftOS-PC](https://github.com/MCJack123/craftos2) | MIT | Desktop-Emulator mit Monitoren, Speakern, Modems, Debugger | nutzt **modifiziertes PUC-Lua**, nicht Cobalt; Verhalten kann abweichen |
| [CCEmuX](https://github.com/CCEmuX/CCEmuX) | MIT | Emulator auf Basis der echten CC-Klassen (Java) | näher an Cobalt |
| [lua-ls-cc-tweaked](https://github.com/nvim-computercraft/lua-ls-cc-tweaked) | siehe Repo | Typdefinitionen für Lua Language Server (VS Code, Neovim) | Autovervollständigung für `term`, `peripheral` usw. |
| [MBS](https://github.com/SquidDev-CC/mbs) (SquidDev) | MIT | Bessere Shell/REPL, Multishell-Verbesserungen | Komfort beim Debuggen im Spiel |
| copy-cat (SquidDev) | – | Browser-Emulator mit CC-Kern | Link unverifiziert: copy-cat.squiddev.cc |

## Programm-Quellen

- **PineStore** (pinestore.cc): Katalog für CC-Programme, Basalt 2 wird dort
  verteilt.
- **tweaked.cc**: offizielle Doku inkl. Guides (GPS, Speaker-Audio, `require`,
  Startup, lokale IPs).
- **CC: Tweaked Changelog**: `rom/help/changelog.md` im Mod oder im Repo
  `cc-tweaked/CC-Tweaked`.

## Wie wir Fremdcode einbinden

1. Datei mit Lizenzkopf nach `lib/<name>.lua`, wie bei `lib/pixelbox_lite.lua`
   (MIT/CC0 ok; GPL nicht in den ausgelieferten Code).
2. Version/Commit und Quelle in einer Kopfzeile vermerken.
3. In `install.lua`-Manifest aufnehmen (CI prüft Imports, siehe
   PR-Template "Installer manifest checked").
4. `luac5.2 -p` muss durchlaufen (keine 5.3+-Syntax).
