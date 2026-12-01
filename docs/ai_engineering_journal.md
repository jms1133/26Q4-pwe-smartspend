# AI Engineering Journal – Smart Spend

**Name:** Edgar Julian Morales Serrano · **Modul:** Projekt Web-Entwicklung (26Q4)

**KI-Tools:** Claude Code (erst Opus 4.8, später 5.5) · claude.ai (Opus 5.5, Präsentationsvorbereitung) · `gpt-6-luna` (in der App)

**Rolle im Projekt:** Ich habe das Projekt wie ein Product Owner gesteuert: Anforderungen, Prioritäten, Regeln und Abnahme lagen bei mir, die Code-Umsetzung bei der KI.

### Eintrag 1: Projektstart, Scope und `assert()`-Bug

Der Anfang war am leichtesten: Mit MoSCoW wusste ich, wo ich beginne, und war gespannt, Agenten direkt im Terminal zu testen.

- **Kontext (Anforderungen & Backend):** Zuerst wollte ich mit der KI-Funktion starten, habe dann aber nach MoSCoW erst `api.yaml` und CRUD geplant. Vorher habe ich den Scope für das Datenmodell festgelegt: zunächst nur Ausgaben und Kategorien (Titel, Kategorie, Unterkategorie, Beschreibung, Betrag) und vordefinierte Ausgabenkategorien.
- **Interaktion (Claude Code):** Nach dem ersten CRUD-Entwurf schlug der `400`-Test für fehlende Pflichtfelder fehl. Die KI fand beim Debuggen selbst heraus, dass der generierte OpenAPI-Code Pflichtfelder nur mit `assert()` prüft (fällt im Release-Build weg), und baute eine explizite Prüfung ein. Danach fragte ich: *„would a feature to automatically adding categories based on user's inputs be needed here? ... about the assert() issue. is it worth it to create different environments? (prod, stage, dev) to avoid this?“* Die KI riet für das MVP zu einem festen Enum und erklärte den Unterschied zwischen Compile-Modus und Umgebungskonfiguration.
- **Reflexion:** Den `assert()`-Fehler kannte ich vorher nicht – ohne meine Regel, sofort Tests zu schreiben, wäre er nicht aufgefallen. Den Fix und das erweiterte Enum habe ich übernommen, dynamische Kategorien erst einmal verschoben. Wenig Nacharbeit (eine Runde). Geprüft mit `dart test` (11/11).

### Eintrag 2: Dynamische Kategorien und das `other`-Problem

- **Kontext (Produkt-Test & Datenmodell):** Nach dem `/classify`-Endpunkt war das feste Enum zu eng, also Umstellung auf eine `categories`-Tabelle. Vorher war meine Anforderung, dass neue Kategorien nicht zu Synonym-Chaos führen.
- **Interaktion (Claude Code & `gpt-6-luna`):** Beim Testen im Browser fiel mir auf, dass kaum neue Kategorien entstanden, weil `gpt-6-luna` Eingaben wie *„500€ an meine Schwester geliehen“* fast immer in `other` steckte. Mein Prompt an Claude (sinngemäß): *„Das Modell wählt im Browser fast immer other statt neuer Kategorien. Bau ein Log für die rohen Modellantworten ein und beheb das Problem.“* Die KI baute `classification_log.jsonl` ein, nahm `other` aus den Start-Kategorien und änderte den Prompt.
- **Reflexion:** Durch das Testen als Nutzer und das Log war das Problem messbar. Danach kamen Kategorien wie `loan` und `donation`. Eine Embedding-Deduplizierung habe ich wegen des Aufwands verworfen. Mittlere Nacharbeit (zwei Runden). Geprüft im Browser, im Log und mit `dart test` (22/22).

### Eintrag 3: PostgreSQL, SonarQube Cloud und Test-Coverage

