# 01 · Versionen und Config in ATM10 8.6

## Pack

| | |
|---|---|
| Pack | All the Mods 10, Version **8.6** (CurseForge-File 9620701, 14.11.2026) |
| Minecraft | 1.21.1 |
| Loader | NeoForge 21.1.266 |
| Inhalt von 8.6 | Nur Quest-Fixes und Kleinkram, keine Änderungen an Computer-Mods |

Quellen: CurseForge-Dateiseite 8.6, BacoNetworks-Updatepost, ForgeBase (siehe 09).

## CC: Tweaked

- **1.120.2** ist seit Pack 8.1 enthalten (`cc-tweaked-1.21.1-forge-1.120.2.jar`).
- Das Pack-Manifest verweist zusätzlich auf die CurseForge-Datei `1.113.1`.
  Laut `docs/ARCADE_DEVELOPMENT.md` wählt der NeoForge-Loader bei zwei JARs
  derselben Mod-ID die neuere, also läuft **1.120.2**. Im Zweifel `_HOST`
  im Spiel prüfen (Skript unten).
- Die CC-Arcade-Reports melden `OS_VERSION|CraftOS 1.9`, das passt zu 1.120.x.
- Neuere Releases (1.121.0, 1.122.0) sind **nicht** in ATM10 8.6. Features
  daraus (z. B. beliebige HTTP-Verben) nicht verwenden.

Versionsverlauf in ATM10 (laut ForgeBase): 2.37 → 1.115.0, 4.3 → 1.116.0,
4.6 zurück auf 1.113.1, 5.3 → 1.116.2, 6.2 → 1.117.1, 7.1 → 1.120.0, 8.1 → 1.120.2.

## Advanced Peripherals

- **0.8.2a** (`AdvancedPeripherals-1.21.1-0.8.2a.jar`).
- 0.8 ist ein großer Bruch gegenüber 0.7, Details in [06](06_peripherals_atm10.md).
- `World.givePlayerBookOnJoin = false` im Pack.

## Server-Config `computercraft-server.toml` (ATM10 = Mod-Defaults)

| Schlüssel | Wert | Bedeutung für uns |
|---|---|---|
| `computer_space_limit` | 1.000.000 B | Gesamter Speicher pro Computer: Code + Assets + Reports + Musik-Cache |
| `floppy_space_limit` | 125.000 B | |
| `maximum_open_files` | 128 | Datei-Handles immer schließen |
| `execution.computer_threads` | 1 | **Alle** Computer des Servers teilen sich einen Lua-Thread |
| `execution.max_main_computer_time` | 5 ms | Budget pro Computer und Tick für Main-Thread-Aufgaben (Peripheral-Calls) |
| `execution.max_main_global_time` | 10 ms | Budget für alle Computer zusammen |
| `http.enabled` / `websocket_enabled` | true / true | |
| `http.max_requests` / `max_websockets` | 16 / 4 | pro Computer |
| `http.bandwidth.global_download/upload` | 32 MiB/s | |
| `peripheral.modem_range` | 64 | Wireless Modem; 384 in großer Höhe; Sturm reduziert nicht |
| `peripheral.monitor_bandwidth` | 1.000.000 B/Tick | ca. 40 volle Monitore |
| `peripheral.max_notes_per_tick` | 8 | `speaker.playNote` pro Tick |
| `peripheral.command_block_enabled` | false | |
| `command_require_creative` | true | Command Computer nur Creative+OP |
| `turtle.advanced_fuel_limit` | 100.000 | |
| `disabled_generic_methods` | leer | Alle generischen Methoden (Inventar, Tanks, Energie) aktiv |

Client (`computercraft-client.toml`): `monitor_distance` 64 Blöcke,
`monitor_renderer` BEST.

Server-Admins können diese Werte ändern. Auf einem fremden Server nie davon
ausgehen, sondern messen.

## Im Spiel prüfen

```lua
-- versions.lua: auf dem Zielcomputer ausführen
print("host:", _HOST)            -- z. B. "ComputerCraft 1.120.2 (Minecraft 1.21.1)"
print("os:", os.version())       -- "CraftOS 1.9"
print("lua:", _VERSION)          -- "Lua 5.2" (Cobalt)
print("free:", fs.getFreeSpace("/"), "of", fs.getCapacity("/"))
print("http:", http ~= nil)
for _, name in ipairs(peripheral.getNames()) do
  print(name, table.concat({ peripheral.getType(name) }, ","))
end
```

`_HOST` enthält Mod- und Minecraft-Version. Es lohnt sich, `_HOST` zusätzlich
zu `OS_VERSION` in die Mechanics-Reports zu schreiben.
