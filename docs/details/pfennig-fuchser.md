# Details: Pfennig Fuchser

> Vertiefung zu [`documentation.md`](../documentation.md), Abschnitt 6.
> Umgesetzt in Step 9 (PoC), Detailansicht in Step 11.

## Figur

Pfennig Fuchser ist ein pensionierter Hamster-Buchhalter: grummelig, aber
liebenswert. Er zählt alles zweimal und ist besessen vom Sparen, aber nicht geizig:
Geld ist zum guten Leben da, nur nicht zum Verschwenden. Er lobt nie direkt ("good
job" ist tabu), sondern gibt widerwillig zu, dass etwas vernünftig war. Er
kritisiert den Kauf, nie die Person, und antwortet in der Sprache des Nutzers. Die
Persona steht als Daten in `server_app/lib/services/ai_service.dart` (Klasse
`Persona`, Liste `personas` mit einem Eintrag, `defaultPersona`), damit weitere
Persönlichkeiten später nur neue Einträge sind.

**Taschenrechner statt Münze.** Ein Taschenrechner passt zu einem Buchhalter; eine
Münze stünde nur für Gier. Ihm geht es ums Sparen und um Genauigkeit, nicht darum,
reich zu werden. Der Taschenrechner kommt auch in seinen Texten vor (feste Zeile
"Nothing to judge yet. My calculator is ready.").

## Verdict

Derselbe `/classify`-Aufruf liefert neben Kategorie und Kommentar ein `verdict` von
−2 (Verschwendung) bis +2 (vernünftig, Sparen, Gesundheit, Zukunft); es gibt keine
zusätzliche Anfrage. Der Prompt enthält je Stufe ein Beispiel, deutsch und englisch
gemischt (Beispiele prägen das Modell stärker als Regeln). Nach dem
Live-Test kopierte das Modell Formulierungen aus den Beispielen; seitdem steht
danach: "The examples show tone only; never reuse their wording".

Das Parsen ist defensiv: Nur ein Integer −2..2 (oder ein ganzzahliger Double wie
`1.0`) wird übernommen, alles andere wird `null`; ein unbrauchbares Verdict kostet
das Verdict, nie die Ausgabe. Der Server lehnt beim Anlegen und Ändern Werte
außerhalb −2..2 mit `400` ab; der `CHECK` in der Datenbank ist nur die letzte
Sicherung, damit ein falscher Wert nie ein `500` wird.

## Stimmung

`moodFromVerdicts` (`flutter_application/lib/models/mood.dart`) bildet den
Durchschnitt `a` der neuesten höchstens 10 Verdicts (Ausgaben ohne Verdict zählen
nicht; keine Verdicts = neutral):

| Durchschnitt | Stimmung | Bild |
|---|---|---|
| `a ≤ −1,2` | despairing | `hamster_m2.png` |
| `−1,2 < a < −0,4` | grumpy | `hamster_m1.png` |
| `−0,4 ≤ a ≤ 0,4` | neutral | `hamster_0.png` |
| `0,4 < a < 1,2` | content | `hamster_p1.png` |
| `a ≥ 1,2` | proud | `hamster_p2.png` |

Verglichen wird in Ganzzahlen (`5 * Summe` gegen `-6 * n` usw.), weil `−1,2` als
`double` nicht exakt darstellbar ist und eine Summe genau auf der Grenze sonst auf
der falschen Seite landen könnte. `ExpenseProvider.mood` sortiert nach `timestamp`
absteigend, bei Gleichstand nach `id`, weil die Listenreihenfolge nicht verlässlich
ist. Der Provider hält nur die Daten des angemeldeten Nutzers; die Stimmung ist
daher pro Nutzer, ohne zusätzlichen Filter.

Für eine einzelne Ausgabe bildet `moodForVerdict` das Verdict direkt ab (−2
despairing … +2 proud). Die Detailansicht (Bottom Sheet beim Tippen auf eine
Ausgabe, `lib/widgets/expense_detail_sheet.dart`) zeigt damit den passenden Hamster
neben dem vollen Kommentar; ohne Verdict erscheint kein Avatar.

## Warum keine Wut

Die Skala endet unten bei "verzweifelt", nicht bei "wütend". Wut würde sich gegen
den Nutzer richten, Verzweiflung richtet sich gegen die Ausgabe; das passt zur
Regel "nie beleidigend". Deshalb haben auch die Farben kein Rot: Jede Stimmung hat
einen eigenen Seed für `ColorScheme.fromSeed` aus seinem Outfit (Westenbraun,
gedämpftes Braun-Orange, Fell-Orange, Oliv, Schirmmützen-Grün;
`lib/theme/hamster_palette.dart`). Die Karte nutzt `primaryContainer` /
`onPrimaryContainer` für lesbaren Kontrast und blendet per `AnimatedContainer` in
400 ms um.

## Darstellung und Barrierefreiheit

Die `MoodCard` steht oben im Dashboard über der Summe: Avatar, Name,
Stimmungs-Label und eine Sprechblase mit dem Kommentar der neuesten bewerteten
Ausgabe. Die Stimmung ist nie nur über Bild oder Farbe erkennbar: Das Label steht
immer daneben, und `HamsterAvatar` hat ein `Semantics`-Label für Screenreader.

## Pixel-Art

Die fünf Originale (2048 × 2048 px, RGBA mit echtem Alphakanal) liegen außerhalb
des Repos. Das Pixelraster wurde gemessen (20,48 px pro Bildpixel) und jedes Bild
per Nearest-Neighbour (Abtastung der Blockmitte, keine Glättung) auf das native
Raster von 100 × 100 px verkleinert. Die Skripte liegen in `tools/` (nur
Python-Standardbibliothek); `python3 tools/downscale.py <ordner>` erzeugt die fünf
Assets byte-identisch neu. In der App rendert `HamsterAvatar` mit
`FilterQuality.none` und rundet die Größe auf ganze Vielfache von 100 px ab, damit
jedes Bildpixel ein gleich großes Quadrat bleibt.

## Bekannte Grenzen

- Das Verdict entsteht nur beim KI-Parsen. Ändert der Nutzer danach Betrag oder
  Kategorie, bleibt es unverändert (wie der Kommentar).
- Manuell erfasste Ausgaben haben kein Verdict und beeinflussen die Stimmung nicht.
- `PUT` ersetzt die Ausgabe vollständig: Ohne `verdict` im Body wird es gelöscht (so
  in `api.yaml` beschrieben). Das Bearbeitungsformular schickt das bestehende
  Verdict deshalb mit.
- Die Stimmung bewertet nur die letzten 10 Bewertungen; Budgets und Sparziel fließen
  noch nicht ein.
- Der Hinweis unter dem Kommentarfeld im Formular lautet noch "Vom
  KI-Finanzberater" (Stand vor Step 9).

## Screenshots

Dashboard je Stimmung:

| despairing | grumpy | neutral |
|---|---|---|
| ![despairing](../media/screenshots/mood_m2.png) | ![grumpy](../media/screenshots/mood_m1.png) | ![neutral](../media/screenshots/mood_0.png) |

| content | proud |
|---|---|
| ![content](../media/screenshots/mood_p1.png) | ![proud](../media/screenshots/mood_p2.png) |

Detailansicht je Verdict:

| −2 | −1 | 0 | +1 | +2 |
|---|---|---|---|---|
| ![m2](../media/app-screenshots/classification/m2.png) | ![m1](../media/app-screenshots/classification/m1.png) | ![n](../media/app-screenshots/classification/n.png) | ![p1](../media/app-screenshots/classification/p1.png) | ![p2](../media/app-screenshots/classification/p2.png) |