- **Kontext (Architektur & QS):** Am Anfang reichte SQLite: ein Nutzer, lokale Daten, möglichst leicht. Mit dem geplanten Login sollte daraus eine Mehr-Nutzer-App für mehrere Geräte werden (Handy erfassen, PC auswerten). Dafür brauchte es einen zentralen Datenbankserver, also PostgreSQL in Docker. Dazu kamen statische Analyse mit SonarQube und Tests ohne festen Port. Vorher war mir klar, dass Geldbeträge `NUMERIC(12,2)` und SQL-Migrationen brauchen.
- **Interaktion (Claude Code):** Vor dem Commit prüfte ich die Umsetzung: *„Is the migration mechanism in place (schema_version table + numbered SQL files applied at startup)? If not, add it; Login depends on it. What type is amount? It should be NUMERIC(12,2) …“*. Bei SonarQube zeigte sich, dass die lokale Community Build kein Dart prüft. Ich entschied: *„ok lets go public to use the cloud version. check that no secret was ever commited“*. Für echte Handler-Coverage gab ich danach vor: *„keep exactly one subprocess smoke test that starts bin/server.dart with PORT=0“*.
- **Reflexion:** Die Migration war ein großer Schritt: Das ganze Test-Setup wurde umgebaut, jeder Server-Test bekommt jetzt eine eigene Datenbank. Die KI setzte Migrationen, CI-Pipeline und In-Process-Tests um. Ohne meine Nachfrage zum Datentyp und zu den Migrationen wäre beides nicht sauber gewesen. Die lokale SonarQube-Instanz habe ich verworfen. Mittlere Nacharbeit (zwei Runden). Geprüft mit `dart test --coverage` (52/52, Laufzeit von 1:10 auf 0:08), `psql` und Secret-Scan.

### Eintrag 4: Login-System und Datentrennung

- **Kontext (Anforderungen & Sicherheit):** Nutzer sollten nur ihre eigenen Ausgaben und Kategorien sehen. Vorher habe ich entschieden, keine E-Mail-Adressen zu speichern, weil wir keine Verifizierung bauen.
- **Interaktion (Claude Code):** Auf die offenen Fragen der KI antwortete ich: *„A: username, not email“*, *„B: migration deletes existing expenses and categories, with a comment why“* und *„Approved but consider one addition: ... list password spraying ... as a known limitation.“* Für das Frontend gab ich vor: *„3a (shared_preferences behind TokenStore; store token and expiresAt, clear both on logout).“* Die KI baute `bcrypt` im Isolate, JWT, Rate-Limits, den Composite FK und die Login-UI.
- **Reflexion:** Die KI überlas meinen Stopp nach `api.yaml`, sodass ich die Client-Kompatibilität nachprüfen musste. SonarQube meldete mein gewolltes `DELETE` ohne `WHERE` (`TRUNCATE`-Fix) und zählte `test/` als Produktivcode (`sonar.coverage.exclusions` ergänzt). E-Mail-Login und HttpOnly-Cookies habe ich verworfen. Hohe Nacharbeit (mehrere Runden). Geprüft mit 111 Backend-Tests, 48 Frontend-Tests und im Browser.

### Eintrag 5: Pfennig Fuchser – Charakter und Ton

- **Kontext (Produkt & Prompting):** Die App sollte ein Alleinstellungsmerkmal bekommen: Hamster-Buchhalter „Pfennig Fuchser“ mit `verdict` (`-2` bis `+2`) und 5 Stimmungen. Meine Vorgabe vorher: kein „wütend“ und kein Rot, er bewertet nur den Kauf, nicht die Person.
- **Interaktion (Claude Code & `gpt-6-luna`):** Schon beim Vorläufer (KI-Kommentar, 24 Backend-Tests) fiel im Live-Test auf, dass Kommentare nur bei schlechten Käufen witzig und bei guten nur nett waren (*„40€ running shoes“ → „A solid investment in your stride“*). Beim Ausbau zu Pfennig Fuchser gab ich Claude vor (sinngemäß): *„Pfennig Fuchser soll Käufe von -2 bis +2 bewerten, nie die Person – kein Rot, kein ‚wütend‘, und Beispiele für alle Stufen.“* Als das Modell im Live-Test Formulierungen aus den Beispielen kopierte (*„zweimal gezählt“*), ergänzten wir im Prompt *„never reuse their wording“*.
- **Reflexion:** Beispiele beeinflussen das Modell stärker als Regeln. Mit Pfennig Fuchser wurde aus einem Erfassungswerkzeug ein Begleiter, der bewussteres Ausgeben fördert. Die Ganzzahl-Logik für die Stimmungsgrenzen habe ich übernommen, Flood-Fill für den Hintergrund verworfen (Bilder hatten schon Alpha-Kanal). Mittlere Nacharbeit (zwei Prompt-Runden). Geprüft mit 136 Backend-Tests, 90 Frontend-Tests und in Chrome.

