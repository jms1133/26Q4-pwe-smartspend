# Smart Spend – Projektdokumentation

> Projekt Web-Entwicklung (26Q4, FHDW), Prof. Soltenborn. Stand: 1. Dezember 2026.
> Vertiefungen: [Authentifizierung](details/auth.md),
> [Pfennig Fuchser](details/pfennig-fuchser.md), [Phasen-Chronik](details/phases.md).
> Reflexion der KI-Zusammenarbeit: [AI Engineering Journal](ai_engineering_journal.md).

## 1. Idee und Mehrwert

Viele Haushaltsbuch-Apps überfordern mit tief verschachtelten Kategoriensystemen.
Smart Spend geht minimalistisch vor: Der Nutzer tippt einen Satz wie "Habe heute 15
Euro für Kinokarten bezahlt", und das KI-Modell `gpt-6-luna` extrahiert Betrag,
Titel, Kategorie und Unterkategorie. Der Nutzer prüft das Ergebnis vor dem
Speichern; manuelle Eingabe funktioniert auch ohne KI.

Dazu kommt Pfennig Fuchser, ein grummeliger, pensionierter Hamster-Buchhalter. Er
bewertet jede Ausgabe von −2 bis +2, kommentiert sie in einem Satz, und seine
Stimmung folgt den letzten zehn Bewertungen.

**Mehrwert:** keine Dropdown-Kategorisierung (Zeitersparnis), keine eigenen Regeln
nötig (geringere kognitive Last), einheitliche Zuordnung durch die KI (Konsistenz)
und eine Rückmeldung, die zum Sparen motiviert, ohne zu belehren.

![Dashboard mit Pfennig Fuchser](media/app-screenshots/main_screen.png)

## 2. Anforderungen (MoSCoW)

| Priorität | Anforderung | Stand |
|---|---|---|
| Must | Flutter-Web-Client: Erfassung, Dashboard, Historie | umgesetzt |
| Must | Dart-Backend mit REST-API nach OpenAPI, persistente DB, aggregierte Daten | umgesetzt |
| Should | KI-Klassifizierung (Freitext → JSON), AI Engineering Journal | umgesetzt |
| Should | Login mit Datentrennung pro Nutzer | umgesetzt |
| Could | Tests, statische Analyse, CI, Docker | umgesetzt (Server nicht in Compose) |
| Could | Pfennig Fuchser, Seed-Daten, Monats-Stepper, Detailansicht | umgesetzt |
| Could | Live-Demo per QR-Code (Cloudflare-Tunnel, Registrierungslimit) | umgesetzt |
| Could | Ein-Befehl-Start, Android | offen (Abschnitt 9) |

Die Reihenfolge war verbindlich: erst die testbare CRUD-App, dann die KI, dann
Infrastruktur und Login, zuletzt die Persönlichkeit.

## 3. Architektur

```mermaid
%%{init: {'theme': 'base', 'themeVariables': {'primaryColor': '#F8FAFC', 'primaryBorderColor': '#475569', 'primaryTextColor': '#1E293B', 'lineColor': '#64748B', 'clusterBkg': '#FFFFFF', 'clusterBorder': '#CBD5E1'}}}%%
flowchart LR
    subgraph Client["Browser"]
        UI["Flutter Web<br/>provider (State)"]
        GEN["Generierter API-Client<br/>(/openapi)"]
        UI --> GEN
    end

    SPEC[/"api.yaml<br/>OpenAPI 3.0<br/>Single Source of Truth"/]

    subgraph Server["Dart-Server (shelf)"]
        MW["Middleware<br/>CORS · Auth (JWT)"]
        H["Handler<br/>/expenses · /categories<br/>/classify · /auth (Rate-Limit)"]
        AI["AiService<br/>Prompt + defensives Parsen"]
        MW --> H
        H --> AI
    end

    subgraph Docker["Docker"]
        DB[("PostgreSQL 16<br/>versionierte Migrationen")]
    end

    LLM["gpt-6-luna<br/>(API-Key nur serverseitig)"]

    GEN -- "HTTP/JSON<br/>Bearer-Token" --> MW
    H -- "SQL" --> DB
    AI -- "HTTPS" --> LLM
    SPEC -. "generiert" .-> GEN
    SPEC -. "Vertrag" .-> H

    style SPEC fill:#FEF3C7,stroke:#D97706,color:#1E293B
    style LLM fill:#FEF3C7,stroke:#D97706,color:#1E293B
```

