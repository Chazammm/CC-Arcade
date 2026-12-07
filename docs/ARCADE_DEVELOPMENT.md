# Spiele für CC-Arcade entwickeln

## Zielgerät und Version

Ziel ist der Advanced Noisy Pocket Computer in **All the Mods 10, Pack 8.6**, auf Minecraft 1.21.1 mit NeoForge 21.1.266. Im offiziellen Client-ZIP liegt `overrides/mods/cc-tweaked-1.21.1-forge-1.120.2.jar`. Die Mod-Metadaten dieser JAR nennen **1.120.2**. Das Pack-Manifest verweist zusätzlich auf CurseForge-Projekt 282001, Datei 5714512, **1.113.1**. Der von NeoForge 21.1.266 verwendete FancyModLoader 4.0.45 sortiert diese beiden JARs derselben Mod-ID nach Version und wählt die neuere. Im unveränderten Pack ist damit **CC:Tweaked 1.120.2** das Laufzeitziel. Auf dem eigenen Server zeigt `lua` und dann `print(_HOST)` die laufende ComputerCraft-Version. Die mitgelieferte Serverkonfiguration setzt `computer_space_limit = 1000000`.

[Offizielles Pack 8.6](https://www.curseforge.com/minecraft/modpacks/all-the-mods-10/files/9620701) · [Manifest-Datei 5714512](https://www.curseforge.com/minecraft/mc-mods/cc-tweaked/files/5714512) · [NeoForge-Laderquellen, UniqueModListBuilder.java](https://maven.neoforged.net/releases/net/neoforged/fancymodloader/loader/4.0.45/loader-4.0.45-sources.jar) · [CC:Tweaked-Hostkennung](https://tweaked.cc/module/_G.html#v:_HOST)

CC:Tweaked nutzt Cobalt auf Basis von Lua 5.2 mit ausgewählten weiteren Sprachfunktionen. Schreibe Spielmodule in Lua-5.2-kompatibler Syntax. Lua 5.2 und 5.4 prüfen wir auf dem Entwicklungsrechner. Für Dateien auf dem Pocket stellt CC das `fs`-Modul bereit. Die Tests simulieren Terminal, Eingaben, Uhr und Peripherie.

[Sprachumfang](https://tweaked.cc/reference/feature_compat.html) · [Offizielle CC:Tweaked-Referenz](https://tweaked.cc/) · [Lua-5.2-Handbuch](https://www.lua.org/manual/5.2/)

## Ein neues Spiel anschließen

Jedes Spiel ist ein Lua-Modul in `games/`. `new()` erzeugt einen frischen Zustand pro Start. `draw(state, frame)` zeichnet den aktuellen Zustand. `input(state, action, rightClick)` verarbeitet die Aktionen der angezeigten Felder. Für Bewegung kann das Modul `delay(state)` und `step(state)` anbieten. Eine Verzögerung in Sekunden aktiviert den Timer, `nil` pausiert ihn. Für Animationen erhält alternativ `tick(state, elapsed)` die vergangene Zeit in Sekunden. Ein Rückgabewert von `false` überspringt das Zeichnen eines identischen Zwischenbildes. Ein Spielzug verändert den Zustand ausschließlich in den Eingabe- und Timerfunktionen.

Ein minimales Modul mit einem antippbaren Zähler sieht so aus.

```lua
local arcade = require("lib.arcade")
local game = {}

function game.new()
    return {points = 0}
end

function game.draw(state, frame)
    arcade.button(frame, 1, 1, 5, 1, "back", "Menu", colors.gray)
    arcade.button(frame, 2, 4, frame.width - 2, 2, "score",
        "Points " .. state.points, colors.blue)
end

function game.input(state, action)
    if action == "score" then state.points = state.points + 1 end
end

return game
```

Trage Titel, Symbol und Startfunktion im Katalog in `src/console.lua` ein. Starte das Modul dort über `arcade.run(screen, require("games.dein_spiel"))`. Ergänze den Modulpfad in der Dateiliste von `install.lua`. Der Installer lädt Programmdateien aus einem einzigen Commit, prüft die Lua-Syntax und bewahrt eigene Startdateien. CC-Royale läuft als separates CraftOS-Programm und gibt die Kontrolle beim Verlassen an das Menü zurück.

## Gemeinsame Bibliothek

| Funktion | Verwendung |
| --- | --- |
| `arcade.run(screen, game)` | Führt die Ereignisschleife aus. Q, Rücktaste, Beenden oder die Aktion `back` verlassen das Spiel. Nur der eigene aktive Timer löst einen Schritt aus. |
| `arcade.button(frame, x, y, w, h, id, label, bg, fg)` | Zeichnet einen Button und registriert dieselbe Fläche für die Eingabe. Koordinaten beginnen bei 1. |
| `arcade.text(frame, x, y, text, fg, bg)` | Zeichnet Text in den gemeinsamen Terminalpuffer. |
| `arcade.grid(frame, columns, rows)` | Liefert Ursprung und Zellmaße für das Spielfeld zwischen Kopfzeile und Steuerung. |
| `arcade.tile(frame, x, y, cw, ch, art)` | Zeichnet ein Originalsprite aus sechs Zeilen mit je sechs hexadezimalen CC-Farbcodes. PixelBox kodiert die Zellgröße einmal pro Motiv. |
| `arcade.zone(frame, x, y, w, h, id)` | Verknüpft ein gezeichnetes Feld mit einer Aktion, zum Beispiel einem numerischen Feldindex. |
| `arcade.canvas(frame, top, rows)` | Liefert eine wiederverwendbare PixelBox über die volle Breite. `box:render()` schreibt fertige Blit-Zeilen für den gemeinsamen Bildpuffer. Die Kopfzeile und Tasten liegen außerhalb des Pixelbereichs. |
| `game.swipe(dx, dy)` | Eine Zone mit ID `swipe` erkennt eine Wischbewegung und liefert höchstens eine Richtungsaktion pro Berührung. Die Differenzen sind in Terminalzeichen angegeben. |
| `game.keys`, `game.rightClick` | Optionale Tabelle von Tastencodes auf Aktionen und optionaler Rechtsklick auf nummerierte Felder. |

## Erfahrungen aus CC-Royale

- Zeichne und teste auf **26×20 und 22×14**. Kleine Displays zeigen volle Namen und bedienbare Schaltflächen. Verwende dieselben Zellgrenzen zum Zeichnen und Treffen. Bei zu kleinem Bildschirm hält die Arcade Spieltimer an.
- Eine CC-Terminalzelle stellt nur zwei Farben gleichzeitig dar. Lege Augen, Fangzähne, Apfel und Flagge deshalb als zusammenhängende Pixelgruppen an. Prüfe das tatsächlich kodierte Bild auch in der kleinsten Zellgröße.
- Snake zeigt immer alle 40×32 Felder. Beide Achsen nutzen denselben Maßstab. Runde die Feldgrenzen gemeinsam, damit die vier Wände außerhalb der bespielbaren Fläche bleiben. Kopf, Segmente und Apfel passen jeweils in ein Feld. Erst bei Ankunft des Kopfes wechseln Punktestand, Länge und Apfelposition. Größere Zellen lassen Zwischenbilder zu.
- Auf dem 26×20-Pocket belegt die weiße TNT-Banderole eine Terminalzeile mit drei Buchstaben. In der Zeile zwischen zwei Banderolen teilen sich die rote Unterkante des oberen Blocks und die Kappe des unteren Blocks die verfügbaren Subpixel. Bei nur einer Zeile pro Block bleiben drei Farbstreifen für das TNT.
- Verarbeite `mouse_click` für den eingebauten Pocket-Bildschirm. Aktualisiere das Layout bei `term_resize`. Räume Timer und Audio beim Verlassen auf, damit das nächste Spiel keine Ereignisse des vorherigen übernimmt.
- Lasse Fehler bei der Auswahl den gültigen Spielzustand erhalten. In CC-Royale bleibt die Evo-Auswahl nach einem Fehlklick offen. Im Minenfeld schützt eine Flagge vor einem versehentlichen Aufdecken.
- Berechne Treffer und Kosten aus dem Spielzustand. Beträge in der Oberfläche dürfen die spielbare Menge nicht vorzeitig aufrunden. Bei grobem Raster müssen sichtbare Ziele durch die tatsächliche Antippposition erreichbar bleiben.

[Touch-Ereignisse](https://tweaked.cc/event/mouse_click.html) · [Terminalgröße](https://tweaked.cc/event/term_resize.html) · [Timer](https://tweaked.cc/module/os.html#v:startTimer)

## Prüfen

Starte `lua5.2 tests/test_arcade.lua` und `lua5.4 tests/test_arcade.lua` aus dem Repository. Die Tests fahren den echten Launcher hoch, öffnen jedes Spiel und bedienen das Menü. Sie prüfen alle 64 möglichen ersten Minenfeldzüge, Flaggen, das Öffnen der Nachbarfelder, die zehn TNT-Banderolen und ihre roten Kanten, Apfeltreffer aus allen vier Richtungen, das Vorbeilaufen am Apfel, Wachstum, Wischgesten, die Gesamtansicht bei verschiedenen Terminalgrößen, Kollisionen, das volle Brett und Pause. `tests/test_pocket_bot.lua` deckt zusätzlich den vollständigen Royale-Spielablauf ab. Ein Ordner als erstes Argument an `test_arcade.lua` speichert die echten Terminalzeilen der drei Ansichten zur visuellen Prüfung.
