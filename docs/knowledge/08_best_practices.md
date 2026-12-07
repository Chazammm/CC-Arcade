# 08 · Best Practices für CC-Arcade

Regeln, abgeleitet aus 01 bis 07 und dem aktuellen Code. Jede Regel nennt
den Grund, damit man sie bewusst brechen kann.

## Speicher (wichtigster Engpass)

- Limit: **1.000.000 Bytes pro Computer** (ATM10-Default).
- Stand 2026-12-07 (Branch `pocket-vs-bot`): Die 60 Dateien im
  `install.lua`-Manifest sind zusammen **865.480 Bytes**, also schon ~87 %. Dazu kommen Reports, Deck-Presets,
  der GitHub-Token und gecachte Musik.
- Folgen:
  - Vor jedem neuen Asset/Modul die Manifest-Summe prüfen (Python-Einzeiler
    unten, eignet sich als CI-Check).
  - Sprites und Tabellen kompakt halten (Strings statt verschachtelter
    Tabellen, keine Kommentar-Romane in ausgelieferten Dateien).
  - Musik streamen statt speichern. Reports nach Upload löschen/rotieren.
  - Alternative bei Bedarf: Disk Drive + Floppy (125 kB) oder ein zweiter
    Computer, der Assets per Modem liefert.

```bash
python3 - <<'EOF'
import re, os
s = open('install.lua').read(); b = s[s.index('local files = {'):]; b = b[:b.index('\n}')]
print(sum(os.path.getsize(f) for f in re.findall(r'"([^"]+)"', b) if os.path.exists(f)))
EOF
```

## Pocket Computer (Zielgerät)

Siehe [10](10_pocket_computer.md) und `docs/ARCADE_DEVELOPMENT.md`: Der
Pocket-Modus existiert (`main.lua` → Arcade-Launcher). Auf 26 × 20 und
22 × 14 testen, `mouse_click`/`term_resize` verarbeiten, ein Speaker für
alles. Speicher ist mit 865.480 Bytes Manifest schon bei ~87 %.

## Syntax und Laufzeit

- Nur Lua-5.2-Syntax. `luac5.2 -p` in der CI ist Pflicht (kein `//`, `&`,
  `<<`, `<const>`).
- Keine Annahmen über Integer: `math.floor` vor `%d`, Report-Zahlen immer
  über `string.format`.
- Echtzeit nur mit `os.epoch("utc")`. Nie `os.time()`/`os.epoch()` ohne
  `"utc"` für Messungen nutzen (liefern Ingame-Zeit).
- Lange Berechnungen (Simulation, Benchmarks auf echter Hardware) alle 1 bis
  2 s yielden (`queueEvent`/`pullEvent`-Muster in 03). Grenze sind 7 s.
- In der Hauptschleife `os.pullEventRaw()` ohne Filter, dann verteilen.
  Timer-IDs vergleichen.
- Spiellogik mit gemessenem Delta fortschreiben. Timer werden auf 50-ms-Ticks
  gerundet und bei Server-Lag verzögert.

## Rendering

- Pro Frame nur geänderte Zeilen mit `blit` senden (`src/ui_buffer.lua`).
  Spart Server-Bandbreite (Limit 1 MB/Tick für alle Monitore).
- `getSize()` nach `setTextScale` und bei `monitor_resize` neu lesen.
- Paletten pro Monitor setzen und beim Beenden zurücksetzen.
- Teletext-Pixel: max. zwei Farben pro 2×3-Zelle einplanen.
- Hardware-Reihenfolge: Monitore per Name sortieren (macht `src/hardware.lua`)
  oder Namen in `config.lua` festlegen. Bei `peripheral_detach` sauber
  pausieren statt abstürzen.

## Audio

- Musik und SFX auf getrennten Speakern.
- `playAudio` nur nachschieben, wenn es `true` liefert. Sonst auf
  `speaker_audio_empty` **mit passendem Speaker-Namen** warten.
- Max. 128 × 1024 Samples pro Aufruf, 16-KiB-DFPWM-Chunks sind üblich.
- `playNote`: max. 8 pro Tick; `playSound`: 1 pro Tick, sonst `false`.

## Peripherals und Mods

- Typen per `probe.lua` (06) prüfen. Bei Advanced Peripherals 0.8 auf
  `snake_case` und `peripheralDisabled` achten; Rückgaben `nil, err` prüfen.
- Inventar-/Mod-Calls sind Main-Thread-Calls (≥ 1 Tick). Nie im Render-Pfad
  aufrufen, bündeln oder mit `parallel` gleichzeitig absetzen.
- Wired Modems nach dem Umbau per Rechtsklick wieder aktivieren; Namen
  ändern sich dabei ggf. (`monitor_0` → `monitor_5`).

## HTTP und Updates

- `install.lua` lädt von `raw.githubusercontent.com`. Bei privatem Repo
  braucht es ein Token (bereits im Installer behandelt).
- Lokale/private IPs sind gesperrt. Für einen lokalen Musik-Server muss der
  Server-Admin `http.rules` anpassen.
- Max. 16 parallele Requests pro Computer.

## Testen

- Host-CI (Lua 5.2 + 5.4) prüft Logik, nicht CC-Verhalten. Für alles mit
  Peripherals, Timing oder Monitoren gilt: echte Messung in ATM10, mit
  `_HOST`, Commit und Datum dokumentieren (`docs/AUDIT_REGISTER.md`).
- Für schnelle Tests ohne Server: CCEmuX (Cobalt-nah) oder CraftOS-PC
  (komfortabler, aber PUC-Lua). Abweichungen gegen echte Hardware prüfen.
- Doku nur aus tweaked.cc und der passenden Mod-Version übernehmen. Viele
  Beispiele im Netz sind für CC 1.8x, Advanced Peripherals 0.7 oder
  Minecraft 1.12–1.20.