| Schicht | Technologie | Ort |
|---|---|---|
| Frontend | Flutter Web, `provider` | `flutter_application/lib/` |
| Backend | Dart, `shelf`, `shelf_router`, Port 8082 | `server_app/` |
| API-Vertrag | OpenAPI 3.0 | `api.yaml` |
| Generierter Client | OpenAPI Generator 7.12 (Dart), nie von Hand geändert | `openapi/` |
| Persistenz | PostgreSQL 16 in Docker Compose, Paket `postgres` (Pool) | `server_app/lib/db/`, `server_app/migrations/` |
| KI | `gpt-6-luna` über HTTPS, Schlüssel nur im Server | `server_app/lib/services/ai_service.dart` |

Der Client hält den Zustand in zwei `ChangeNotifier`-Providern: `AuthProvider`
(Sitzung) und `ExpenseProvider` (Ausgaben, Kategorien, alle Auswertungen). Der
Server ist eine Middleware-Kette (Logging → CORS → Auth → Router); jeder Handler
ist `async` und wartet auf die Datenbank, ohne den einzigen Isolate zu blockieren.
Der API-Schlüssel des Modells verlässt den Server nie; der Browser spricht nur mit
dem eigenen Backend.

## 4. Datenmodell

![ER-Diagramm](media/diagrams/Diagramm-ER-Vert.png)

- **`users`:** Benutzername mit Unique-Index auf `lower(username)`, bcrypt-Hash.
- **`categories`:** gehören genau einem Nutzer; Unique-Index auf
  `(user_id, lower(name))`, also case-insensitive pro Nutzer. Die 9 Basiskategorien
  werden bei der Registrierung in derselben Transaktion angelegt.
- **`expenses`:** `amount NUMERIC(12, 2)` für exakte Cent-Beträge, `timestamp
  TIMESTAMPTZ` (in der API ISO-8601 in UTC), optional `subcategory`, `description`
  (Pfennigs Kommentar) und `verdict SMALLINT` mit `CHECK (verdict BETWEEN -2 AND 2)`.
- **Zusammengesetzter Fremdschlüssel** `(user_id, category_id) → categories
  (user_id, id)`: Eine Ausgabe kann auf Datenbankebene nicht auf die Kategorie eines
  anderen Nutzers zeigen.
- **`ON DELETE CASCADE`** von `users` auf beide Tabellen; das Seed-Skript nutzt das,
  um alice und bob sauber neu anzulegen.

Das Schema entsteht aus drei nummerierten SQL-Migrationen (001 Grundschema, 002
Nutzer, 003 Verdict), die der Server beim Start anwendet (Abschnitt 6.4).

Im API-Vertrag sendet der Client `ExpenseInput`; `Expense` ergänzt per `allOf` die
server-vergebenen Felder `id` und `timestamp`. `category` ist Freitext und wird
serverseitig per find-or-create gegen die Kategorien des Nutzers aufgelöst; die API
liefert den Namen per `JOIN`, nicht die ID.

## 5. API

| Methode | Pfad | Zweck |
|---|---|---|
| POST | `/auth/register` | Nutzer anlegen (öffentlich) |
| POST | `/auth/login` | Anmelden, liefert `{token, expiresAt}` (öffentlich) |
| GET / POST | `/expenses` | eigene Ausgaben auflisten / anlegen |
| PUT / DELETE | `/expenses/{id}` | Ausgabe vollständig ersetzen / löschen |
| GET / POST | `/categories` | eigene Kategorien auflisten / find-or-create |
| POST | `/classify` | Freitext → `ExpenseInput` mit Kommentar und Verdict (KI) |
| POST | `/chat` | generischer KI-Chat, von der App nicht genutzt (Altpfad) |

Alle Pfade außer `/`, `/auth/register` und `/auth/login` verlangen
`Authorization: Bearer <JWT>`. Fehler: `400` bei ungültiger Eingabe (z. B. Verdict
außerhalb −2..2), `401` ohne gültiges Token, `404` auch für fremde Ausgaben, `409`
bei vergebenem Benutzernamen, `429` mit `Retry-After` bei Rate-Limits.

## 6. Zentrale Entwurfsentscheidungen

### 6.1 API-Vertrag als Single Source of Truth

