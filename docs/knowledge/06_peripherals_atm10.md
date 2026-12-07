# 06 · Peripherals in ATM10 8.6

Faustregel: **Peripheral-Typen und Methoden immer im Spiel prüfen**, bevor
Code darauf baut. Mod-Peripherals ändern sich zwischen Versionen öfter als
CC selbst (Warnung auf tweaked.cc "Incompatibilities between versions").

```lua
-- probe.lua: alle Geräte mit Typen und Methoden auflisten
for _, name in ipairs(peripheral.getNames()) do
  print(name .. " [" .. table.concat({ peripheral.getType(name) }, ",") .. "]")
  local methods = peripheral.getMethods(name) or {}
  table.sort(methods)
  print("  " .. table.concat(methods, " "))
end
```

## Eingebaut in CC: Tweaked

| Typ | Block | Kernmethoden |
|---|---|---|
| `monitor` | (Advanced) Monitor | alle `term`-Methoden + `setTextScale`, `getTextScale` |
| `speaker` | Speaker | `playNote`, `playSound`, `playAudio`, `stop` |
| `modem` | Wired/Wireless/Ender Modem | `open`, `close`, `isOpen`, `transmit`, `isWireless`; Wired: `getNamesRemote`, `getTypeRemote`, `callRemote`, `getNameLocal` |
| `drive` | Disk Drive | `isDiskPresent`, `getMountPath`, `playAudio` (Music Discs), `ejectDisk` |
| `printer` | Printer | `newPage`, `write`, `endPage`, `getInkLevel`, `getPaperLevel` |
| `computer` | anderer Computer | `turnOn`, `shutdown`, `reboot`, `getID`, `isOn` |
| `redstone_relay` | Redstone Relay (seit 1.114.0) | wie `redstone`-API, aber als Peripheral übers Netz |
| `command` | Command Block | in ATM10 **deaktiviert** |

Wired Modem: Geräte am Kabelnetz werden erst nach **Rechtsklick auf das
Modem** (rot = verbunden) als Peripheral sichtbar. Namen wie `monitor_0`,
`speaker_2` werden vergeben und bleiben stabil, solange die Modems bleiben.

## Generische Peripherals (beliebige Mod-Blöcke)

CC macht Blöcke anderer Mods über NeoForge-Capabilities automatisch
ansprechbar. Ein Block kann mehrere Typen gleichzeitig haben
(`peripheral.hasType(name, "inventory")`).

| Typ | Methoden |
|---|---|
| `inventory` | `size()`, `list()`, `getItemDetail(slot)`, `getItemLimit(slot)`, `pushItems(toName, fromSlot, limit, toSlot)`, `pullItems(fromName, fromSlot, limit, toSlot)` |
| `fluid_storage` | `tanks()`, `pushFluid(toName, limit, fluidName)`, `pullFluid(fromName, limit, fluidName)` |
| `energy_storage` | `getEnergy()`, `getEnergyCapacity()` |

Alle Inventar-Methoden sind Main-Thread-Calls (je ≥ 1 Tick, siehe
[03](03_laufzeit_events.md)). `pushItems`/`pullItems` gehen nur zwischen
Geräten im **selben** Modem-Netz.

## Advanced Peripherals 0.8.2a

Wichtig: Fast alle Tutorials und KI-Antworten im Netz beziehen sich auf
**0.7**. 0.8 hat bewusst gebrochen (Changelog 0.8):

- **Peripheral-Typen jetzt `snake_case`** (vorher camelCase). Beispiel:
  früher `playerDetector`, jetzt vermutlich `player_detector`. Den genauen
  Namen mit `probe.lua` prüfen. Robust suchen:
  `peripheral.find("player_detector") or peripheral.find("playerDetector")`.
- **Deaktivierte Peripherals** liefern beim Wrappen nicht mehr `nil`,
  sondern ein Objekt, das nur die Funktion `peripheralDisabled` hat.
  Prüfen: `if dev.peripheralDisabled then … end`.
