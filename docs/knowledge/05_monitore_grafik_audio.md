# 05 · Monitore, Grafik, Audio

## Monitore

| | |
|---|---|
| Max. Größe | 8 × 6 Blöcke (Config `monitor.width/height`, Default) |
| Text-Skalierung | `setTextScale(s)`, `s` in 0,5er-Schritten von **0,5 bis 5** |
| Farben | Advanced Monitor: 16 Farben + Touch. Normaler Monitor: nur Graustufen, kein Touch |
| Palette | Jeder Monitor hat **eigene** 16 Palettenfarben (`setPaletteColour`) |
| Touch | `monitor_touch(side, x, y)`, nur Advanced Monitor, Rechtsklick |
| Größe ändern | `monitor_resize(side)`. Danach `getSize()` neu lesen |
| Bandbreite | Server-weit 1.000.000 Bytes/Tick (`monitor_bandwidth`) |
| Sichtweite | Client-Config `monitor_distance` 64 Blöcke |

- Auflösung immer mit `mon.getSize()` lesen, nicht berechnen. Sie hängt von
  Blockzahl **und** Skalierung ab.
- Bei Monitoren über ein Modem-Netz heißt das Peripheral z. B. `monitor_3`.
  Der Name steht in `monitor_touch` als `side`.
- Mehrere Monitore gleichzeitig: Puffer pro Monitor (`window.create(mon, …)`
  mit `setVisible(false)` → zeichnen → `setVisible(true)`) oder eigener
  Zeilenpuffer mit `blit` wie in `src/ui_buffer.lua`.
- Nur geänderte Zeilen senden (Dirty Rows). Jede Änderung geht über das Netz
  an alle Clients in Sichtweite; das kostet Server-Bandbreite.

## Teletext-Pixel (höhere Auflösung)

- Zeichen **128 bis 159** im CC-Zeichensatz sind 2 × 3-Blockgrafiken. Jede
  Zelle wird so zu 6 Subpixeln, aber **mit nur zwei Farben pro Zelle**
  (Vorder- und Hintergrund).
- Bit-Kodierung: Zeichen `128 + n`, die Bits von `n` stehen für die oberen
  fünf Subpixel. Das sechste (unten rechts) ist immer Hintergrund. Für ein
  gesetztes Subpixel unten rechts invertiert man Bits und tauscht die Farben.
- Bibliothek dafür: **Pixelbox Lite** (siehe [07](07_open_source.md)). Sie
  liegt schon als `lib/pixelbox_lite.lua` im Repo und wird von
  `src/pixel_arena.lua` genutzt.
- Bei Farb-Konflikten (mehr als zwei Farben in einer 2×3-Zelle) muss man
  eine Farbe wählen. Pixelbox hat dafür Denoising-Module.

## Paletten-Tricks

- `term.setPaletteColour(colors.red, 0xFF4040)` ändert, wie "red" aussieht.
  Es bleiben trotzdem nur 16 gleichzeitige Farben pro Terminal/Monitor.
- `colors.packRGB` / `unpackRGB` rechnen zwischen 0xRRGGBB und 0–1-Werten.
- Beim Programmende Palette zurücksetzen (`term.native().setPaletteColour(c,
  term.nativePaletteColour(c))`), sonst sieht die Shell falsch aus.

## Speaker

| Methode | Grenzen |
|---|---|
| `playNote(instrument, volume, pitch)` | Volume 0–3, Pitch **0–24 Halbtöne** (12 = Standard). Max. 8 Noten pro Tick (Config) |
| `playSound(name, volume, pitch)` | Volume 0–3, Pitch 0,5–2,0. Name ≤ 512 Zeichen. Ein Sound pro Tick |
| `playAudio(samples, volume)` | Tabelle mit Samples **-128…127**, 48 kHz, max. **128 × 1024** Samples pro Aufruf |
| `stop()` | stoppt Audio |

- `playAudio` gibt `false` zurück, wenn der Puffer voll ist. Dann auf
  `speaker_audio_empty` (Parameter: Speaker-Name) warten und **denselben**
  Puffer erneut senden. CC-Arcade macht das in `src/music.lua`.
- Intern wird das Audio als DFPWM (verlustbehaftet, 1 Bit/Sample) an die
  Clients geschickt. Hohe Frequenzen und leise Passagen klingen deshalb rau.
- Streaming aus dem Web: DFPWM-Datei per `http` holen, mit
  `cc.audio.dfpwm.make_decoder()` in Blöcken von 16 KiB dekodieren:

  ```lua
  local dfpwm = require("cc.audio.dfpwm")
  local speaker = peripheral.find("speaker")
  local decoder = dfpwm.make_decoder()
  for chunk in io.lines("song.dfpwm", 16 * 1024) do
    local buffer = decoder(chunk)
    while not speaker.playAudio(buffer) do
      os.pullEvent("speaker_audio_empty")
    end
  end
  ```

- Ein Speaker spielt nur einen Audio-Stream. Für Musik **und** Effekte
  zwei Speaker nutzen (so ist das CC-Arcade-Setup).
- Konvertieren nach DFPWM: z. B. mit `ffmpeg -i in.mp3 -ac 1 -ar 48000
  -c:a dfpwm out.dfpwm` (ffmpeg hat einen DFPWM-Encoder) oder AUKit/sanjuuni.

## Eingabe auf Monitoren

- Nur `monitor_touch` (keine Maus-Drag-, Scroll- oder Tastatur-Events auf
  Monitoren).
- Touch hat Zeichen-, keine Pixelauflösung. Bei Teletext-Rendering die
  Zielkoordinate grob rechnen und große Buttons verwenden.