Jede Schnittstellenänderung beginnt in `api.yaml`; danach wird der Dart-Client neu
generiert. Client und Server können dadurch nicht unbemerkt auseinanderlaufen.
Preis: Der Generator erzeugt Code, den man nicht anpassen darf, und Eigenheiten
wie zwei Enum-Klassen aus einem `allOf` müssen im App-Code überbrückt
werden. Seit `category` Freitext ist, fällt diese Brücke weg.

### 6.2 Explizite Validierung statt `assert()`

`assert()` wird im Release-Build entfernt. Eingaben werden deshalb immer geprüft und
mit `400` abgelehnt. Datenbank-`CHECK`s sind nur die letzte Sicherung, damit ein
falscher Wert nie als `500` endet.

### 6.3 KI-Antworten sind nicht vertrauenswürdige Eingabe

Die Modellantwort wird defensiv geparst: erster `{...}`-Block, Beträge als Zahl,
String oder mit Komma, leere Felder → `null`, ein unbrauchbares Verdict kostet nur
das Verdict, nie die Ausgabe. Fehlt die Kategorie ganz, greift `other` als
Notfallwert. Die KI ist ein dünner Adapter vor dem bestehenden Formular, kein
eigener Code-Pfad: Der Nutzer sieht und korrigiert jedes Ergebnis, bevor es
gespeichert wird.

### 6.4 PostgreSQL mit eigenem Migrations-Runner

SQLite wurde durch PostgreSQL 16 in Docker Compose ersetzt, damit Tests, CI und
Entwicklung dieselbe Datenbank nutzen. Ein kleiner eigener Runner wendet beim Start
alle neuen Dateien aus `server_app/migrations/` in einer Transaktion an
(Advisory-Lock gegen parallele Starts, Tabelle `schema_version`). Angewendete
Dateien werden nie geändert. Eine Bibliothek wäre überdimensioniert, da nur
Vorwärts-Migrationen nötig sind. Zugangsdaten kommen aus der Umgebung oder der
`.env`, ohne Default-Passwort.

### 6.5 Kategorien als Daten, aber diszipliniert

Aus dem festen Enum wurde eine Tabelle. Gegen Synonym-Wildwuchs bevorzugt der
Prompt bestehende Kategorien; neue entstehen erst beim Speichern. `other` wird dem
Modell bewusst nicht angeboten: Ein angebotener Sammeltopf ist für das Modell ein
Signal und verhindert spezifische Kategorien. Unterkategorien geben feinere
Gruppierung, ohne die Oberkategorien aufzublähen.

### 6.6 Datentrennung im Server und im Schema

Die Nutzer-ID kommt ausschließlich aus dem geprüften JWT und steht in jeder
Abfrage; der zusammengesetzte Fremdschlüssel sichert zusätzlich auf
Datenbankebene ab. Passwörter werden mit bcrypt (Cost 12) in einem eigenen Isolate
gehasht, weil ein Hash rund 0,3 s dauert und sonst alle Anfragen blockieren würde.
Unbekannte Benutzernamen werden gegen einen Dummy-Hash geprüft, damit die
Antwortzeit keine Konten verrät. Login und Registrierung sind pro IP bzw. (IP,
Benutzername) begrenzt. Im Client verwirft der `ExpenseProvider` Antworten aus einer
früheren Sitzung, damit nach einem Benutzerwechsel keine fremden Daten erscheinen.
Details: [auth.md](details/auth.md).

### 6.7 Auswertungen als Projektionen im Client

Kategorie-Anteile, Sechs-Monats-Trend und Monatsvergleich werden aus den bereits
geladenen Ausgaben berechnet, ohne zusätzlichen Endpunkt, wie Views über einer
Tabelle. Zeitabhängige Getter erhalten ein injizierbares `now` und sind damit
deterministisch testbar.

Step 11 zeigte einen Logikfehler: Am 1. Dezember hätte der Vergleich "Dezember
(leer) gegen November" als "100 % gespart" angezeigt. Neue Seed-Daten allein hätten
das nicht behoben. Lösung: ein Monats-Stepper (Standard: aktueller Monat, begrenzt
auf den ältesten Monat mit Daten), neutrale Texte bei leerem Vor- oder
aktuellem Monat statt Division durch null, Deltas je Kategorie und Monate in
Lokalzeit statt UTC.