- **ME Bridge und RS Bridge sind vereinheitlicht** (gleiche Methoden).
- `importItemFromPeripheral` ist in `importItem` aufgegangen. Richtungen
  brauchen ein `@`: `importItem(filter, "@north")`. Ohne `@` ist das Ziel
  ein Peripheral-Name.
- Chat Box: `sendMessageToPlayer` usw. entfernt; stattdessen `player = "Name"`
  im Options-Table.
- Item-"Fingerprints" entfallen; Schlüssel heißt jetzt `nbt` (CC-nbtHash).
- AR Goggles sind ersetzt durch **Smart Glasses** (5 Peripheral-Slots,
  Module Overlay/Keyboard/Hotkey/Night Vision).
- Neu: Distance Detector, Fluid Detector, Gas Detector (Mekanism-Chemicals),
  Smart Rail, Saddle Turtle, AE2 Cable P2P Tunnel.

Blöcke in ATM10 (ForgeBase): Block Reader, Environment Detector, Geo
Scanner, Player Detector, Chat Box, Energy/Fluid/Gas Detector, Distance
Detector, NBT Storage, Smart Rail, Colony Integrator (MineColonies), ME
Bridge, RS Bridge, Inventory Manager, Chunk Controller; Turtle-Upgrades:
Weak/End/Husbandry/Overpowered Automata Core; Pocket-Upgrades: Environment
Detector, Player Detector, Chat Box (deren Events werden auf Pocket nicht
unterstützt).

### ME/RS Bridge (0.8-Doku, Stand Preview, im Spiel verifizieren)

- Abfragen: `isConnected()`, `isOnline()`, `getItem(filter)`, `getItems(filter)`,
  `getFluids`, `getChemicals`, `getCraftableItems`, `getCells()`, `getDrives()`
- Transfer: `importItem(filter, target)`, `exportItem(filter, target)`,
  analog für Fluid/Chemical. Filter z. B. `{ name = "minecraft:iron_ingot", count = 64 }`
- Speicher/Energie: `getTotalItemStorage`, `getUsedItemStorage`,
  `getAvailableItemStorage`, `getStoredEnergy`, `getEnergyUsage`
- Crafting: `craftItem(filter)` → Job-Objekt (`isDone`, `getMissingItems`,
  `cancel` …), `getCraftingTasks()`, `isCraftable(filter)`
- Events: `me_crafting` / `rs_crafting` mit `(error, id, debugMessage)`
- Fehler kommen als `nil, "Meldung"` zurück, nicht als Exception.

Doku: <https://docs.advanced-peripherals.de/0.8/>.

## Mods mit eigener CC-Integration

| Mod | In ATM10 | Was | Sicherheit |
|---|---|---|---|
| Create 6 | ja | Display Link, Speedometer, Stressometer, Rotation Speed Controller, Sequenced Gearshift, Train Station (inkl. Fahrpläne per Lua) | Create-Wiki; CC 1.116.2 hat Create-6-Fix |
| Mekanism | ja | Maschinen und Multiblocks (Reaktoren, Induktionsmatrix, Turbinen) lesbar/steuerbar | Mekanism-Doku nennt CC-Support; Methoden im Spiel prüfen |
| Powah | ja | über Advanced Peripherals (Energiezellen, Generatoren, Reaktor) | AP-Doku (0.8 listet Powah) |
| Applied Energistics 2 | ja | über AP ME Bridge; ATM10 nutzt Floppy im AE-Disk-Cell-Rezept | ForgeBase |
| Refined Storage | ja | über AP RS Bridge | Modlist |
| Integrated Dynamics | ja | AP-Integration in 0.7 (Variable Store), in 0.8-Doku nicht gelistet | unverifiziert |
| MineColonies | ja | AP Colony Integrator | ForgeBase |
| PneumaticCraft | ja | Drone Interface (Rezept nutzt Wireless Modem) | ForgeBase |
| Create Crafts & Additions | wahrscheinlich | eigener CC-Peripheral-Support | ForgeBase verlinkt Guide; unverifiziert |

Für CC-Arcade relevant sind vor allem Monitor, Speaker, Wired Modem und ggf.
Player Detector (Spieler am Automaten erkennen) und Chat Box (Ergebnisse in
den Chat).
