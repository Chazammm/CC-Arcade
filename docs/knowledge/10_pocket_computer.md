# 10 · Zielgerät: Noisy Advanced Pocket Computer

Stand 2026-12-07. Der Nutzer betreibt CC-Arcade-Code auf einem
**Noisy Advanced Pocket Computer** (Advanced Pocket Computer mit
Speaker-Upgrade). Werte gelten für CC: Tweaked 1.120.2 mit Default-Config.

## Eckdaten

| | Pocket Computer | zum Vergleich: Computer |
|---|---|---|
| Terminal | **26 × 20 Zeichen** (`DEFAULT_POCKET_TERM_WIDTH/HEIGHT`, Config `pocket_computer.width/height`) | 51 × 19 |
| Farbe / Maus | Advanced: 16 Farben, `mouse_click`/`mouse_drag`/`mouse_scroll`/`mouse_up`, Tastatur | gleich |
| Speicher | gleiches Limit `computer_space_limit` = **1.000.000 Bytes** | gleich |
| Upgrade-Slots | **einer** (Rückseite, Peripheral-Name `back`) | 6 Seiten |
| Peripherals | nur das Upgrade; sonst nichts anschließbar | beliebig über Modems |
| Ausnahme | Auf einem **Lectern** (seit 1.115.0) hängt sich seit 1.117.0 das Peripheral **unter** dem Lectern an, und Maus-Eingabe geht | |
| `pocket`-API | `pocket.equipBack()`, `pocket.unequipBack()` (Main-Thread-Calls) | gibt es nicht |

Die Terminalgröße kann seit 1.116.0 pro Gerät über die Item-Komponente
`computercraft:terminal_size` abweichen. Deshalb immer `term.getSize()` lesen.

## "Noisy" = Speaker-Upgrade

- `peripheral.find("speaker")` bzw. `peripheral.wrap("back")` liefert einen
  normalen `speaker`: `playNote`, `playSound`, `playAudio`, `stop`, gleiche
  Grenzen wie in [05](05_monitore_grafik_audio.md).
- Der Ton kommt von der **Position des Spielers**, der den Pocket hält
  (`PocketSpeakerPeripheral` nutzt die Entity-Position). Das Licht am Pocket
  leuchtet, solange er Ton macht.
- Nur **ein** Speaker. Musik und SFX teilen sich das Gerät. CC-Arcade
  unterstützt diesen Ein-Speaker-Modus laut README ("One-speaker setups still
  work").
- Wegen nur einem Slot: Speaker **oder** Modem, nicht beides. Kein Rednet
  ohne Upgrade-Wechsel (`pocket.equipBack()` holt ein Wireless-/Ender-Modem
  aus dem Inventar und tauscht).

## Stand in CC-Arcade (Branch `pocket-vs-bot`)

Der Pocket wird bereits voll unterstützt (Commits bis `e04f220`):

- `main.lua` erkennt den Pocket über die globale `pocket`-API und startet
  den **Arcade-Launcher** (`src/console.lua`) mit CC-Royale gegen den Bot,
  Minesweeper und Naga Snake. `main royale` startet CC-Royale direkt.
- `src/hardware.lua` nutzt im Pocket-Modus `term.current()` als einzigen
  Bildschirm (prüft `isColor()`) und `back` als Speaker, wenn dort einer
  steckt. Musik und SFX teilen sich dann diesen einen Speaker.
- Rendering über `src/pocket_render.lua` bzw. `lib/arcade.lua`
  (PixelBox-Canvas, Buttons, Zonen, Wischgesten).
- Eingabe: `mouse_click` (Linksklick), `term_resize`, Taste **Q** zum
  Verlassen. Die Arena-Variante bleibt bei `monitor_touch`.
- Getestete Größen: 26 × 20 und 22 × 14. Darunter pausiert die Arcade.
- Entwicklerleitfaden mit Spiel-Schnittstelle (`new`, `draw`, `input`,
  `step`, `tick`): [docs/ARCADE_DEVELOPMENT.md](../ARCADE_DEVELOPMENT.md).

## Worauf man weiter achten muss

1. **Speicher**: Das `install.lua`-Manifest auf `pocket-vs-bot` umfasst
   **60 Dateien mit 865.480 Bytes**, also ~87 % des Pocket-Limits von
   1.000.000 Bytes, bevor Reports, Presets, Token und Musik-Cache dazukommen.
   Der Installer hat schon einen platzsparenden Update-Modus ("low-space
   atomic update"). Trotzdem ist jedes neue Spiel oder Sprite spürbar.
   Mit `fs.getFreeSpace("/")` nach dem Update messen. Falls es eng wird:
   Admin-, Benchmark- und Audit-Tools (`admin.lua`, `simulate.lua`,
   `compare.lua`, `evo_compare.lua`, `audit_matches.lua`,
   `mechanics_test.lua`) nicht auf den Pocket installieren.
2. **Teletext-Auflösung**: 26 × 20 Zeichen ergeben mit PixelBox 52 × 60
   Pixel, aber nur zwei Farben pro 2×3-Zelle.
3. **Ein Upgrade-Slot**: Speaker **oder** Modem. Rednet/Multiplayer über
   Funk ginge nur mit Tausch per `pocket.equipBack()`.
4. **Leistung**: Pocket-Computer laufen auf demselben Lua-Thread wie alle
   anderen Computer des Servers. Rendering ist bei 26 × 20 billig, teuer
   bleibt die Royale-Simulation.
5. **Laufzeit**: Ein Pocket läuft, solange er im Inventar eines Spielers ist
   oder auf einem Lectern liegt (*unverifiziert, im Spiel prüfen*).

## Schnelltest auf dem Gerät

```lua
print(_HOST)
print("pocket:", pocket ~= nil, "colour:", term.isColour())
print("size:", term.getSize())
print("free:", fs.getFreeSpace("/"), "/", fs.getCapacity("/"))
local sp = peripheral.find("speaker")
print("speaker:", sp ~= nil, peripheral.getNames()[1])
if sp then sp.playNote("bell", 1, 12) end
```

## Quellen

- `Config.java`: `DEFAULT_POCKET_TERM_WIDTH = 26`, `DEFAULT_POCKET_TERM_HEIGHT = 20`
- `ConfigSpec.java`: Abschnitt `pocket_computer` (width/height)
- `PocketAPI.java`: `equipBack`, `unequipBack` (`mainThread = true`)
- `PocketSpeakerPeripheral.java`: Ton an Entity-Position, Licht bei Ton
- Changelog 1.115.0 (Lectern), 1.116.0 (`terminal_size`), 1.117.0 (Maus und Peripheral unter dem Lectern)
- Branch `pocket-vs-bot`: `main.lua`, `src/hardware.lua` (`hardware.init(pocketMode)`), `src/console.lua`, `install.lua`, `docs/ARCADE_DEVELOPMENT.md`
