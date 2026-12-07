# 04 · API-Referenz kompakt (CC: Tweaked 1.120.2)

Vollständige Doku: <https://tweaked.cc/>. Die Seite zeigt immer die **neueste**
Version (zurzeit 1.122.0). Bei Methoden mit `@since`-Angabe > 1.120.2 aufpassen.

## Globale APIs

| API | Wofür | Wichtigste Funktionen |
|---|---|---|
| `term` | aktuelles Terminal | `write`, `blit(text, fg, bg)`, `setCursorPos`, `getSize`, `clear`, `clearLine`, `setTextColour`, `setBackgroundColour`, `setPaletteColour(c, r, g, b)` / `(c, 0xRRGGBB)`, `getPaletteColour`, `redirect(target)`, `current()`, `native()`, `setCursorBlink`, `scroll` |
| `window` | Unterfenster / Puffer | `window.create(parent, x, y, w, h, visible)` → Fenster mit `term`-Methoden plus `setVisible`, `redraw`, `reposition`, `getLine(y)` |
| `colors`/`colours` | Farbkonstanten (Bitmasken 1…32768) | `toBlit(c)`, `fromBlit(ch)`, `packRGB`, `unpackRGB`, `combine`, `subtract`, `test` |
| `paintutils` | einfache Grafik | `drawPixel`, `drawLine`, `drawBox`, `drawFilledBox`, `loadImage`, `drawImage` |
| `peripheral` | Geräte | `getNames()`, `getType(name)` (mehrere Rückgaben möglich), `hasType(name, t)`, `wrap(name)`, `find(type, filter)`, `call(name, method, …)`, `getMethods(name)`, `getName(wrapped)` |
| `fs` | Dateisystem | `open(path, mode)` (`r`, `w`, `a`, `rb`, `wb`, `r+`, `w+`), `list`, `exists`, `isDir`, `makeDir`, `delete`, `move`, `copy`, `getSize`, `getFreeSpace`, `getCapacity`, `combine`, `getName`, `getDir`, `find(glob)`, `attributes` |
| `io` | Lua-io-Subset | `io.open`, `io.lines`, `io.read`, `io.write` (kein `popen`) |
| `os` | System (CC-eigen) | `pullEvent`, `pullEventRaw`, `queueEvent`, `startTimer`, `cancelTimer`, `setAlarm`, `epoch`, `clock`, `time`, `date`, `day`, `getComputerID`, `getComputerLabel`, `setComputerLabel`, `reboot`, `shutdown`, `version` |
| `http` | Web | `get(url, headers, binary)`, `post`, `request{url=…, method=…, body=…, headers=…, binary=…, timeout=…}` (asynchron), `checkURL`, `websocket(url)`, `websocketAsync` |
| `textutils` | Serialisierung | `serialise`/`unserialise` (Lua-Tabellen), `serialiseJSON`/`unserialiseJSON`, `urlEncode`, `formatTime`, `slowPrint`, `pagedPrint`, `tabulate` |
| `settings` | persistente Einstellungen | `define(name, {default=…, type=…, description=…})`, `get`, `set`, `unset`, `save(path)`, `load(path)` (Datei `.settings`) |
| `parallel` | Coroutinen | `waitForAny`, `waitForAll` |
| `rednet` | Netzwerk über Modems | `open(side)`, `send(id, msg, proto)`, `broadcast`, `receive(proto, timeout)`, `host`, `lookup(proto, host, timeout)` (Timeout seit 1.118.0) |
| `gps` | Position | `locate(timeout)` (braucht 4 GPS-Hosts) |
| `shell` / `multishell` | Programme | `shell.run`, `shell.dir`, `shell.resolve`, `shell.getRunningProgram`, `multishell.launch` |
| `keys` | Tastencodes | `keys.enter`, `keys.getName(code)` |
| `redstone`/`rs` | Redstone | `getInput(side)`, `setOutput`, `getAnalogInput`, `setBundledOutput` |
| `disk`, `turtle`, `pocket`, `commands` | spezielle Geräte | nur auf passenden Computern |
| `vector` | 3D-Vektoren | `vector.new(x, y, z)` |
| `help` | Hilfe-System | |