### Eintrag 6: Demo-Daten und Bug am 1. Dezember

- **Kontext (Abnahme & Debugging):** Für die Demo am 1. Dezember brauchte ich nach dem Seed-Skript einen Monatsvergleich (November gegen Oktober) und eine Detailansicht. Ich dachte zuerst, zusätzliche Oktober-Daten im Seed reichen.
- **Interaktion (Claude Code):** Mein Prompt (sinngemäß): *„Für die Demo am 1. Dezember brauche ich einen Monatsvergleich November gegen Oktober mit Zwei-Monats-Seed und eine Detailansicht für lange Kommentare.“* Die KI las zuerst `expense_provider.dart` und meldete einen Bug: Am 1. Dezember vergleicht die App den leeren Dezember mit November („100 % gespart“) und gruppiert nach UTC statt lokaler Zeit. Statt Seed-Tricks baute die KI einen Monats-Stepper, Leer-Texte und `toLocal()`.
- **Reflexion:** Die Regel „erst Code lesen, dann planen“ hat hier den Fehler gefunden. Bei der Abnahme der 24 neuen Seed-Zeilen als Tabelle fand ich noch ein unrealistisches 59,99-€-Abo und ließ es korrigieren. Wenig Nacharbeit (eine Runde an den Daten). Geprüft mit 177 Backend-Tests, 114 Frontend-Tests und im 375px-Viewport in Chrome.

### Abschließende Reflexion

- **Was delegiere ich künftig bevorzugt an KI?**
  Boilerplate, CRUD-Handler, repetitive Tests (Grenzwerte, Fehlercodes) und Hilfsskripte wie das Seed-Skript oder die Python-Skripte für die Pixel-Art-Bilder.

- **Was mache ich bewusst selbst?**
  Anforderungen, Priorisierung (MoSCoW), Sicherheits- und Datenschutzgrenzen, fachliche Abnahme (z. B. Seed-Daten, Browser-Tests) und die Steuerung der KI.

- **Welche Fehler hätte ich ohne Fachwissen oder Tests übersehen?**
  Ohne die Test-Regel wäre der `assert()`-Bug im OpenAPI-Code erst im Release aufgefallen. Ohne mein DB-Wissen hätte ich falsche Datentypen statt `NUMERIC(12,2)` oder fehlende Migrationen übersehen. Ohne eigene Browser-Tests und das Log wären das `other`-Problem und die aus den Prompt-Beispielen kopierten Formulierungen nicht aufgefallen.

- **Wie hat sich meine Arbeitsweise im Verlauf des Projekts verändert?**
  Am Anfang waren meine Aufgaben zu offen. Später habe ich den Agenten über `CLAUDE.md` gesteuert: erst bestehenden Code lesen, Plan freigeben (*Plan first*), Entscheidungen in `development-plan.md` festhalten, Checkpoints mit Stopp setzen (Step 9 hatte fünf) und jeden Schritt über eine Done-Checkliste abnehmen. Außerdem habe ich `current_state.md` von 336 auf 77 Zeilen gekürzt und die `ai_logs.md` auf ein 8-Zeilen-Template begrenzt.

- **Wichtigste Erkenntnis für zukünftige Softwareprojekte:**
  Wenn man wie ein PO arbeitet, ersetzt die KI das Tippen, aber nicht die Verantwortung. Erst den bestehenden Code lesen, dann planen – und jedes Ergebnis über Tests und eigene Abnahme prüfen.