# ![Smart Spend](flutter_application/assets/hamster/hamster_0.png) Smart Spend

An expense tracker where you type what you spent in plain language, and an AI
turns it into a structured entry. Your expenses are reviewed by Pfennig Fuchser,
a grumpy retired hamster accountant whose mood reflects your recent spending.

University project for the module "Projekt Web-Entwicklung" (FHDW, 26Q4).

| Dashboard | Expense detail | Month comparison |
|---|---|---|
| ![Dashboard](docs/media/app-screenshots/main_screen.png) | ![Detail](docs/media/app-screenshots/classification/p2.png) | ![Month comparison](docs/media/app-screenshots/analysis/MoM_perCat.png) |

For graders: the project documentation (German) is
[`docs/documentation.md`](docs/documentation.md).

## 1. Idea

Most budgeting apps make you pick from nested category menus. Smart Spend takes
a minimal approach: you type "Paid 15 euros for cinema tickets today", and the
AI model gpt-6-luna extracts amount, title, category and subcategory. You review
the result before saving.

## 2. Features

- **Natural-language entry:** free text in, structured expense out, always
  reviewed before saving. Manual entry works without the AI.
- **Pfennig Fuchser:** each expense gets a verdict from -2 to +2 and a comment.
  His mood (five pixel-art states) follows your newest 10 verdicts.
- **Analytics:** spending by category, the last six months, and a month-by-month
  comparison with per-category changes.
- **Expense details:** tap any expense to see its full comment and the hamster
  matching its verdict.
- **Private accounts:** registration and login with JWT; each user sees only
  their own data.

## 3. Requirements (MoSCoW)

- **Must:** Flutter web client (entry form, dashboard, history), Dart backend
  with a REST API defined in OpenAPI, persistent database, aggregated data.
- **Should:** AI classification (free text to JSON), AI engineering journal.
- **Could:** automated tests and static analysis, Docker, Pfennig Fuchser.

## 4. Tech stack

| Part | Technology |
|---|---|
| Client | Flutter Web, state management with `provider` |
| Backend | Dart, `shelf` + `shelf_router`, port 8082 |
| API contract | OpenAPI 3.0 (`api.yaml`), generated Dart client in `openapi/` |
| Database | PostgreSQL 16 via Docker Compose, versioned SQL migrations |
| AI | gpt-6-luna for classification, verdict and comment |
| Quality | GitHub Actions (analyze + tests), SonarQube Cloud |

## 5. Getting started

### Prerequisites

- Flutter SDK 3.47.7 (includes Dart) and Chrome
- Docker (Docker Desktop, OrbStack or similar)

### Setup

1. Copy `.env.example` to `.env` and fill in at least `POSTGRES_PASSWORD` and
   `JWT_SECRET` (32 bytes or more, e.g. `openssl rand -base64 48`).
2. For AI features, provide an API key: either `server_app/secrets.json` or the
   environment variable `OPENAI_API_KEY`. Without a key, manual entry still works.
3. Start the database:
   ```bash
   docker compose up -d --wait
   ```
4. Load the demo users (optional, see below):
   ```bash
   cd server_app && dart run bin/seed.dart
   ```

### Run the app

Start the backend, then the client in a second terminal:

```bash
cd server_app && dart run bin/server.dart
cd flutter_application && flutter run -d chrome --web-port=5000
```

The server applies database migrations on startup. Log in as `alice` or `bob`,
or create your own account.

### Demo data

Two fictional users with fixed verdicts and comments, so the demo doesn't
depend on the AI:

| User | Password | Pfennig's mood |
|---|---|---|
| `alice` | `alice-demo-2026` | proud |
| `bob` | `bob-demo-2026` | despairing |

The seed replaces only alice and bob. To keep demo data fully separate from
your own, use a second database:

```bash
docker compose exec db createdb -U smart_spend smart_spend_demo   # once
cd server_app && dart run bin/seed.dart --database smart_spend_demo
POSTGRES_DB=smart_spend_demo dart run bin/server.dart
```

The month comparison shows the month of the recent rows against the month
before; seeding before the 27th of a month shifts both months back by one.

### Troubleshooting

- **Port 5000 in use (macOS):** the AirPlay Receiver uses it. Turn it off under
  System Settings → General → AirDrop & Handoff, or use `--web-port=5050`.
- **Port 8082 in use:** an old backend is still running.
  `lsof -tiTCP:8082 -sTCP:LISTEN | xargs kill`

## 6. Tests

```bash
cd server_app && dart analyze lib test bin && dart test      # needs the db container
cd flutter_application && flutter analyze && flutter test
```

CI runs both on every push and pull request, followed by a SonarQube Cloud scan.

## 7. Project structure

```
api.yaml               OpenAPI contract (single source of truth)
openapi/               generated Dart client, do not edit by hand
server_app/            backend: handlers, DB layer, migrations, AI service, seed
flutter_application/   web client
docs/                  documentation, AI engineering journal, screenshots
docs/archive/          development plan and AI logs (working notes)
```

After changing `api.yaml`, regenerate the client:

```bash
java -jar tools/openapi-generator-cli-7.12.0.jar generate -g dart -i api.yaml -o openapi
```

## 8. Documentation

- [`docs/documentation.md`](docs/documentation.md): project documentation
  (Ausarbeitung, German), with details on
  [authentication](docs/details/auth.md),
  [Pfennig Fuchser](docs/details/pfennig-fuchser.md) and the
  [phase history](docs/details/phases.md)
- [`docs/ai_engineering_journal.md`](docs/ai_engineering_journal.md): my
  reflections on working with AI
- [`CLAUDE.md`](CLAUDE.md): instructions for the coding agent
- `docs/archive/`: working notes from development (step briefs, AI logs per
  pull request); not part of the submission