### `term.blit`

`term.blit(text, textColours, backgroundColours)`: alle drei Strings gleich
lang. Farben als Hex-Ziffer `0`–`f` (Blit-Code, `colors.toBlit(colors.red) == "e"`).
Das ist der schnellste Weg, eine Zeile zu zeichnen. CC-Arcade nutzt ihn in
`src/ui_buffer.lua` (Dirty-Row-Blit).

## Module (`require("cc.…")`)

| Modul | Inhalt |
|---|---|
| `cc.expect` | `expect(index, value, "type", …)`, `field(tbl, key, …)`, `range(n, min, max)`: Argumentprüfung |
| `cc.pretty` | Pretty-Printer: `pretty.print(pretty.pretty(value))` |
| `cc.strings` | `wrap(text, width)`, `ensure_width`, `split(str, sep)` (seit 1.112.0) |
| `cc.completion`, `cc.shell.completion` | Tab-Vervollständigung |
| `cc.audio.dfpwm` | `make_decoder()`, `make_encoder()`, `decode`, `encode` |
| `cc.image.nft` | NFT-Bilder laden/zeichnen |
| `cc.require` | `make(env, dir)`: eigenes `require` bauen |
| `cc.base64` | Base64 (seit 1.119.0, in ATM10 8.6 vorhanden) |

## Änderungen 1.114 bis 1.120.2 (alles in ATM10 8.6 verfügbar)

- 1.114.0: Redstone-Relay-Peripheral, `math.atan(y, x)`.
- 1.115.0: Pocket Computer auf Lecterns; bessere Fehlermeldungen bei `nil`-Keys; Quellinfos bei `parallel`-Fehlern.
- 1.116.0: `turtle.getEquippedLeft/Right`, Terminalgröße per Komponente `computercraft:terminal_size`, `__lt`/`__le` für gemischte Typen gefixt.
- 1.116.2: Create-6-Kompatibilität; Fix für Regex-DoS in Patterns.
- 1.117.0: Maus auf Pocket am Lectern; Websocket `getResponseHeaders`; Potion-Effekte und Map-Farbe in Item-/Block-Details.
- 1.117.1: Länge von `speaker.playSound`-Namen begrenzt (512 Zeichen).
- 1.118.0: Timeout für `rednet.lookup`; `commands.getEntity`.
- 1.119.0: `cc.base64`, `commands.getDimension`, `table.create`, genaue Float-Ausgabe.
- 1.120.0: `parallel.waitForAll` kann neue Funktionen nachstarten; strengere HTTP-IP-Filter.
- 1.120.2: Bugfixes (u. a. Shell-Crash, wenn `read()` nicht yieldet).

**Nicht** in ATM10 8.6 (erst ab 1.121/1.122): beliebige HTTP-Verben in
`http.request`, `Websocket.close()` mit Close-Frame, neue Upgrade-API,
Cobalt 0.9.10 (Division durch 0 wie PUC-Lua).

## HTTP-Hinweise

- Zugriffe auf lokale/private IPs (127.0.0.1, 192.168.x, 10.x …) sind
  standardmäßig **gesperrt**. Freigabe nur in der Server-Config (Guide
  "Allowing access to local IPs").
- `http.get` blockiert (yieldet) bis zur Antwort. `http.request` ist
  asynchron und liefert `http_success`/`http_failure`.
- Seit 1.109.0 liefern Dateien, HTTP und Websockets immer die Original-Bytes
  (kein UTF-8-Umkodieren mehr). Nicht-ASCII-Text kommt deshalb als Bytes an.
- Max. 16 gleichzeitige Requests pro Computer (ATM10-Config).
