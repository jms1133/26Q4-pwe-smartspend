# Smart Spend  Projektdokumentation (Ausarbeitung)

> Projekt Web-Entwicklung (26Q4), Modul bei Prof. Soltenborn.
> Diese Ausarbeitung fasst Idee, Architektur, Umsetzung, Entwurfsentscheidungen
> und Reflexion zusammen. Die vertiefenden KI-Interaktionen sind separat im
> `ai_engineering_journal.md` dokumentiert (wird gesondert eingereicht, nicht im
> Repo).
>
> STATUS: Lebendes Dokument. Mit jedem Feature erweitern. Offene Punkte sind mit
> `TODO` markiert.

---

## 1. Idee & Mehrwert

Viele Haushaltsbuch-Apps �berfordern Nutzer mit tief verschachtelten
Kategoriensystemen. "Smart Spend" verfolgt einen minimalistischen Ansatz: Der
Nutzer gibt eine Ausgabe als einfachen Satz ein (z. B. "Habe heute 15 Euro f�r
Kinokarten bezahlt"); ein KI-Modell (`gpt-6-luna`) extrahiert Betrag, Titel und
Kategorie als strukturiertes JSON.

**Mehrwert:**
- **Zeitersparnis:** keine manuelle Kategorisierung �ber Dropdown-Men�s.
- **Reduzierte kognitive Last:** keine eigenen Kategorisierungsregeln n�tig.
- **Konsistenz:** die KI sorgt f�r einheitliche Zuordnung.

(Ausf�hrlich in `README.md`, Abschnitte 12.)

## 2. Anforderungen (MoSCoW)

Die Anforderungen wurden nach MoSCoW priorisiert, um die verpflichtende
Kern-Webanwendung zuerst fertigzustellen und erst danach das KI-Feature zu
integrieren.

- **Must:** Flutter-Web-Client (Erfassungsformular, Dashboard, Historie),
  Dart-Backend (REST-API via OpenAPI, persistente DB, aggregierte Daten).
- **Should:** KI-Klassifizierung (Freitext � JSON), AI Engineering Journal.
- **Could:** automatische Tests + statische Analyse, Docker-Deployment.

Vollst�ndige Auflistung in `README.md`, Abschnitt 3. Die konsequente
MoSCoW-Reihenfolge ist in Journal-Eintrag 1 reflektiert.

## 3. Architektur

### 3.1 �berblick

Verteilte Client-Server-Architektur mit zentraler Datenbank und einem externen
KI-Dienst:

```
[ Flutter Web Client ]  --HTTP/JSON-->  [ Dart shelf Server ]  --SQL-->  [ PostgreSQL 16 (Docker) ]
   provider (State)                         CRUD + /classify
                                                 |
                                                 +--HTTPS-->  [ gpt-6-luna (OpenAI) ]
```

> TODO: Architektur-Diagramm als Grafik einf�gen (z. B. draw.io / Mermaid-Export).

### 3.2 Komponenten

| Schicht | Technologie | Ort | Aufgabe |
|---|---|---|---|
| Frontend | Flutter Web, `provider` | `flutter_application/lib/` | UI, State-Management |
| Backend | Dart, `shelf`, `shelf_router` | `server_app/bin/`, `server_app/lib/` | REST-API, CORS, DB-Zugriff |
| API-Vertrag | OpenAPI 3.0 | `api.yaml` | Single Source of Truth Client�Server |
| Generierter Client | OpenAPI Generator (Dart) | `openapi/` | typisierter API-Client (read-only) |
| Persistenz | PostgreSQL 16 in Docker Compose, Dart-Paket `postgres` (Connection-Pool) | `server_app/lib/db/`, `docker-compose.yml` | Speicherung der Ausgaben und Kategorien |
| KI | `gpt-6-luna` via HTTPS | `server_app/lib/services/ai_service.dart` | Text-Klassifizierung |

### 3.3 Datenmodell

Tabelle `users` (seit Migration `002_users.sql`): `id` (PK, Identity), `username`
(Unique-Index auf `lower(username)`), `password_hash` (bcrypt), `created_at`.

Tabelle `expenses` (PostgreSQL): `id` (PK, `GENERATED ALWAYS AS IDENTITY`), `user_id`
(FK auf `users`, `ON DELETE CASCADE`), `category_id`, `title`,
`subcategory` (optional), `description` (optional), `amount` (`NUMERIC(12, 2)`, exakte
Cent-Betraege; in der API weiterhin `number`, Umrechnung nur im Handler),
`timestamp` (`TIMESTAMPTZ`, Default `now()`; in der API als ISO-8601 in UTC),
`verdict` (seit Migration `003_expense_verdict.sql`: `SMALLINT`, optional,
`CHECK (verdict BETWEEN -2 AND 2)`; Bewertung durch Pfennig Fuchser, siehe Abschnitt 3.6).
Der zusammengesetzte Fremdschluessel `(user_id, category_id) -> categories (user_id, id)`
verhindert, dass eine Ausgabe auf die Kategorie eines anderen Nutzers zeigt. Die API
liefert weiterhin den Kategorienamen (per `JOIN`), das `Expense`-Schema blieb gleich.

Tabelle `categories` (PostgreSQL): `id` (PK, Identity), `user_id` (FK auf `users`),
`name` mit Unique-Index auf `(user_id, lower(name))`: jede Kategorie gehoert genau
einem Nutzer, Eindeutigkeit gilt case-insensitive pro Nutzer.
Die 9 Basiskategorien stehen als Dart-Konstante in
`server_app/lib/db/default_categories.dart` und werden bei der Registrierung in derselben
Transaktion fuer den neuen Nutzer angelegt (frueher globaler Seed in Migration 001).
`other` ist bewusst **nicht** Teil davon (siehe Abschnitt 5, Entwurfsentscheidung 6).

Im API-Vertrag: `ExpenseInput` (vom Client gesendet) und `Expense` (`allOf`
ExpenseInput + server-vergebene `id`/`timestamp`). `category` war urspruenglich
ein Enum im `api.yaml`; seit dem Feature "Dynamische Kategorien" ist es ein
Freitext-String, der serverseitig gegen die `categories`-Tabelle find-or-create
(case-insensitive) aufgeloest wird. `subcategory` ist ein optionaler
Freitext-Zusatz: eine feinere Gruppierung unterhalb der stabilen Oberkategorie
(z. B. Casino -> `entertainment`/`gambling`), die die KI beim Klassifizieren
optional mitliefert (siehe Journal 8). `description` beherbergt den optionalen
**KI-Kommentar**: ein kurzer, lustiger Einzeiler, seit Step 9 in der Stimme von
Pfennig Fuchser (vorher "Finanzberater", siehe Journal 9) - frei editierbar, Feld
bleibt general-purpose. `verdict` ist ein optionaler Integer von -2 bis +2; fehlt er,
wurde die Ausgabe nicht von der KI bewertet (manuelle Eingabe).

**Forschungs-Log (nur Dokumentation):** `docs/classification_log.jsonl` haelt
pro `/classify`-Aufruf eine JSON-Zeile fest (Eingabe, bekannte Kategorien, rohe
Modellantwort, geparstes Ergebnis inkl. `parsed_subcategory`,
`parsed_description` und `parsed_verdict`, `was_new_category`). Es ist **kein** Nutzer-Feature und
wird **nicht** in der App-DB gespeichert; es dient allein der Analyse des
Modellverhaltens fuer diese Ausarbeitung (vgl. Journal 7, 8, 9). Seit Step 9
ist die Datei in `.gitignore`; ein kuratierter Auszug liegt in
`docs/classification_log.sample.jsonl`.

### 3.4 API-Endpunkte

| Methode | Pfad | Zweck |
|---|---|---|
| GET | `/expenses` | alle Ausgaben auflisten |
| POST | `/expenses` | Ausgabe anlegen |
| PUT | `/expenses/{id}` | Ausgabe aktualisieren |
| DELETE | `/expenses/{id}` | Ausgabe l�schen |
| POST | `/classify` | Freitext -> strukturierter `ExpenseInput` (KI) |
| GET | `/categories` | alle Kategorien auflisten |
| POST | `/categories` | Kategorie find-or-create (case-insensitive) |
| POST | `/chat` | generischer Chat-Endpunkt (Alt-Pfad) |
| POST | `/auth/register` | Nutzer anlegen (oeffentlich) |
| POST | `/auth/login` | Anmelden, liefert JWT (oeffentlich) |

Alle Endpunkte ausser `/`, `/auth/register` und `/auth/login` verlangen den Header
`Authorization: Bearer <JWT>` und antworten sonst mit `401`.

### 3.5 Authentifizierung und Datentrennung

**Ablauf.** `POST /auth/register` nimmt `{username, password}` entgegen, legt den Nutzer
an und kopiert die Basiskategorien fuer ihn (eine Transaktion). `POST /auth/login`
prueft das Passwort und liefert `{token, expiresAt}`. Der Client sendet das Token bei
jeder weiteren Anfrage im `Authorization`-Header.

**Middleware-Reihenfolge** (`server_app/lib/server.dart`): Logging -> CORS -> Auth ->
Router. CORS liegt aussen, damit Browser-Preflights (`OPTIONS`) ohne Token beantwortet
werden und auch `401`-Antworten die CORS-Header tragen; sonst saehe der Browser statt
eines `401` nur einen CORS-Fehler. Die Auth-Middleware prueft das Token und legt die
Nutzer-ID in den Request-Kontext (`request.change(context: ...)`).

**Datentrennung.** Jede Abfrage auf `expenses` und `categories` filtert mit
`WHERE user_id = @userId`, wobei die ID ausschliesslich aus dem geprueften Token stammt,
nie aus Body oder URL. Eine fremde Ausgabe ist von einer nicht existierenden nicht zu
unterscheiden (`404`). Der `/classify`-Prompt sieht nur die eigenen Kategorien.

**Benutzername.** Wird getrimmt und kleingeschrieben, dann gegen `^[a-z0-9._-]{3,32}$`
geprueft. Keine E-Mail-Adresse: ohne Verifikation und Passwort-Reset (nicht im Umfang)
wuerde sie nur personenbezogene Daten speichern.

**Passwoerter.** bcrypt (Paket `bcrypt`, Cost 12, in Tests 4). Laenge 8 bis 72 Byte,
gezaehlt in UTF-8, weil bcrypt alles nach Byte 72 ignoriert. Das Paket rechnet
synchron; ein Hash mit Cost 12 dauert gemessen rund 0,3 s (Cost 4: 15 ms) und wuerde den einzigen Isolate des
Servers (und damit alle anderen Anfragen) blockieren. Deshalb laeuft es in
`Isolate.run`, also in einem eigenen Isolate mit eigenem Speicher. Bei unbekanntem
Benutzernamen wird trotzdem gegen einen beim Start berechneten Dummy-Hash geprueft und
dasselbe `401` geliefert wie bei falschem Passwort, damit die Antwortzeit nicht verraet,
welche Konten existieren.

**Token.** JWT mit HS256 (Paket `dart_jsonwebtoken`), Claims `sub` (Nutzer-ID), `iat`,
`exp`, gueltig eine Stunde. Vor der Signaturpruefung muss der Header `alg = HS256` und
`typ = JWT` enthalten; alles andere, auch `alg = none`, wird abgelehnt. Das Ablaufdatum
wird gegen eine injizierte Uhr geprueft (testbar wie die Analytics-Getter). Der
Schluessel `JWT_SECRET` (mindestens 32 Byte) kommt aus der Umgebung oder der `.env`;
fehlt er, startet der Server nicht.

**Rate-Limits** (im Speicher, Schiebefenster): Login 5 Fehlversuche pro (IP,
Benutzername) in 15 Minuten, ein erfolgreicher Login setzt den Zaehler zurueck;
Registrierung 10 Versuche pro IP und Stunde. Danach `429` mit `Retry-After` in Sekunden.
Abgelaufene Eintraege werden bei jeder Pruefung entfernt.

**Client: Sitzung.** `AuthProvider` (ein `ChangeNotifier`) haelt Token, `expiresAt` und
Benutzernamen. Der generierte Client bekommt ein `HttpBearerAuth`, dessen `accessToken`
eine Funktion ist: sie wird bei jeder Anfrage aufgerufen und liefert das aktuelle Token
(leer = kein Header). So gibt es genau einen `ApiClient`, auch nach einem
Benutzerwechsel. Die Verdrahtung liegt in `lib/app_services.dart`; `main()` und die
Widget-Tests nutzen dieselbe. Ein `TokenStore`-Interface speichert die Sitzung, im Web
ueber `shared_preferences` (= `localStorage`), damit sie einen Reload uebersteht.

**Client: Ablauf.** Beim Start liest `restore()` die gespeicherte Sitzung; bis dahin zeigt
das `AuthGate` einen Ladeindikator statt kurz die Login-Maske. Ein abgelaufenes Token
wird verworfen. Registrieren meldet danach automatisch an; scheitert nur dieser Login,
erscheint "Account created, please log in". Antwortet der Server auf eine geschuetzte
Anfrage mit `401`, endet die Sitzung mit dem Hinweis "Session expired"; ein `401` von
`/auth/login` selbst heisst dagegen immer "Invalid username or password". `logout()` ist
idempotent, damit mehrere gleichzeitige `401` nur eine Zustandsaenderung ausloesen. Beim
Ende einer Sitzung werden die Ausgabendaten geleert und auf den Navigator gelegte Seiten
(Formular, Analytics) geschlossen. `429` zeigt die Wartezeit aus `Retry-After`, auf
Minuten aufgerundet; Netzwerkfehler (der Client verpackt sie als `ApiException(400)` mit
`innerException`) zeigen "Server not reachable".

**Client: veraltete Antworten.** `ExpenseProvider` zaehlt Sitzungen; `clear()` erhoeht den
Zaehler. Jede Anfrage merkt sich den Wert beim Start und verwirft ihre Antwort, wenn er
sich geaendert hat. Sonst koennte eine als `alice` gestartete Anfrage nach dem Login von
`bob` dessen Liste fuellen.

**Bekannte Grenzen.**
- `409` bei vergebenem Benutzernamen verraet, dass das Konto existiert. Bewusster
  Kompromiss zugunsten einer verstaendlichen Fehlermeldung; das Register-Limit pro IP
  bremst das Abfragen vieler Namen.
- Password Spraying: Der Login-Schluessel (IP, Benutzername) stoppt nicht, dass von einer
  IP ein Passwort gegen viele Benutzernamen probiert wird; jeder Name hat sein eigenes
  Kontingent.
- Die Limits liegen im Speicher eines Prozesses: ein Neustart setzt sie zurueck, mehrere
  Server-Instanzen teilen sie nicht.
- Kein Refresh-Token und kein Logout auf dem Server: ein ausgegebenes Token bleibt bis
  zum Ablauf (1 Stunde) gueltig.
- Das Token liegt im `localStorage`. Jedes Skript auf der Seite kann es lesen; eine
  XSS-Luecke wuerde es preisgeben. Ein `HttpOnly`-Cookie waere sicherer, braucht aber
  CSRF-Schutz und passt nicht zum generierten Bearer-Client. Die kurze Laufzeit
  (1 Stunde) begrenzt den Schaden. Fuer Android ist spaeter `flutter_secure_storage`
  hinter demselben `TokenStore`-Interface vorgesehen.

### 3.6 Charakter: Pfennig Fuchser

**Figur.** Pfennig Fuchser ist ein pensionierter Hamster-Buchhalter: grummelig, aber
liebenswert. Er zaehlt alles zweimal und ist besessen vom Sparen, aber nicht geizig:
Geld ist zum guten Leben da, nur nicht zum Verschwenden. Aussen grummelig, innen
weich; er lobt nie direkt ("good job" ist tabu), sondern gibt widerwillig zu, dass
etwas vernuenftig war. Er kritisiert den Kauf, nie die Person, und antwortet in der
Sprache des Nutzers. Die Persona steht als Daten in `server_app/lib/services/ai_service.dart`
(Klasse `Persona`, Liste `personas` mit einem Eintrag, `defaultPersona`), damit weitere
Persoenlichkeiten spaeter nur neue Eintraege sind.

**Taschenrechner statt Muenze.** Er haelt einen Taschenrechner, keine Muenze und
keinen Geldsack. Der Taschenrechner passt zu einem Buchhalter; eine Muenze stuende
nur fuer Gier. Pfennig Fuchser geht es ums Sparen und um die Genauigkeit seines
Berufs, nicht darum, reich zu werden; das passt zu "zaehlt alles zweimal" und
"sparsam, nicht geizig". Der Taschenrechner kommt auch in seinen Texten vor (z. B. die feste
Zeile "Nothing to judge yet. My calculator is ready.").

**Verdict.** Derselbe `/classify`-Aufruf liefert neben Kategorie und Kommentar ein
`verdict` von -2 (Verschwendung) bis +2 (vernuenftig, Sparen, Gesundheit, Zukunft);
es gibt keine zusaetzliche Anfrage. Bewertet wird die Ausgabe in Bezug aufs Sparen,
nie die Person. Der Prompt enthaelt je Stufe ein Beispiel, deutsch und englisch
gemischt, jeder Kommentar passend zu seinem Verdict (Beispiele praegen das Modell
staerker als Regeln, Journal 9). Nach dem Live-Test gegen gpt-6-luna kopierte das
Modell Formulierungen aus den Beispielen; seitdem steht nach den Beispielen: "The
examples show tone only; never reuse their wording". Das Parsen ist defensiv: nur ein
Integer -2..2 (oder ein ganzzahliger Double wie `1.0`) wird uebernommen, alles andere
wird `null`; ein unbrauchbares Verdict kostet das Verdict, nie die Ausgabe. Der Server
lehnt beim Anlegen und Aendern Werte ausserhalb -2..2 mit `400` ab; der `CHECK` in der
Datenbank ist nur die letzte Sicherung, damit ein falscher Wert nie ein `500` wird.

**Stimmung.** `moodFromVerdicts` (`flutter_application/lib/models/mood.dart`) bildet
den Durchschnitt `a` der neuesten hoechstens 10 Verdicts (Ausgaben ohne Verdict
zaehlen nicht; keine Verdicts = neutral):

| Durchschnitt | Stimmung | Bild |
|---|---|---|
| `a <= -1,2` | despairing | `hamster_m2.png` |
| `-1,2 < a < -0,4` | grumpy | `hamster_m1.png` |
| `-0,4 <= a <= 0,4` | neutral | `hamster_0.png` |
| `0,4 < a < 1,2` | content | `hamster_p1.png` |
| `a >= 1,2` | proud | `hamster_p2.png` |

Verglichen wird in Ganzzahlen (`5 * Summe` gegen `-6 * n` usw.), weil `-1,2` als
`double` nicht exakt darstellbar ist und eine Summe genau auf der Grenze sonst auf
der falschen Seite landen koennte. `ExpenseProvider.mood` sortiert nach `timestamp`
absteigend, bei Gleichstand nach `id`, weil die Listenreihenfolge nicht verlaesslich
ist (`addExpense` haengt hinten an). Der Provider haelt nur die Daten des angemeldeten
Nutzers, und `clear()` leert sie beim Logout; die Stimmung ist daher pro Nutzer, ohne
zusaetzlichen Filter.

**Warum keine Wut.** Die Skala endet unten bei "verzweifelt", nicht bei "wuetend".
Wut wuerde sich gegen den Nutzer richten, Verzweiflung richtet sich gegen die
Ausgabe; das passt zur Regel "nie beleidigend" und zum weichen Kern der Figur. Deshalb
haben auch die Farben kein Rot: jede Stimmung hat einen eigenen Seed fuer
`ColorScheme.fromSeed` aus seinem Outfit (Westenbraun, gedaempftes Braun-Orange,
Fell-Orange, Oliv, Schirmmuetzen-Gruen; `lib/theme/hamster_palette.dart`). Die Karte
nutzt `primaryContainer`/`onPrimaryContainer` des jeweiligen Schemas fuer lesbaren
Kontrast und blendet per `AnimatedContainer` in 400 ms um.

**Darstellung.** Die `MoodCard` (`lib/widgets/mood_card.dart`) steht oben im
Dashboard ueber der Summe: Avatar, Name, Stimmungs-Label und eine Sprechblase mit dem
Kommentar der neuesten bewerteten Ausgabe. Die Stimmung ist nie nur ueber Bild oder
Farbe erkennbar: das Label steht immer daneben, und `HamsterAvatar` hat ein
`Semantics`-Label fuer Screenreader (Barrierefreiheit). Ohne Ausgaben zeigt das
Dashboard die neutrale Karte und eine feste Zeile in seiner Stimme; die Login-Maske
zeigt den neutralen Avatar ueber dem Titel.

**Pixel-Art.** Die fuenf Originale (2048 x 2048 px, RGBA mit echtem Alphakanal) liegen
ausserhalb des Repos. Das Pixelraster wurde gemessen (20,48 px pro Bildpixel) und jedes
Bild per Nearest-Neighbour (Abtastung der Blockmitte, keine Glaettung) auf das native
Raster von 100 x 100 px verkleinert. Die Skripte liegen in `tools/` (nur
Python-Standardbibliothek: `downscale.py`, `pitch.py`, `grid.py`, `alpha_check.py`,
`pngio.py`); `python3 tools/downscale.py <ordner>` erzeugt die fuenf Assets
byte-identisch neu. In der App rendert `HamsterAvatar` mit `FilterQuality.none` und
rundet die Groesse auf ganze Vielfache von 100 px ab, damit jedes Bildpixel ein
gleich grosses Quadrat bleibt.

**Bekannte Grenzen.**
- Das Verdict entsteht nur beim KI-Parsen. Aendert der Nutzer danach Betrag oder
  Kategorie im Formular, bleibt das Verdict unveraendert (wie der Kommentar). Erst ein
  erneutes Parsen ersetzt es.
- Manuell erfasste Ausgaben haben kein Verdict und beeinflussen die Stimmung nicht.
- `PUT` ersetzt die Ausgabe vollstaendig: ohne `verdict` im Body wird es geloescht
  (so in `api.yaml` beschrieben). Das Bearbeitungsformular schickt das bestehende
  Verdict deshalb mit.
- Die Stimmung bewertet nur die letzten 10 Bewertungen; Budgets und Sparziel fliessen
  noch nicht ein (Ausblick).

**Screenshots** (Dashboard je Stimmung):

| despairing | grumpy | neutral |
|---|---|---|
| ![despairing](screenshots/mood_m2.png) | ![grumpy](screenshots/mood_m1.png) | ![neutral](screenshots/mood_0.png) |

| content | proud |
|---|---|
| ![content](screenshots/mood_p1.png) | ![proud](screenshots/mood_p2.png) |

## 4. Umsetzung nach Phasen

- **Phase 1  API-Vertrag:** `Expense`/`ExpenseInput`-Schemata, Kategorien-Enum,
  CRUD-Pfade. Client nach jeder �nderung neu generiert (`/openapi` nie manuell
  editiert). � Journal 1.
- **Phase 2  Backend-CRUD:** SQLite-Anbindung, shelf-Handler je Route,
  Mapping SQL-Row � generiertes Modell, CORS-Middleware, Port 8082.
  11 Server-Tests. � Journal 2, 3.
- **Phase 3  Flutter-CRUD-UI:** `ExpenseProvider` (ChangeNotifier) mit
  load/add/edit/remove, Dashboard + Formular, gebunden an den generierten
  Client. 6 Provider-Tests. � Journal 4.
- **Phase 4  KI-Klassifizierung:** `AiService` (Secrets-Laden mit
  Pr�zedenz, defensives JSON-Parsing), `/classify`-Endpunkt, "Parse with
  AI"-Feld im Formular. 7 AI-Tests. � Journal 5.
- **Analytics-Dashboard:** clientseitig abgeleitete Auswertungen
  (Kategorie-Anteil, Monatstrend, Monatsvergleich) via `fl_chart`.
  12 Analytics-Tests. Journal 6.
- **Dynamische Kategorien:** `category` vom Enum zu einer `categories`-Tabelle
  migriert; `/categories`-Endpunkte, find-or-create beim Speichern, dynamisches
  Dropdown (bestehende Liste + KI-Vorschlag "(new)" + Freitext). Prompt
  bevorzugt bestehende Kategorien bzw. erfindet eine spezifische neue und
  vermeidet Sammelkategorien wie `other`. Forschungs-Log fuer die KI-Analyse.
  19 Backend-Tests. Journal 7.
- **KI-Unterkategorien:** Der `/classify`-Prompt liefert zusaetzlich eine
  optionale `subcategory` (feinere Gruppierung unterhalb der stabilen
  Oberkategorie, z. B. Casino -> `entertainment`/`gambling`); defensives Parsen
  (leer/fehlend -> `null`), Anzeige/Bearbeitung im vorhandenen Formularfeld.
  Datenmodell war bereits vorbereitet (keine Client-Neugenerierung noetig).
  22 Backend-Tests. Journal 8.
- **KI-Kommentar:** Der `/classify`-Prompt liefert zudem einen optionalen,
  lustigen Einzeiler aus Sicht eines Finanzberaters (tadelnd bei Verschwendung,
  anerkennend bei sinnvollen Kaeufen) im vorhandenen `description`-Feld. Prompt
  enthaelt positive UND negative Beispiele plus Sprach-/"nie beleidigend"-Regel.
  Feld in "KI-Kommentar" umbenannt, frei editierbar. 24 Backend-Tests. Journal 9.
- **Phase 0 (Infrastruktur), Schritt 3 - PostgreSQL-Migration:** DB-Schicht von
  `sqlite3` auf das Paket `postgres` (Connection-Pool) umgestellt; Handler sind
  jetzt durchgehend `async`. Schema per nummerierten SQL-Migrationen mit
  `schema_version`-Tabelle, `IDENTITY`-Spalten statt `AUTOINCREMENT`,
  `NUMERIC(12, 2)` fuer Betraege, `TIMESTAMPTZ` statt ISO-Text, Unique-Index auf `lower(name)` statt
  `COLLATE NOCASE`, Find-or-create als ein `INSERT ... ON CONFLICT ... DO UPDATE
  ... RETURNING`, `RETURNING` statt `lastInsertRowId`. Verbindungsdaten aus
  `.env`/Umgebung (`DbConfig`). 51 Backend-Tests.
- **Login-System (Backend):** Migration `002_users.sql` (Tabelle `users`,
  `user_id` auf `expenses` und `categories`, zusammengesetzter Fremdschluessel),
  `/auth/register` und `/auth/login`, bcrypt im Isolate, JWT (HS256), Auth-Middleware,
  Rate-Limits, alle Abfragen pro Nutzer gefiltert (siehe Abschnitt 3.5). Bestehende
  Ausgaben und Kategorien werden von der Migration geloescht (nur Entwicklungsdaten).
  108 Backend-Tests, darunter Isolationstests mit zwei Nutzern in beide Richtungen.
- **Login-Oberflaeche (Flutter):** `AuthProvider`, `TokenStore` mit `shared_preferences`,
  Bearer-Token per Getter im generierten Client, `AuthGate` (Ladeindikator, Login,
  Dashboard), Login/Registrierung in einer Maske, Benutzername und Logout in der
  AppBar, `401` beendet die Sitzung (siehe Abschnitt 3.5). 48 Frontend-Tests.
- **Pfennig Fuchser (Step 9, PoC):** `verdict` im API-Vertrag und Migration
  `003_expense_verdict.sql`, Persona und Verdict im `/classify`-Prompt, defensives
  Parsen, Validierung in den Handlern; im Client Stimmung aus den letzten 10 Verdicts,
  `MoodCard` und `HamsterAvatar` mit fuenf Pixel-Art-Bildern, Farbschema je Stimmung
  (siehe Abschnitt 3.6). 136 Backend-Tests, 90 Frontend-Tests.

## 5. Entwurfsentscheidungen (Auswahl)

Die ausf�hrlichen Begr�ndungen stehen im AI Engineering Journal; hier die
Kurzfassung:

1. **MoSCoW vor Begeisterung:** erst die testbare CRUD-App, dann die KI als
   d�nner Adapter in den bestehenden Create-Flow  kein paralleler Code-Pfad.
   (Journal 1)
2. **Explizite Validierung statt `assert()`:** `assert()` wird im Release-Build
   entfernt; Eingabepr�fung erfolgt daher unbedingt und gibt sauberes `400`
   zur�ck. (Journal 2)
3. **Dual-Enum-Br�cke:** der Generator erzeugt aus `allOf` zwei Enum-Klassen;
   �berbr�ckt wird auf dem String-`.value` als stabiler Wire-Repr�sentation.
   (Journal 3)
4. **KI-Grenze = nicht vertrauensw�rdige Eingabe:** defensives Parsen der
   Modellantwort (erster `{...}`-Block, String-/Komma-Betr�ge, Fallback
   `other`). (Journal 5)
5. **Analytics als "Views":** Auswertungen sind Projektionen �ber die bereits im
   Provider gecachten Daten  kein zus�tzlicher Backend-Endpunkt. (Journal 6)
6. **Kategorien als Daten, aber diszipliniert:** `category` wurde vom festen
   Enum zu einer DB-Tabelle (find-or-create, case-insensitive; heute per Unique-Index auf `lower(name)`). Gegen
   Synonym-Wildwuchs wirkt A+C: der KI-Prompt bevorzugt bestehende Kategorien
   (A), neue entstehen erst beim Speichern (C). `other` ist bewusst nicht mehr
   geseedet und wird dem Modell nicht angeboten - es ueberlebt nur als
   Not-Fallback fuer eine leere Modellantwort. Begruendung: ein Seed-Wert ist
   fuer das Modell auch ein Signal; `other` als bequemer Sammeltopf verhindert
   spezifische Kategorien. (Journal 7)
7. **PostgreSQL statt SQLite, Zugangsdaten nur im Server:** der Server liest
   Host/Port/DB/User/Passwort aus Umgebungsvariablen bzw. der `.env` im
   Repo-Root (dieselbe Datei wie Docker Compose), ohne Default-Passwort.
   Das Schema wird ueber nummerierte SQL-Dateien (`server_app/migrations/NNN_name.sql`)
   verwaltet: beim Start wendet der Server alle noch nicht in `schema_version`
   eingetragenen Dateien in einer Transaktion an (Advisory-Lock gegen parallele
   Starts, bei Fehler kompletter Rollback). Bereits angewendete Dateien werden nie
   geaendert, Aenderungen (z. B. `users` fuer den Login) kommen als neue Datei.
   Eigener kleiner Runner statt Bibliothek, da nur Vorwaerts-Migrationen noetig sind.
8. **Datentrennung im Server und im Schema:** die Nutzer-ID kommt nur aus dem
   geprueften Token und steht in jeder Abfrage; zusaetzlich verhindert der
   zusammengesetzte Fremdschluessel `(user_id, category_id)` fremde Kategorien auf
   Datenbankebene. PostgreSQL-Row-Level-Security waere eine weitere Schicht, ist aber
   nicht im Umfang. Details und bekannte Grenzen in Abschnitt 3.5.
9. **Persoenlichkeit mit Grenzen:** Pfennig Fuchser bewertet Ausgaben, nie Menschen;
   die Stimmungsskala endet bei "verzweifelt" statt "wuetend" und hat kein Rot. Das
   Verdict kommt aus demselben KI-Aufruf wie die Klassifizierung, die Stimmung wird
   im Client aus bereits geladenen Daten berechnet (wie die Analytics, Entscheidung 5).
   Details in Abschnitt 3.6.

## 6. Qualit�tssicherung

- **Automatische Tests:** Backend `dart test` (136, inkl. Verdict-Parsing, Migration 003 und Verdict-Handler, Server-CRUD, Betraege und Kategorien gegen PostgreSQL, Migrationen, DB-Konfiguration, AI-Parsing
  mit Unterkategorien und KI-Kommentar, Kategorien-Handler, Registrierung/Login,
  JWT-Varianten, CORS, Rate-Limits und Datentrennung zwischen zwei Nutzern); Frontend
  `flutter test` (90: Provider, Analytics, AuthProvider, TokenStore, Sitzungswechsel
  und Login-Ablauf als Widget-Tests, Stimmungsfunktion mit allen Grenzen,
  Stimmungs-Getter, Verdict im Formular, Avatar und MoodCard). Alle gruen.
- **SonarQube Cloud:** analysiert App-Code beider Apps mit Coverage aus `lcov.info`.
  Ausgeschlossen (`sonar.exclusions` in `sonar-project.properties`) sind unter
  anderem der generierte Client `openapi/` und `tools/`: dort liegen das
  OpenAPI-Generator-JAR und die Python-Skripte, mit denen die Hamster-Bilder einmalig
  aufbereitet wurden. Das ist Build-Werkzeug fuer Bilder, kein App-Code; es laeuft
  weder im Server noch im Client und hat keine Tests.
- **Statische Analyse:** `dart analyze` und `flutter analyze` ohne Befunde.
- **Teststrategie:** Provider-Tests laufen gegen einen `FakeDefaultApi`
  (kein Server/DB n�tig); zeitbasierte Analytics-Methoden erhalten ein
  injizierbares `now` f�r deterministische Tests.
- **Login-Tests:** ein `FakeBackend` auf Basis von `MockClient` (Paket `http`) wird
  als HTTP-Client in den generierten `ApiClient` gesteckt und antwortet wie der Server
  (`401`, `409`, `429` mit `Retry-After`). So laufen Bearer-Header, Fehlerzuordnung und
  `AppServices`-Verdrahtung echt mit.
- **Datenbank-Isolation in Tests:** jeder Server-Test legt eine eigene,
  zufaellig benannte PostgreSQL-Datenbank (`smart_spend_test_<zeit>_<zufall>`)
  an und loescht sie danach (`DROP DATABASE ... WITH (FORCE)`). Parallele
  Testlaeufe (z. B. mehrere Agents) teilen sich so einen `db`-Container, ohne
  sich gegenseitig Daten zu ueberschreiben, und jeder Test durchlaeuft die echten
  Migrationen. Ersetzt SQLites `:memory:`.

> TODO: Screenshots einf�gen (Dashboard, Formular, Analytics, KI-Parsing).

## 7. Lokale Ausf�hrung

PostgreSQL-Container plus zwei Prozesse (Datenbank, dann Backend, dann Frontend). Details inkl. Troubleshooting in `README.md`,
Abschnitt 5. Kurz:

```bash
# Einmalig: cp .env.example .env, POSTGRES_PASSWORD und JWT_SECRET setzen
# (JWT_SECRET z. B. mit: openssl rand -base64 48)
docker compose up -d --wait                   # PostgreSQL 16 auf 127.0.0.1:5432

# Terminal 1  Backend
cd server_app && dart run bin/server.dart     # http://0.0.0.0:8082

# Terminal 2  Frontend
cd flutter_application && flutter run -d chrome
```

## 8. Ausblick / Future Work

Geplante bzw. diskutierte Erweiterungen (nach Aufwand/Abh�ngigkeit geordnet):

1. **Login-Oberflaeche:** umgesetzt (Abschnitte 3.5 und 4).
2. **Ger�te-Synchronisierung:** f�llt weitgehend aus dem (Docker-)Deployment
   des Backends ab; pro Nutzer korrekt erst mit Login.
3. **Android-Version:** gleicher Flutter-Code; ben�tigt eine konfigurierbare
   Server-URL statt `localhost` sowie ein erreichbares Backend.

Bereits umgesetzt (vormals hier geplant): **KI-Unterkategorien** (optionale
`subcategory` aus der KI, siehe Abschnitt 4, Journal 8).

> TODO: nach Umsetzung jeweils in Abschnitt 4/5 nachziehen.

## 9. Fazit

> TODO: Abschlie�ende Reflexion schreiben (Was lief gut, was war schwierig,
> was wurde �ber Dart/Flutter/verteilte Architektur gelernt). Material daf�r
> liefern die sechs Journal-Eintr�ge.
