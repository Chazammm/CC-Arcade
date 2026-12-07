# 02 · Lua in CC: Tweaked (Cobalt)

CC: Tweaked führt Lua nicht mit PUC-Lua aus, sondern mit **Cobalt**, einer
Lua-VM in Java. Basis ist **Lua 5.2** (`_VERSION == "Lua 5.2"`), ergänzt um
einzelne Features aus 5.3 und 5.5 und einige alte 5.0/5.1-Funktionen.
Referenz: <https://tweaked.cc/reference/feature_compat.html>.

## Was es gibt (und PUC-Lua 5.2 so nicht hat)

| Feature | Herkunft | Hinweis |
|---|---|---|
| `utf8`-Bibliothek, `\u{XXXX}` | 5.3 | |
| `string.pack` / `unpack` / `packsize` | 5.3 | gut für Binärformate (z. B. Audio-Header) |
| `table.move` | 5.3 | |
| `coroutine.isyieldable` | 5.3 | |
| `math.atan(y, x)` | 5.3 | seit CC 1.114.0 |
| Metamethoden in `table.*`, `ipairs` | 5.3 | `ipairs` nutzt `__index`, **kein** `__ipairs` |
| `table.create(n)` | 5.5 | seit CC 1.119.0 (Cobalt 0.9.9), also in 1.120.2 vorhanden |
| Floats werden round-trip-genau gedruckt | 5.5 | seit 1.119.0, beeinflusst `tostring` von Brüchen |
| `unpack`, `loadstring`, `table.maxn`, `math.log10`, `math.pow`, `math.ldexp`, `math.frexp` | 5.1 | **nicht entfernt**, existieren weiter |
| `table.getn`, `table.foreach(i)`, `math.mod`, `string.gfind` | 5.0 | existieren |
| `bit32` | 5.2 | vorhanden |
| `getfenv` / `setfenv` | 5.1 | nur teilweise (nur für Funktionen mit `_ENV`-Upvalue) |
| Yield über C-Grenzen | 5.2 | `pcall`, Metamethoden und Iteratoren dürfen yielden |

## Was es **nicht** gibt

| Fehlt | Folge |
|---|---|
| Integer-Subtyp (`math.type`, `math.tointeger`, `math.maxinteger`) | Alle Zahlen sind Doubles. |
| Bit-Operatoren `& \| ~ << >>` und Ganzzahl-Division `//` | **Syntaxfehler** in CC. `bit32.*` und `math.floor(a / b)` nutzen. |
| `collectgarbage`, `gcinfo` | Java-GC; Speicher nicht messbar über Lua. |
| `os.exit`, `os.execute`, `io.popen`, `os.getenv`, `os.remove`/`os.rename` | Dateisystem nur über `fs` (und `io.open`/`io.lines`). |
| `string.dump` | Keine Bytecode-Ablage. |
| `%g`-Pattern-Klasse | |
| `package.searchers` (5.2-Name) | `require` kommt aus `cc.require`, nicht Standard. |
| Ephemeron-Tabellen | `__mode = "k"` mit Werten, die den Schlüssel referenzieren, leakt. |

## Fallen beim Testen mit Host-Lua (unsere CI)

Die CI dieses Repos läuft mit `lua5.2` und `lua5.4` (siehe
`.github/workflows/lua-ci.yml`). Das ist gut, deckt aber Cobalt nicht ab:

1. **Lua 5.4 akzeptiert Syntax, die Cobalt ablehnt**: `//`, `&`, `|`, `<<`,
   `<const>`, `<close>`. Der `luac5.2 -p`-Check in der CI fängt das ab. Dieser
   Check muss bleiben.
2. **Zahlformatierung**: In Lua 5.4 ist `10 / 2` gleich `5.0` und `tostring`
   liefert `"5.0"`. In Cobalt und 5.2 kommt `"5"`. Report-Strings und
   Vergleichsdateien deshalb immer mit `string.format` oder `math.floor`
   erzeugen. Die 5.2/5.4-`cmp`-Schritte der CI fangen genau das.
3. **`string.format("%d", x)`** mit nicht-ganzem `x`: Lua 5.2 schneidet ab,
   Lua 5.3+ wirft einen Fehler. Vorher `math.floor` anwenden.
4. **`math.random`**: Cobalt nutzt seit CC 1.109.0 den RNG von Lua 5.4, Lua
   5.2 einen anderen. Gleicher Seed ergibt also auf Host-5.2 andere Zahlen. Für deterministische Simulationen eigenen RNG nutzen (wie
   `src/benchmark_utils.lua`).
5. **`os.time()` und `os.clock()` bedeuten etwas anderes** (siehe unten). In
   Host-Lua liefern sie Unix-Zeit und CPU-Zeit.
6. **Kein `goto`-Problem**: `goto` gibt es in 5.2, 5.4 und Cobalt.

## Zeitfunktionen (häufige Fehlerquelle)

| Aufruf | Ergebnis in CC |
|---|---|
| `os.clock()` | Sekunden seit Start **dieses Computers** |
| `os.time()` / `os.time("ingame")` | **Ingame-Uhrzeit** in Stunden (0 bis 24), nicht Unix-Zeit |
| `os.time("utc")` | Unix-Zeit in Sekunden |
| `os.epoch()` | Default ist **`"ingame"`** (Millisekunden Spielzeit) |
| `os.epoch("utc")` | Unix-Zeit in **Millisekunden**, gut für Messungen und Seeds |
| `os.day()` | Ingame-Tag |
| `os.date(fmt, t)` | wie Standard-Lua |

Das Repo nutzt korrekt `os.epoch("utc")` (z. B. `main.lua`, `src/music.lua`).
`os.epoch()` ohne Argument nie für Echtzeit verwenden.

## Module und `require`

- Jedes Programm bekommt ein eigenes `require`/`package` (Modul `cc.require`).
  `package.path` enthält standardmäßig `?`, `?.lua`, `?/init.lua` relativ zum
  **Verzeichnis des gestarteten Programms** sowie `/rom/modules/main/?` usw.
- `require("src.hardware")` funktioniert deshalb nur, wenn das Programm im
  Projekt-Root liegt. So ist CC-Arcade aufgebaut.
- Module werden pro Programmstart gecacht (`package.loaded`), nicht global.
- Ältere APIs (`os.loadAPI`) sind veraltet, nicht verwenden.

## Umgebung und Globals

- Globals eines Programms landen in einer eigenen Umgebung, die vom Shell-
  `_ENV` erbt. Trotzdem: immer `local`, globale Variablen sind langsamer und
  kollidieren über `multishell`.
- `_G` ist die gemeinsame globale Tabelle aller Programme auf dem Computer.
- Das Lua-5.0-Pseudo-Argument `arg` in Funktionen gibt es seit 1.109.0 nicht
  mehr; immer `...` verwenden. Die Shell setzt `arg` nur für das Programm.
- `load`/`loadstring` nutzen standardmäßig `_G` als Umgebung, nicht die des
  Aufrufers. Für Sandboxen `load(code, name, "t", env)` verwenden.
- Binär-Chunks laden und `string.dump` gehen nicht (seit 1.109.0).
