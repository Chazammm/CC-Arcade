# 03 · Laufzeit, Events, Timer, Nebenläufigkeit

## Scheduler-Modell

- Jeder Computer ist **eine Coroutine**. Er läuft, bis er yieldet
  (`os.pullEvent`, `sleep`, `coroutine.yield`, die meisten Peripheral-Calls).
- In ATM10 gibt es `computer_threads = 1`: **alle Computer des Servers**
  laufen nacheinander auf einem Thread. Langes Rechnen ohne Yield bremst also
  auch fremde Computer.
- **Timeout:** Nach **7 s** ohne Yield setzt CC ein Soft-Abort. Beim nächsten
  Lua-Befehl wirft es `"Too long without yielding"` (abfangbar mit `pcall`,
  aber nur einmal). Nach weiteren **1,5 s** folgt der Hard-Abort, und der
  Computer wird beendet. (`TimeoutState.java`)
- Lange Schleifen (Simulationen, Benchmarks) müssen regelmäßig yielden.
  Muster:

  ```lua
  local lastYield = os.epoch("utc")
  local function maybeYield()
    local now = os.epoch("utc")
    if now - lastYield > 2000 then           -- alle 2 s
      os.queueEvent("cc_arcade_yield")
      os.pullEvent("cc_arcade_yield")       -- yieldet, ohne auf den nächsten Tick zu warten
      lastYield = os.epoch("utc")
    end
  end
  ```

  `queueEvent` + `pullEvent` auf ein eigenes Event yieldet, ohne einen Tick zu
  warten. `sleep(0)` wartet dagegen mindestens einen Tick (50 ms).

## Events

- `os.pullEvent(filter)` liefert `event, p1, p2, …` und wirft bei
  `terminate` (Strg+T) automatisch einen Fehler.
- `os.pullEventRaw(filter)` liefert auch `terminate`. `main.lua` nutzt das,
  um sauber herunterzufahren.
- Mit Filter werden **andere Events verworfen**, solange gewartet wird. Darum
  in Hauptschleifen ohne Filter pullen und selbst verteilen.
- **Queue-Limit: 256 Events.** Ist die Queue voll, werden neue Events still
  verworfen (`ComputerExecutor.QUEUE_LIMIT`). Viele `monitor_touch`,
  `speaker_audio_empty` oder `http_*` bei langsamem Frame können so verloren
  gehen. Frame-Arbeit kurz halten.

Wichtige Events für CC-Arcade:

| Event | Parameter | Wann |
|---|---|---|
| `timer` | `id` | `os.startTimer` abgelaufen |
| `monitor_touch` | `side`, `x`, `y` | Rechtsklick auf Advanced Monitor (`side` = Peripheral-Name) |
| `monitor_resize` | `side` | Monitor-Größe/Skalierung geändert |
| `speaker_audio_empty` | `name` | Speaker kann neuen `playAudio`-Puffer annehmen |
| `peripheral` / `peripheral_detach` | `name` | Gerät an/ab (Modem-Netz!) |
| `http_success` / `http_failure` | `url`, `handle`/`err`, … | asynchrones `http.request` |
| `key`, `char`, `mouse_click` | … | Terminal-Eingabe (nicht Monitor) |
| `term_resize` | | Terminal-Größe geändert |
| `terminate` | | Strg+T |

## Timer

- `os.startTimer(s)` rechnet `round(s / 0.05)` Ticks (`OSAPI.java`). `0.1`
  sind also genau 2 Ticks, `0.07` wird zu 1 Tick, `0.08` zu 2 Ticks.
- Timer feuern frühestens im nächsten Server-Tick. Bei Server-Lag (TPS < 20)
  kommen sie später. **Spiellogik deshalb mit gemessener Zeit**
  (`os.epoch("utc")`-Delta) fortschreiben, nicht mit der nominellen Timer-
  Dauer. CC-Arcade misst so (siehe `main.lua`, `TICK_RATE = 0.10`).
- Timer-IDs immer vergleichen (`if id == tickTimer`), weil Bibliotheken
  eigene Timer starten (z. B. `rednet.receive`, `sleep`).
- `os.cancelTimer(id)` verhindert verwaiste Timer bei Moduswechseln.
- `os.setAlarm(h)` arbeitet in Ingame-Zeit.

## `parallel`

- `parallel.waitForAny(f1, f2, …)` und `waitForAll` verteilen jedes Event an
  alle Funktionen (Round-Robin-Coroutinen, kein echtes Multithreading).
- Seit 1.115.0 enthalten Fehler aus `parallel`-Funktionen die Quellposition.
- Seit 1.120.0 kann man in `waitForAll` **neue Funktionen nachstarten**
  (in ATM10 8.6 vorhanden).
- Jede Funktion bekommt **jedes** Event. Wer mit Filter pullt, verliert die
  übrigen nicht für die anderen Funktionen, wohl aber für sich selbst.

## Main-Thread-Calls (Server-Tick)

Viele Peripheral-Methoden müssen auf dem Minecraft-Server-Thread laufen
(`@LuaFunction(mainThread = true)`), z. B. alle generischen Inventar-
Methoden (`list`, `getItemDetail`, `pushItems`, …). Ein solcher Call:

- yieldet und kommt frühestens **im nächsten Tick** zurück (~50 ms),
- zählt gegen das Budget `max_main_computer_time` (5 ms pro Computer und Tick).

Folge: 100 Inventar-Calls in einer Schleife dauern ≥ 5 s. Lösung: Calls
bündeln (`list()` statt `getItemDetail` pro Slot) oder mit `parallel`
gleichzeitig absetzen.

`term`/Monitor-Methoden (`blit`, `write`, `setCursorPos`) laufen **nicht**
auf dem Main-Thread und kehren sofort zurück. Deshalb kann das Rendering
schnell sein.

## Fehlerbehandlung

- `pcall(fn, ...)` / `xpcall(fn, handler, ...)`. `xpcall` mit Argumenten
  geht in Cobalt.
- `error(msg, 0)` zeigt die Meldung ohne Positionsangabe (für Nutzer).
- `printError(...)` schreibt rot aufs Terminal.
- Unerwartete Fehler: `debug.traceback` im `xpcall`-Handler, dann in eine
  Datei loggen. Das Terminal ist auf Monitor-Setups oft nicht sichtbar.
