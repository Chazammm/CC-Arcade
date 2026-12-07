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

## Folgen für CC-Arcade

1. **`main.lua` startet auf dem Pocket nicht.** `src/hardware.lua` verlangt
   zwei Advanced Monitors und bricht sonst mit
   `"CC-Minecraft Royale needs two Advanced Monitors. Found: 0"` ab. Ein
   Pocket hat keine Monitore. Für ein Spiel auf dem Pocket braucht es eine
   eigene Hardware-Schicht, die `term.current()` als einzigen Bildschirm nutzt.
2. **Speicher**: Das `install.lua`-Manifest hat 821.670 Bytes (55 Dateien),
   also ~82 % des Pocket-Speichers, bevor Reports, Presets, Token und
   Musik-Cache dazukommen. Für eine Pocket-Variante nur die nötigen Dateien
   installieren (eigenes Manifest). Eine statische `require`-Analyse ab
   `startup.lua`/`main.lua` ergibt **36 Dateien mit 548.787 Bytes** für das
   reine Spiel (dynamische `require`s nicht erfasst). Die übrigen ~273 kB
   sind Admin-, Benchmark-, Audit- und Report-Tools (`admin.lua`,
   `simulate.lua`, `compare.lua`, `evo_compare.lua`, `audit_matches.lua`,
   `mechanics_test.lua`, `src/report_sync.lua` usw.). Mit `fs.getFreeSpace("/")`
   nach der Installation messen.
3. **Layout**: 26 × 20 Zeichen, mit Teletext (Pixelbox) **52 × 60 Pixel**.
   Die Arena ist für 3×4-Monitorwände bei Scale 0.5 gebaut und passt so nicht.
   Hochformat nutzen; Karten-Hand als 4 Buttons am unteren Rand.
4. **Eingabe**: `mouse_click(button, x, y)` statt `monitor_touch`. Das
   Spiel wertet derzeit `monitor_touch` aus.
5. **Ein Spieler**: Zwei-Spieler-Gegenüber an zwei Wänden geht nicht. Auf dem
   Pocket ist nur Spieler gegen Bot sinnvoll (Bot existiert: `src/bot.lua`).
6. **Leistung**: Pocket-Computer laufen auf demselben Lua-Thread wie alle
   anderen. Das Terminal ist klein, Rendering ist also billig; teuer bleibt
   die Spiellogik.
7. **Laufzeit**: Ein Pocket läuft, solange er im Inventar eines Spielers ist
   oder auf einem Lectern liegt. Wird er abgelegt oder in eine Kiste gelegt,
   ist er nicht erreichbar (*unverifiziert, im Spiel prüfen*).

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
- `src/hardware.lua` Zeilen 28–66 (Monitor-Pflicht), `README.md` (Ein-Speaker-Modus)
