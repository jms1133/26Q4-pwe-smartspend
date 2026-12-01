# Details: Umsetzung nach Phasen

> Chronik zu [`documentation.md`](../documentation.md). Reflexion im
> [AI Engineering Journal](../ai_engineering_journal.md).

| Schritt | Inhalt | Tests danach | PR |
|---|---|---|---|
| Phase 1 – API-Vertrag | `Expense`/`ExpenseInput`, Kategorien-Enum, CRUD-Pfade; Client nach jeder Änderung neu generiert | – | – |
| Phase 2 – Backend-CRUD | SQLite, shelf-Handler je Route, Mapping Row → generiertes Modell, CORS, Port 8082 | 11 Backend | – |
| Phase 3 – Flutter-CRUD | `ExpenseProvider` (ChangeNotifier) mit load/add/edit/remove, Dashboard, Formular | 6 Provider | #1 |
| Phase 4 – KI-Klassifizierung | `AiService` (Secrets mit Präzedenz, defensives JSON-Parsing), `/classify`, "Parse with AI" | 7 AI | #2, #3 |
| Analytics | Kategorie-Anteil, Monatstrend, Monatsvergleich, clientseitig mit `fl_chart` | 12 Analytics | #4 |
| Dynamische Kategorien | Enum → Tabelle `categories`, find-or-create, dynamisches Dropdown, Forschungs-Log | 19 Backend | #5 |
| KI-Unterkategorien | optionale `subcategory` aus dem Prompt, defensiv geparst | 22 Backend | #7 |
| KI-Kommentar | lustiger Einzeiler im Feld `description`, positive und negative Beispiele | 24 Backend | #8 |
| Phase 0, Steps 1–6 – Infrastruktur | Test-Port, Docker Compose, SQLite → PostgreSQL (Migrationen, `NUMERIC`, `TIMESTAMPTZ`, `ON CONFLICT`), GitHub Actions, SonarQube Cloud, In-Process-Servertests | 51 Backend | #9–#12, #16 |
| Step 7 – Login-Backend | Migration 002, `/auth/*`, bcrypt im Isolate, JWT, Rate-Limits, Filter pro Nutzer | 108 Backend | #17 |
| Step 8 – Login-Oberfläche | `AuthProvider`, `TokenStore`, `AuthGate`, `401` beendet die Sitzung | 48 Frontend | #19 |
| Step 9 – Pfennig Fuchser | Migration 003 (`verdict`), Persona im Prompt, Stimmung, `MoodCard`, Pixel-Art | 136 / 90 | #21 |
| Step 10 – Seed-Skript | `bin/seed.dart`, `seed/demo_data.json`, alice (proud) und bob (despairing), idempotent | 152 / 94 | #23 |
| Step 11 – Demo-Feinschliff | Monats-Stepper mit Deltas je Kategorie, Monate in Lokalzeit, Detailansicht, Oktober-Historie im Seed | 177 / 114 | #24 |
| Step 12 – Abschlussdokumentation | diese Dokumentation, README, Quickstart auf frischem Klon geprüft | 177 / 114 | – |

Testzahlen "x / y" = Backend / Frontend.

## Schema-Migrationen

- `001_initial_schema.sql`: `categories` (global, Unique auf `lower(name)`, 9
  Basiskategorien), `expenses` mit Kategoriename als Text.
- `002_users.sql`: `users`; `user_id` auf beiden Tabellen; Kategorie per ID mit
  zusammengesetztem Fremdschlüssel; löscht bestehende Entwicklungsdaten
  (`TRUNCATE`), da sie keinem Nutzer gehören.
- `003_expense_verdict.sql`: `verdict SMALLINT` mit `CHECK (verdict BETWEEN -2 AND 2)`.
