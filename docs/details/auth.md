# Details: Authentifizierung und Datentrennung

> Vertiefung zu [`documentation.md`](../documentation.md), Abschnitt 6.
> Umgesetzt in Step 7 (Backend) und Step 8 (Oberfläche).

![Login-Maske](../media/app-screenshots/authentification/Bildschirmfoto%202026-11-30%20um%2001.46.57.png)

## Ablauf

`POST /auth/register` nimmt `{username, password}` entgegen, legt den Nutzer an und
kopiert die 9 Basiskategorien für ihn, in einer Transaktion
(`createUserWithDefaults` in `server_app/lib/auth/user_store.dart`; das Seed-Skript
nutzt dieselbe Funktion). `POST /auth/login` prüft das Passwort und liefert
`{token, expiresAt}`. Der Client sendet das Token bei jeder weiteren Anfrage im
Header `Authorization: Bearer <JWT>`. Öffentlich sind nur `/`, `/auth/register` und
`/auth/login`; alles andere antwortet ohne gültiges Token mit `401`.

## Middleware-Reihenfolge

`server_app/lib/server.dart`: Logging → CORS → Auth → Router. CORS liegt außen,
damit Browser-Preflights (`OPTIONS`) ohne Token beantwortet werden und auch
`401`-Antworten die CORS-Header tragen; sonst sähe der Browser statt eines `401`
nur einen CORS-Fehler. Die Auth-Middleware prüft das Token und legt die Nutzer-ID
in den Request-Kontext (`request.change(context: ...)`).

## Datentrennung

Jede Abfrage auf `expenses` und `categories` filtert mit `WHERE user_id = @userId`;
die ID stammt ausschließlich aus dem geprüften Token, nie aus Body oder URL. Eine
fremde Ausgabe ist von einer nicht existierenden nicht zu unterscheiden (`404`).
Der `/classify`-Prompt sieht nur die eigenen Kategorien. Zusätzlich verhindert der
zusammengesetzte Fremdschlüssel `(user_id, category_id) → categories (user_id, id)`
auf Datenbankebene, dass eine Ausgabe auf eine fremde Kategorie zeigt.

## Benutzername und Passwort

- **Benutzername:** getrimmt, kleingeschrieben, dann gegen `^[a-z0-9._-]{3,32}$`
  geprüft. Keine E-Mail-Adresse: ohne Verifikation und Passwort-Reset (nicht im
  Umfang) würde sie nur personenbezogene Daten speichern.
- **Passwort:** bcrypt (Paket `bcrypt`, Cost 12, in Tests 4, über `BCRYPT_COST`
  einstellbar). Länge 8 bis 72 Byte, gezählt in UTF-8, weil bcrypt alles nach Byte
  72 ignoriert.
- **Isolate:** Das Paket rechnet synchron; ein Hash mit Cost 12 dauert gemessen rund
  0,3 s und würde den einzigen Isolate des Servers (und damit alle anderen Anfragen)
  blockieren. Deshalb läuft es in `Isolate.run`, einem eigenen Isolate mit eigenem
  Speicher.
- **Timing:** Bei unbekanntem Benutzernamen wird trotzdem gegen einen beim Start
  berechneten Dummy-Hash geprüft und dasselbe `401` geliefert wie bei falschem
  Passwort, damit die Antwortzeit nicht verrät, welche Konten existieren.

## Token

JWT mit HS256 (Paket `dart_jsonwebtoken`), Claims `sub` (Nutzer-ID), `iat`, `exp`,
gültig eine Stunde. Vor der Signaturprüfung müssen im Header `alg = HS256` und
`typ = JWT` stehen; alles andere, auch `alg = none`, wird abgelehnt. Das
Ablaufdatum wird gegen eine injizierte Uhr geprüft (testbar). Der Schlüssel
`JWT_SECRET` (mindestens 32 Byte) kommt aus der Umgebung oder der `.env`; fehlt er,
startet der Server nicht.

## Rate-Limits

Im Speicher, Schiebefenster (`server_app/lib/auth/rate_limiter.dart`):

- Login: 5 Fehlversuche pro (IP, Benutzername) in 15 Minuten; ein erfolgreicher
  Login setzt den Zähler zurück.
- Registrierung: 10 Versuche pro IP und Stunde.
- Danach `429` mit `Retry-After` in Sekunden. Abgelaufene Einträge werden bei jeder
  Prüfung entfernt.

## Client

- **Sitzung:** `AuthProvider` (ein `ChangeNotifier`) hält Token, `expiresAt` und
  Benutzernamen. Der generierte Client bekommt ein `HttpBearerAuth`, dessen
  `accessToken` eine Funktion ist: Sie wird bei jeder Anfrage aufgerufen und liefert
  das aktuelle Token. So gibt es genau einen `ApiClient`, auch nach einem
  Benutzerwechsel. Die Verdrahtung liegt in `lib/app_services.dart`; `main()` und
  die Widget-Tests nutzen dieselbe.
- **Speicher:** Ein `TokenStore`-Interface speichert die Sitzung, im Web über
  `shared_preferences` (= `localStorage`), damit sie einen Reload übersteht.
- **Start:** `restore()` liest die gespeicherte Sitzung; bis dahin zeigt das
  `AuthGate` einen Ladeindikator statt kurz die Login-Maske. Ein abgelaufenes Token
  wird verworfen.
- **Fehler:** Registrieren meldet danach automatisch an. Ein `401` auf eine
  geschützte Anfrage beendet die Sitzung mit "Session expired"; ein `401` von
  `/auth/login` heißt "Invalid username or password". `logout()` ist idempotent,
  damit mehrere gleichzeitige `401` nur eine Zustandsänderung auslösen. `429` zeigt
  die Wartezeit aus `Retry-After`, auf Minuten aufgerundet; Netzwerkfehler zeigen
  "Server not reachable".
- **Veraltete Antworten:** `ExpenseProvider` zählt Sitzungen; `clear()` erhöht den
  Zähler. Jede Anfrage merkt sich den Wert beim Start und verwirft ihre Antwort, wenn
  er sich geändert hat. Sonst könnte eine als `alice` gestartete Anfrage nach dem
  Login von `bob` dessen Liste füllen.

## Bekannte Grenzen

- `409` bei vergebenem Benutzernamen verrät, dass das Konto existiert. Bewusster
  Kompromiss zugunsten einer verständlichen Fehlermeldung; das Register-Limit pro IP
  bremst das Abfragen vieler Namen.
- Password Spraying: Der Login-Schlüssel (IP, Benutzername) verhindert nicht, dass
  von einer IP ein Passwort gegen viele Benutzernamen probiert wird.
- Die Limits liegen im Speicher eines Prozesses: Ein Neustart setzt sie zurück,
  mehrere Server-Instanzen teilen sie nicht.
- Kein Refresh-Token und kein Logout auf dem Server: Ein ausgegebenes Token bleibt
  bis zum Ablauf (1 Stunde) gültig.
- Das Token liegt im `localStorage`; eine XSS-Lücke würde es preisgeben. Ein
  `HttpOnly`-Cookie wäre sicherer, braucht aber CSRF-Schutz und passt nicht zum
  generierten Bearer-Client. Die kurze Laufzeit begrenzt den Schaden. Für Android ist
  `flutter_secure_storage` hinter demselben `TokenStore`-Interface vorgesehen.
- CORS erlaubt noch jede Origin (`Access-Control-Allow-Origin: *`); vorgesehen ist
  nur die Origin der Web-App.