![Monatsvergleich mit Deltas je Kategorie](media/app-screenshots/analysis/MoM_perCat.png)

### 6.8 Persönlichkeit mit Grenzen

Verdict und Kommentar kommen aus demselben `/classify`-Aufruf wie die
Klassifizierung, ohne zweite Anfrage. Die Stimmung wird im Client aus den letzten
zehn Verdicts berechnet, in Ganzzahlen, weil −1,2 als `double` nicht exakt
darstellbar ist. Pfennig bewertet Käufe, nie Menschen; die Skala endet bei
"verzweifelt" statt "wütend", und die Farben kommen ohne Rot aus. Die Stimmung ist
nie nur an Bild oder Farbe erkennbar (Label und `Semantics` für Screenreader). Die
Detailansicht zeigt pro Ausgabe den passenden Hamster neben dem vollen Kommentar.
Details: [pfennig-fuchser.md](details/pfennig-fuchser.md).

![Detailansicht einer Ausgabe](media/app-screenshots/classification/p2.png)

### 6.9 Demo unabhängig vom Modell

`dart run bin/seed.dart` legt die Nutzer alice (proud) und bob (despairing) mit je
27 Ausgaben über zwei Monate an, inklusive fester Verdicts und Kommentare.
Das Skript nutzt dieselbe Funktion wie die Registrierung, ist idempotent und
berührt nur diese zwei Nutzer. Die Präsentation hängt damit nicht von der
Verfügbarkeit des Modells ab.

## 7. Tests und Qualität

- **Umfang:** 177 Backend-Tests (`dart test`), 114 Frontend-Tests (`flutter test`),
  alle grün; `dart analyze` und `flutter analyze` ohne Befunde.
- **Backend gegen echte Datenbank:** Jeder Server-Test startet den Server im
  Prozess und legt eine eigene, zufällig benannte PostgreSQL-Datenbank an, die die
  echten Migrationen durchläuft und danach gelöscht wird. Parallele Läufe teilen
  sich so einen Container, ohne sich zu stören. Isolationstests prüfen mit zwei
  Nutzern in beide Richtungen, dass keine fremden Daten sichtbar sind.
- **Frontend ohne Server:** Provider-Tests laufen gegen ein `FakeDefaultApi`;
  Login-Tests stecken einen `MockClient` in den generierten `ApiClient`, sodass
  Bearer-Header und Fehlerzuordnung (`401`, `409`, `429`) echt mitlaufen.
  Widget-Tests prüfen Stepper, Detailansicht und das Layout bei 375 × 667 px.
- **Gemeinsame Testdaten:** Der Flutter-Test liest dieselbe `demo_data.json` wie
  das Seed-Skript und prüft, dass alice "proud" und bob "despairing" ergibt.
- **CI (GitHub Actions):** Bei jedem Push und PR laufen Analyse und Tests beider
  Apps (Backend mit PostgreSQL-16-Service-Container, Flutter 3.47.7,
  `pub get --enforce-lockfile`). Danach analysiert SonarQube Cloud den App-Code mit
  den Coverage-Berichten. Alle drei Checks sind für `main` Pflicht.
- **SonarQube Cloud:** Quality Gate grün; Gesamt-Coverage 86,0 %, Coverage des
  neuen Codes in Step 11 98,5 %. Ausgeschlossen sind der generierte Client und
  `tools/` (Skripte für die Pixel-Art, kein App-Code). Eine lokale
  SonarQube-Instanz entfiel, da die Community Build keinen Dart-Analyzer hat.

![CI-Lauf mit drei Pflicht-Checks](media/app-screenshots/ci_sonarqube.png)

## 8. KI-Einsatz

**Im Produkt.** `gpt-6-luna` klassifiziert Freitext und liefert Titel, Betrag,
Kategorie, Unterkategorie, Kommentar und Verdict in einem JSON-Objekt. Der Prompt
enthält die Kategorien des Nutzers, die Persona und je Verdict-Stufe ein Beispiel.
Ein Live-Test zeigte, dass das Modell Formulierungen aus den Beispielen kopierte;
seitdem verbietet der Prompt das ausdrücklich. Jeder Aufruf wird lokal in
`docs/classification_log.jsonl` protokolliert (nicht versioniert; kuratierter
Auszug in `classification_log.sample.jsonl`), um das Modellverhalten für diese
Ausarbeitung auszuwerten. Diese Datei ist kein Nutzer-Feature.

