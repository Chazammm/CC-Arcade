# Wissenslibrary: CC: Tweaked in ATM10 8.6

Nachschlagewerk für alle künftigen Arbeiten an CC-Arcade (Mensch und KI).
Stand der Recherche: **2026-12-07**. Jede Aussage hat eine Quelle in
[09_quellen.md](09_quellen.md) oder ist als *unverifiziert* markiert.

> **Begriff:** "ATM 8.6" heißt hier **All the Mods 10, Pack-Version 8.6**
> (Minecraft 1.21.1, NeoForge). Das ältere Modpack *All the Mods 8* endet bei
> Version 1.1.0 und läuft auf Minecraft 1.19.2. Das Repo zielt durchgehend auf
> ATM10, siehe [README.md](../../README.md).

## Kurzfassung (die wichtigsten Fakten)

| Thema | Wert in ATM10 8.6 |
|---|---|
| Minecraft / Loader | 1.21.1 / NeoForge 21.1.266 |
| CC: Tweaked | **1.120.2** (`cc-tweaked-1.21.1-forge-1.120.2.jar`), `os.version()` = `CraftOS 1.9` |
| Lua-VM | Cobalt (Lua 5.2 + Teile von 5.3/5.5), **keine** Integer, **keine** Bit-Operatoren `& | ~ << >> //` |
| Advanced Peripherals | **0.8.2a** (`AdvancedPeripherals-1.21.1-0.8.2a.jar`), Peripheral-Typen jetzt `snake_case` |
| Yield-Limit | 7 s ohne Yield → "Too long without yielding", nach weiteren 1,5 s harter Abbruch |
| Event-Queue | max. 256 Events, danach werden neue **still verworfen** |
| Timer | `os.startTimer(t)` wird auf `round(t / 0.05)` Ticks gerundet |
| Speicher | 1.000.000 Bytes pro Computer, 125.000 pro Diskette |
| HTTP | an; 16 Requests, 4 Websockets pro Computer |
| Monitor-Bandbreite | 1.000.000 Bytes pro Tick (Server-weit) |
| Pocket Computer | 26 × 20 Zeichen, 1 Upgrade (`back`), kein Monitor/Modem-Netz, gleiche 1 MB |

## Inhalt

1. [01_versionen_atm10.md](01_versionen_atm10.md): Versionen, Config-Werte, wie man sie im Spiel prüft
2. [02_lua_cobalt.md](02_lua_cobalt.md): Lua-Dialekt, Unterschiede zu PUC-Lua 5.2/5.4 und zur CI
3. [03_laufzeit_events.md](03_laufzeit_events.md): Scheduler, Yields, Events, Timer, `parallel`
4. [04_api_referenz.md](04_api_referenz.md): Globals und `cc.*`-Module kompakt, was neu ab 1.114 ist
5. [05_monitore_grafik_audio.md](05_monitore_grafik_audio.md): Monitore, `blit`, Paletten, Teletext-Pixel, Speaker
6. [06_peripherals_atm10.md](06_peripherals_atm10.md): Eingebaute, generische und Mod-Peripherals (Advanced Peripherals 0.8, Create, Mekanism …)
7. [07_open_source.md](07_open_source.md): Bibliotheken, Emulatoren, Tooling
8. [08_best_practices.md](08_best_practices.md): Regeln für Code in diesem Repo
9. [09_quellen.md](09_quellen.md): Quellen
10. [10_pocket_computer.md](10_pocket_computer.md): **Zielgerät Noisy Advanced Pocket Computer**: 26 × 20, ein Upgrade-Slot, Stand des Pocket-Modus

Ergänzend: [docs/ARCADE_DEVELOPMENT.md](../ARCADE_DEVELOPMENT.md) beschreibt die Spiel-Schnittstelle (`lib/arcade.lua`) für neue Pocket-Spiele.

## Pflege

- Wenn ATM10 ein Update bekommt: Versionen in 01 prüfen (In-Game-Skript dort)
  und den Changelog-Abschnitt in 04 ergänzen.
- Hardware-Beobachtungen (echte Messungen auf dem Server) gehören mit Datum
  und Commit in die jeweilige Datei, markiert als **VERIFIED_HARDWARE** wie in
  [docs/AUDIT_REGISTER.md](../AUDIT_REGISTER.md).