**In der Entwicklung.** Der Code entstand mit dem Coding-Agenten Claude Code. Die
Regeln stehen in `CLAUDE.md`: MoSCoW-Reihenfolge, `api.yaml` statt generiertem
Code ändern, Tests für jeden neuen Handler und Provider, für jeden Schritt erst
ein Plan mit Freigabe, dann Code. Jeder Schritt hatte einen schriftlichen Brief
mit nummerierten Entscheidungen und einer Abnahmeliste. Die eigene Reflexion steht im
[AI Engineering Journal](ai_engineering_journal.md), das der Agent nicht bearbeitet.

Die menschliche Kontrolle lag bei den Entscheidungen und Abnahmen: Prüfen der
Seed-Zeilen als Tabelle, Korrekturen an Ton und Plausibilität der Kommentare,
Freigabe jedes Plans, Sichtprüfung in Chrome. Mehrfach fand der Agent beim Lesen
des bestehenden Codes Probleme, die im Auftrag nicht standen, etwa den
Monatsvergleich (Abschnitt 6.7) oder die offene CORS-Regel (Abschnitt 9).

## 9. Grenzen und Ausblick

**Bekannte Grenzen**

- CORS erlaubt noch jede Origin (`Access-Control-Allow-Origin: *`); vorgesehen ist
  nur die Origin der Web-App.
- Die Server-URL ist im Client fest auf `http://localhost:8082` gesetzt.
- Der shelf-Server läuft nicht in Docker Compose, nur die Datenbank.
- Rate-Limits liegen im Speicher eines Prozesses; kein Refresh-Token, kein
  serverseitiger Logout; das Token liegt im `localStorage`
  ([auth.md](details/auth.md)).
- Das Verdict entsteht nur beim KI-Parsen; nachträgliches Ändern von Betrag oder
  Kategorie aktualisiert es nicht. Manuelle Ausgaben beeinflussen die Stimmung nicht.
- Der Formular-Hinweis unter dem Kommentarfeld nennt noch den "KI-Finanzberater"
  (Stand vor Pfennig Fuchser).
- Die Kategorien-Deduplizierung ist nur trim + case-insensitive; Synonyme hängen am
  Prompt und an der Prüfung durch den Nutzer.
- `/classify` hat keinen Timeout und kein eigenes Rate-Limit; `/chat` ist ein
  ungenutzter Altpfad.

**Ausblick**

1. Ein-Befehl-Start (`run.sh`) und der Server als Compose-Dienst.
2. Live-Demo per QR-Code: umgesetzt mit `API_BASE_URL`, `REGISTER_MAX_PER_HOUR`,
   Cloudflare-Tunnel und eigener Demo-Datenbank; offen bleiben gleiche Origin
   und ein Rate-Limit für `/classify`.
3. Android: konfigurierbare Server-URL, `flutter_secure_storage` für das Token.
4. Pfennig Fuchser ausbauen: Punktestand, Sparziel, Budgets in der Stimmung.
5. CORS auf die App-Origin beschränken, CI-Tests zusätzlich in der Zeitzone
   Europe/Berlin.

## 10. Fazit

Smart Spend erfüllt alle Must- und Should-Anforderungen sowie die wichtigsten Could-Haves. Die feste MoSCoW-Reihenfolge hat sich klar ausgezahlt: Weil CRUD und Tests zuerst standen, ließ sich die KI einfach als Adapter vor dem Formular einbauen. Auch die späteren Umbauten wie PostgreSQL oder das Login-System liefen dadurch mit einem Sicherheitsnetz aus Tests.

Schwierig waren am Ende weniger die Features selbst, sondern falsche Annahmen: dass die KI immer gültiges JSON liefert, dass `assert()` auch im Release-Build prüft, dass der Monatsvergleich am 1. Dezember einfach funktioniert oder dass die Middleware-Reihenfolge bei 401-Fehlern egal ist.

Durch die Arbeit mit Claude Code habe ich das Projekt eher wie ein Product Owner gesteuert: weniger Code selbst schreiben, dafür Anforderungen festlegen, Pläne prüfen und Ergebnisse über Tests und im Browser abnehmen. Das hat immer dann gut funktioniert, wenn Regeln, Briefs und Abnahmelisten vorher klar aufgeschrieben waren.

