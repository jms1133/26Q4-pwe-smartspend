# Development Plan – Smart Spend

Expense tracker for the module "Projekt Web-Entwicklung": Flutter client (web, later Android), Dart `shelf` backend, `api.yaml` as the OpenAPI contract, and AI classification with gpt-6-luna.

**Already done:** CRUD backend with SQLite, Flutter CRUD UI with Provider, `/classify` AI endpoint, UTF-8 fix, Analytics dashboard (pie and bar charts), dynamic categories, AI subcategories, KI-Kommentar. See `.claude/current_state.md` and `docs/ai_logs.md` (entries 1–9).

## Goals

- Private user accounts: each user sees only their own expenses.
- Same data on web and Android, synced through the server.
- New web interface with its own identity and personality.
- Verifiable software security (professor's requirement).
- Containerized backend and database (Docker).

## Architecture

- **Clients:** Flutter Web and Flutter Android. Both use the generated OpenAPI client from `/openapi` and talk only to the shelf server, never to the database directly.
- **Backend:** Existing Dart `shelf` / `shelf_router` server. Login, tokens and per-user data are implemented here.
- **Database:** Migrate from SQLite to PostgreSQL, running in Docker. The server is the only component with database credentials.
- **Mobile offline cache:** Small local SQLite database on Android (`sqflite` or `drift`) that syncs with the server when online.
- **Containers:** Docker Compose with PostgreSQL and the shelf server. Flutter itself is not containerized. Code analysis runs in SonarQube Cloud from CI, not in Compose.
- **Contract first:** Every API change goes into `api.yaml` first, then the client is regenerated. `/openapi` is never edited by hand.

## Features (in dependency order)

1. **Infrastructure:** Docker Compose, PostgreSQL migration, configurable ports.
2. **Login system:** `users` table, password hashing, register/login endpoints, JWT tokens, auth middleware, `user_id` foreign key on `expenses` and categories.
3. **Login UI:** Login and register screens, token handling in the client, logout.
4. **Web interface redesign:** visual identity, theme, layout.
5. **Configurable server URL:** replace the hardcoded `http://localhost:8082` via `--dart-define`, so Android can reach the server.
6. **Android build:** run the app on emulator and real device.
7. **Sync and offline mode:** Android saves locally first and syncs with the server when online; web reads directly from the server.
8. **Budgets with alerts:** monthly budget per category, warning at 80 %.
9. **Export:** CSV and PDF of the user's expenses.
10. **Optional:** analytics drill-down by subcategory.

## Could-have: Pfennig Fuchser personality

The app gets a consistent character: Pfennig Fuchser, a grumpy but lovable retired hamster accountant (first drafted as a "grumpy uncle"). He gives genuinely useful tips, but with a grumpy touch, and he grudgingly approves of good decisions.

Step 9 (PoC) implemented the persona, the per-expense verdict, a mood from the last 10 verdicts with five image states, and a mood palette without red. Still open from this section: the 0–100 score from budgets and savings target, the savings target, care mechanics (streaks, XP, sleepy/dusty), Rive animation.

- **One persona everywhere:** the persona lives in a single prompt constant in `ai_service.dart`, so the KI-Kommentar and any future AI texts (tips, budget warnings) share the same voice. Keep the existing rule: grumpy, never insulting, same language as the user.
- **Financial mood score:** a score from 0 to 100 based on good practices, for example staying within budgets, progress toward a savings target, and month-over-month change. Implemented as a Provider getter with an injectable `now`, like the analytics getters, so it is easy to unit test.
- **Adaptive look:** the app's color shifts from red to green with the score (for example `ColorScheme.fromSeed` with an interpolated seed color and an animated theme transition).
- **Pfennig Fuchser as a Tamagotchi-like companion:** an original animated character (own design, without the Tamagotchi name or look) that reacts to the mood score, from proud and cheerful at green to dramatically despairing at red. A mood label and a speech bubble with the latest KI-Kommentar always accompany it, so the state is not communicated by color alone (accessibility). Care mechanics: logging expenses regularly "feeds" him; streaks and staying within budget earn XP and level-ups; neglect makes him sleepy and dusty rather than punishing the user. The score-to-state mapping is a pure function, easy to unit test. Animation via a Rive state machine with the score as input, or Lottie / simple image assets as a fallback.
- **Savings target:** new setting per user, stored on the server (requires an `api.yaml` change).
- **Dependencies:** web redesign (Phase 1), login (per-user targets) and budgets (Phase 3).

## Future idea (out of scope for the course): Premium personalities

- A premium version offers more personalities to choose from, including a more aggressive one with dark humour.
- **Prepare it cheaply now:** build Pfennig Fuchser as one entry in a persona list (done in Step 9: `Persona` class and `personas` list in `ai_service.dart`) (for example a `Persona` enum or map of prompt texts) instead of hardcoding it, so adding personalities later is just new data.
- **Guardrails for edgier personas:** explicit opt-in, clear labeling, and hard limits in the prompt (no jokes about protected traits, health, or real financial distress).

## Security

**Authentication**

- Passwords hashed with bcrypt or Argon2, never stored in plain text.
- Short-lived JWT tokens (for example `dart_jsonwebtoken`); signing secret in an environment variable.
- shelf auth middleware checks the token before every protected handler.
- Rate limiting on the login endpoint against brute force.

**Data isolation**

- Every query filters by `user_id`, taken from the verified token, never from the request body or URL.
- Requests for another user's expense return 404, not 403.
- Optional second layer: Row Level Security in PostgreSQL.

**Input and data**

- Parameterized SQL queries only.
- Input validation in the handlers (positive amounts, length limits), with the same constraints documented in `api.yaml`.
- Length limit on text sent to `/classify`; AI output stays defensively parsed by `parseExpenseJson`.

**Transport and configuration**

- HTTPS in deployment; Android blocks plain HTTP by default, allow it only for local development.
- CORS restricted to the web app's origin.
- Secrets (`secrets.json`, JWT secret, DB password) never in Git; passed to Docker via environment variables.

**Client**

- Android: token in `flutter_secure_storage`.
- Web: short-lived token in browser storage; document the trade-off.

**Verification**

- SonarQube Cloud (Dart is not in the free Community Build, see Step 4) plus `dart analyze` / `flutter analyze` with strict lints.
- Dependabot for vulnerable or outdated packages.
- Isolation tests: user A cannot read, edit or delete user B's expenses.

## Quality and CI

- Tests for every new handler and Provider before a feature counts as done.
- GitHub Actions on every push: `dart analyze`, `dart test`, `flutter analyze`, `flutter test`, SonarQube.
- Claude records a factual AI log entry per feature in `docs/ai_logs.md`; Julian writes `docs/ai_engineering_journal.md` himself. `documentation.md` update committed with each feature.

## Step brief template

Every step gets a brief in this format, filled in under its phase below
once the plan is approved.

```
**Step N – <name>** · branch `<phase>/<name>` from `main`
Goal: …
Agreed decisions: 1. … 2. …
Out of scope: …
Done:
1. `dart analyze lib test` clean, `dart test` all green (show output)
2. …
3. (Julian) end-to-end check in the Flutter app
4. AI log entry appended; docs updated
```

## Work order and agents

Parallel Claude Code sessions, each in its own git worktree and branch (`claude --worktree <name>`).

**Phase 0 – one session, sequential (comes before all other phases):**

- Docker Compose with PostgreSQL.
- Migrate the DB layer from SQLite to PostgreSQL.
- Make the test server port configurable (`server_test.dart` currently uses fixed port 8082, which would collide between agents).
- Basic GitHub Actions pipeline.

**Steps 4 + 5 – SonarQube Cloud and GitHub Actions** · branch `phase0/sonarqube` from `main`, one PR with separate commits (combined because the presentation is on 1 December)
Goal: every push and pull request runs analyze and tests for both apps and a SonarQube Cloud scan that shows Dart issues and coverage.
Agreed decisions:
1. SonarQube Cloud replaces the local Community Build. Revised: the first version added a `sonarqube:26.11.0.134175-community` service to Compose, but Dart analysis is not part of the Community Build (only Developer Edition and up, and SonarQube Cloud). The `sonarqube` service and its volumes are removed again; Compose runs only `db`. Repo is public, so the Cloud Free plan has no LOC limit. Organization `jms1133`, project key `jms1133_26Q4-pwe-smartspend`, Automatic Analysis off (CI-based analysis, required for coverage import).
2. (dropped) Embedded H2 database for local SonarQube; no local SonarQube any more.
3. (dropped) Local port, healthcheck and volumes; no local SonarQube any more.
4. Revised: the scanner runs only in CI via `SonarSource/sonarqube-scan-action` (runs on the runner, so it sees the Dart SDK and `.dart_tool/`). No local scanner runs; `SONAR_TOKEN` is a GitHub Actions repository secret only and is not in `.env` or `.env.example`.
5. One `sonar-project.properties` at the repo root for both apps: `sonar.organization`, project key; sources `server_app/lib`, `server_app/bin`, `server_app/migrations`, `flutter_application/lib`; tests in both `test/` folders; `openapi/**`, build output and `*.g.dart` excluded.
6. Revised: coverage via lcov without a new dependency: backend `dart test --coverage-path=coverage/lcov.info`, frontend `flutter test --coverage`; both paths in `sonar.dart.lcov.reportPaths`. `**/coverage/` and `.scannerwork/` are git-ignored.
7. Revised: no local token. The token is a personal SonarQube Cloud token stored as the repository secret `SONAR_TOKEN`.
8. Workflow `.github/workflows/ci.yml` on `push` and `pull_request`. Jobs: `backend` (Postgres 16 service container with `pg_isready` healthcheck, test credentials set in the workflow, not from secrets; `dart analyze lib test bin`, `dart test` with coverage), `frontend` (`flutter analyze`, `flutter test --coverage`), `sonar` (needs both, downloads their lcov artifacts, runs the scan with `SONAR_TOKEN`). Flutter version pinned to the local one (3.47.7), which also provides the Dart SDK for the backend.
9. The scan is skipped when `SONAR_TOKEN` is unavailable (pull requests from forks get no secrets), so those runs still show analyze/test results.
10. Follow-up after the first scan (8 MAJOR issues in `ci.yml`, rules `githubactions:S7637` and `githubactions:S8550`): every action is pinned to a full commit SHA with the release tag as a comment (`checkout` v7.0.1, `upload-artifact` v7.0.2, `download-artifact` v8.0.2, `flutter-action` v2.23.0, `sonarqube-scan-action` v8.5.1).
11. `server_app/pubspec.lock` is committed (removed from `server_app/.gitignore`); both apps are applications, so their lockfiles belong in Git. All `pub get` calls in CI use `--enforce-lockfile`.
12. Dependabot (`.github/dependabot.yml`), weekly: `github-actions` (keeps the pinned SHAs current) and `pub` for `server_app` and `flutter_application`.
13. `sonar-project.properties`: `sonar.sources`/`sonar.tests` removed (no effect under SonarQube Cloud's new analysis scope); scope controlled via `sonar.exclusions` (also `tools/**` and binary images) and `sonar.test.inclusions`.
Out of scope: fixing findings outside `ci.yml` (Phase 4), stricter lint sets, shelf server in Compose, branch protection.
Open points (next steps): server handlers show 0 % coverage because `server_test.dart` runs the server as a subprocess; next step moves the server tests in-process (pool created in the test, `buildRouter()` served on port 0). README rewrite as a separate `docs/readme` step.
Done:
1. `dart analyze` and `flutter analyze` clean locally, `dart test` and `flutter test` green locally (show output).
2. Compose starts only `db`; `.env.example` has no `SONAR_*` entries.
3. Workflow file valid; each job and step explained.
4. (Julian) branch pushed: the Actions run is green, including the scan step.
5. (Julian) SonarQube Cloud dashboard shows `.dart` files with issues and coverage.
6. Brief, AI log (Entry 10, Steps 4 and 5) and `current_state.md` updated.
7. `actionlint` clean; `dart pub get --enforce-lockfile` and `flutter pub get --enforce-lockfile` succeed locally.
8. SonarQube Cloud PR #12 shows 0 issues for S7637/S8550 (checked via the issues API).

**Step 6 – In-process server tests** · branch `phase0/inprocess-tests` from `main`
Goal: the server handlers show real coverage in SonarQube Cloud. Coverage only measures code running in the test process, and `server_test.dart` currently runs the server as a subprocess.
Agreed decisions:
1. `buildRouter`, `handleCors` and the root/echo/chat handlers move from `bin/server.dart` to `lib/server.dart`, which exposes `Handler buildHandler(Session db, AiService aiService)` (router + logging + CORS pipeline). `bin/server.dart` keeps only `main()`: read env, open the pool, serve.
2. One throwaway database per test via `TestDatabases`: `setUp` creates it, opens the pool with `openExpenseDatabase(baseConfig.withDatabase(name))` and serves `buildHandler(...)` with `shelf_io.serve` on `InternetAddress.loopbackIPv4`, port 0. `tearDown` closes the server, then the pool, then drops the database.
3. Exactly one subprocess smoke test stays, in its own file `test/server_startup_test.dart` (so the in-process `setUp` doesn't run for it): it starts `bin/server.dart` with `PORT=0` and its own database and checks that the server comes up and `GET /expenses` returns 200 (env config + migrations at startup). The rest of the process plumbing is removed from the CRUD tests.
4. The tests stay real HTTP tests through `package:http`, so routing and the CORS middleware are exercised end to end.
5. The in-process `AiService` points at a non-existent secrets path, so no test can reach the real model.
6. No existing test case or assertion changes; the 22 server tests stay, the smoke test is added on top.
Out of scope: new `/classify` and `/chat` tests with a fake `HttpClient`, README, encoding fix, seed script.
Done:
1. `dart analyze lib test bin` clean, `dart test` all green (show output).
2. `dart run bin/server.dart` still starts on 8082; `curl /expenses` returns 200.
3. Line coverage per handler file and for `lib/server.dart` from `coverage/lcov.info`, before and after.
4. (Julian) CI on the PR is green; SonarQube Cloud shows handler coverage above 0 %.
5. Brief in this plan; AI log subsection in `docs/ai_logs.md` Entry 10.

**Priority order after Phase 0 (agreed 2026-11-26, presentation on 1 December):**

1. Login system backend (feature 2). Core Must-have, comes first to keep a buffer.
2. Login UI (feature 3).
3. Hamster mood PoC (Step 9, added 2026-11-28; replaces the visual polish slot).
4. Seed script with demo data for the presentation.
5. Documentation (`docs/documentation.md`) and README.

In parallel, as a separate docs-only agent: the encoding fix (invalid UTF-8 reported by SonarQube in `docs/documentation.md` and `docs/ai_logs.md`) and the README rewrite.

Future work, after the items above and only if time allows: web interface redesign, configurable server URL and Android build, sync and offline mode, budgets with alerts, CSV/PDF export, Pfennig Fuchser beyond the Step 9 PoC (score, savings target, care mechanics), shelf server container in Docker Compose.

The phase plan below describes the original parallel split; where it conflicts with this order, this order wins.

**Step 7 – Login system backend** · branch `feature/login-backend` from `main` (`715d9e0`). `feature/login-ui` branches from it later; both PRs merge back to back, so `main` never has an app that gets 401 everywhere. Demo fallback: tag `pre-login` on `main` (Julian).
Goal: users register with a username and log in; every expense and category belongs to exactly one user, and no user can read, change or delete another user's data.
Agreed decisions:
1. `api.yaml` first. Security scheme `bearerAuth` (HTTP bearer, JWT) applied globally; `security: []` on `/`, `/auth/register`, `/auth/login`. `POST /auth/register`: `Credentials` → 201 `User` {id, username}; 400 invalid, 409 taken, 429. `POST /auth/login`: `Credentials` → 200 `AuthToken` {token, expiresAt}; 400, 401, 429. `Credentials` = {username, password}. 401 on every protected path. `/echo` is removed from the router (never in `api.yaml`). Julian regenerates `openapi/`.
2. Migration `002_users.sql` (runs in the runner's transaction; 001 stays unchanged). Deletes all existing expenses and categories first, with a comment why (dev data only, seed script follows). `users`: `id` identity PK, `username TEXT NOT NULL`, `password_hash TEXT NOT NULL`, `created_at TIMESTAMPTZ NOT NULL DEFAULT now()`, unique index on `lower(username)`. `categories`: drop `categories_name_lower_key`; add `user_id INTEGER NOT NULL REFERENCES users ON DELETE CASCADE`, `UNIQUE (user_id, id)`, unique index `(user_id, lower(name))`. `expenses`: `category TEXT` is replaced by `category_id INTEGER NOT NULL`; add `user_id INTEGER NOT NULL REFERENCES users ON DELETE CASCADE`, composite FK `(user_id, category_id) REFERENCES categories (user_id, id)` (an expense can't point to another user's category), index `(user_id, timestamp DESC)`. Handlers return the category name via a JOIN; the `Expense` schema in `api.yaml` is unchanged.
3. Per-user categories. The 9 seed names become a Dart constant in `lib/`. `POST /auth/register` runs `INSERT INTO users … RETURNING id` and the seed copy into `categories` in one `runTx`. Find-or-create uses `ON CONFLICT (user_id, (lower(name)))`, the exact expression of the new index. The `/classify` prompt lists only the current user's categories.
4. Username: trimmed and lowercased first, then validated against `^[a-z0-9._-]{3,32}$`; stored and compared lowercase. No email (no verification or reset in scope, so it would only store personal data).
5. Passwords: package `bcrypt` 1.2.0. `hashpw`/`checkpw` run inside `Isolate.run`, because the package is synchronous and would block the single server isolate for every request. Cost from `BCRYPT_COST` (default 12, tests 4). Password length 8–72, checked as `utf8.encode(password).length` (bcrypt ignores bytes after 72). Unknown username: `checkpw` against a dummy hash computed once at startup with the same cost, then the same 401 as a wrong password, so response time doesn't reveal which accounts exist.
6. JWT: package `dart_jsonwebtoken` 3.4.1, HS256, claims `sub` (user id), `iat`, `exp`, valid 1 hour. Before verifying, the header must have `alg == "HS256"` and `typ == "JWT"`; everything else, including `none`, is rejected. `JWT.verify(SecretKey)` runs with `checkExpiresIn: false`; `TokenService` compares `exp` against an injected `DateTime Function() now` (same pattern as the analytics getters' `now`), not `package:clock`, which works through zones that shelf_io may not pass to request handlers. The rate limiter uses the same `now`. `JWT_SECRET` from env or `.env` via `AuthConfig.fromEnvironment` (same pattern as `DbConfig`); the server doesn't start if it is missing or shorter than 32 bytes. `.env.example` gets a placeholder, `ci.yml` a test-only value in the job `env` (not a secret); the test setup and `server_startup_test.dart` set it themselves.
7. Middleware order in `buildHandler`: logging → CORS → auth → router. CORS sits outside auth, so preflights are answered without a token and 401 responses carry the CORS headers. `Access-Control-Allow-Headers` in `_corsHeaders` must contain `Authorization`; checked on 2026-11-26: it already does (`Origin, Content-Type, Authorization`), so only a test is added. Auth lets `OPTIONS`, `/` and `/auth/*` through; everything else needs `Authorization: Bearer <jwt>`, otherwise 401 with `WWW-Authenticate: Bearer`. Valid token → `request.change(context: {'userId': id})`.
8. Data isolation: every expense and category query has `WHERE user_id = @userId` from `request.context`, never from body or URL. Another user's expense → 404, same as an unknown id.
9. Error responses: unknown user and wrong password give an identical 401. A taken username gives 409, which reveals the account exists; documented trade-off, reduced by the register rate limit.
10. Rate limits, in memory, injected clock, client IP from `request.context['shelf.io.connection_info']`. Login: 5 failures per (IP, username) in 15 minutes → 429; a successful login resets the counter. Register: 10 attempts per IP per hour → 429. 429 sends `Retry-After` in seconds. Expired entries are pruned on every check, so the map can't grow without limit. Limits are constructor parameters, so tests use small values. Known limitation (documented): the per-(IP, username) key doesn't stop password spraying, i.e. one password tried against many usernames from one IP.
11. Tests, in-process like Step 6: `auth_test.dart` (register, login, middleware, JWT, CORS, rate limits), `isolation_test.dart` (two users), unit tests for `TokenService` and the rate limiter. Existing server tests get a `setUp` helper that registers `alice` and sends her token; assertions change only where the schema requires it. Fictional usernames only (`alice`, `bob`) in tests, curl sessions and docs.
Out of scope: Login UI, refresh tokens, password reset, PostgreSQL row-level security, shelf server container, `/classify` and `/chat` tests with a fake HTTP client.
Done:
1. `dart analyze lib test bin` clean, `dart test` all green (show output).
2. `api.yaml` updated. (Julian) client regenerated; afterwards `flutter analyze` and `flutter test` still clean.
3. Isolation tests pass for read, update and delete in both directions, plus the composite category FK (list test names).
4. Test names for: the dummy-hash path; each rejected JWT variant (other algorithm, `none`, wrong secret, altered payload, expired); the preflight asserting `Access-Control-Allow-Headers` contains `Authorization`; CORS headers on a 401; login rate limit (429 + `Retry-After` + reset on success); register rate limit.
5. `curl` session with `alice`: register → login → `GET /expenses` with token 200, without token 401, `OPTIONS` without token 200.
6. (Julian) CI green. `JWT_SECRET` in `.env.example` (placeholder) and `ci.yml` (test value); no real secret committed.
7. Brief in this plan; AI log Entry 11; auth section in `docs/documentation.md` incl. the 409 trade-off and password spraying as known limitations.

**Step 8 – Login UI** · branch `feature/login-ui` from `main` (`dc20c59`). Backend unchanged; no `api.yaml` change, no client regeneration.
Goal: users register and log in in the Flutter app, every request after that carries the token, an expired or invalid token leads back to the login screen, and the app on `main` works again.
Agreed decisions:
1. `AuthProvider` (ChangeNotifier) in `lib/providers/auth_provider.dart`. State: `token`, `expiresAt`, `username`, `isBusy`, `isRestoring`, `error`. `isAuthenticated` = token present and `expiresAt` after an injected `DateTime Function() now` (same pattern as the analytics getters). Methods `restore`, `login`, `register`, `logout`. `notifyListeners()` after every state change; the gate rebuilds only through it.
2. One shared `ApiClient` with `HttpBearerAuth()..accessToken = () => auth.token ?? ''`. The generated client calls the getter on every request and skips the header for an empty string, so `ExpenseProvider` and `_classify` send the current token without further changes.
3. Token storage: package `shared_preferences` (browser `localStorage` on web) behind a `TokenStore` interface (`read`, `write`, `clear`). It stores `token` and `expiresAt`; `logout()` clears both. Tests use an in-memory `TokenStore`. `restore()` at app start drops an expired token. Documented trade-off: any XSS can read `localStorage`; the 1-hour token validity limits the damage. Android can later swap in `flutter_secure_storage` behind the same interface.
4. Register logs in automatically: `register()` then `login()` with the same credentials. If register succeeds but the following login fails, the screen shows "Account created, please log in" and switches to login mode.
5. `AuthGate` as `MaterialApp.home`: a loading indicator while `isRestoring` (so the login screen doesn't flash on reload), `LoginScreen` when logged out, `DashboardScreen` when logged in. `main.dart` no longer calls `loadExpenses()`/`loadCategories()` at provider creation (that request would have no token); the dashboard loads in `initState`. On logout `ExpenseProvider.clear()` empties expenses, categories and error.
6. Stale responses: `ExpenseProvider` has a session counter, incremented in `clear()`. Every request captures the counter before `await`; if it changed when the response arrives, the response is dropped (no state change, no notify). A request started as alice can't fill the lists after bob logs in.
7. 401 on a protected request: `ExpenseProvider` takes an `onUnauthorized` callback; any `ApiException` with code 401 calls it, and it calls `auth.logout(reason: sessionExpired)`. `_classify` does the same. The gate shows the login screen with "Session expired, please log in again." `logout()` is idempotent: several parallel 401s produce one state change, one notify and one message. A 401 from `login()` itself shows "Invalid username or password.", never "Session expired".
8. Error messages: login and register call `loginWithHttpInfo`/`registerWithHttpInfo`, because only the raw response carries `Retry-After`. 429 → "Too many attempts. Try again in N min." (rounded up from `Retry-After` seconds); 401 → "Invalid username or password."; 409 → "Username is already taken."; 400 → the server's message.
9. Network errors: the generated client rethrows socket/HTTP-client errors as `ApiException(400)` with an `innerException`. Every error mapping checks `innerException != null` first and shows "Server not reachable", not the raw message or a 400 text. Applies to `AuthProvider` and `ExpenseProvider`.
10. `LoginScreen`: one screen with a login/register toggle; register mode adds "Confirm password". Client-side checks mirror the server for usability only: username trimmed and lowercased, `^[a-z0-9._-]{3,32}$`; password 8–72 bytes as `utf8.encode(password).length`. The dashboard AppBar shows the username and a logout button.
11. Tests: `auth_provider_test.dart` with a fake `DefaultApi` and the in-memory `TokenStore` (login success stores token + expiresAt; wrong password; 429 message with `Retry-After`; register then login; register OK + login fails → "Account created"; 409; network error → "Server not reachable"; logout clears store and state; parallel logouts → one notify; `restore` keeps a valid and drops an expired token; the bearer getter returns the current token). `ExpenseProvider`: 401 calls `onUnauthorized`; `clear()` empties state; stale response after `clear()` is dropped; network error → "Server not reachable". Widget tests: gate shows the loading state during restore, login when logged out, dashboard when logged in; form validation; successful login switches to the dashboard. Fictional usernames only (`alice`, `bob`).
Out of scope: refresh tokens, configurable server URL and Android, CORS restricted to the web origin (Phase 4), seed script, redesign, backend changes.
Done:
1. `flutter analyze` clean, `flutter test` all green (show output).
2. Test names for: login success and failure, 429 with `Retry-After`, 409, register-then-login-fails, network error, logout clearing data, idempotent logout, expired token on restore, 401 leading back to login, stale response dropped, gate loading/login/dashboard.
3. `dart analyze lib test bin` and `dart test` in `server_app` still green (backend unchanged).
4. (Julian) End-to-end in Chrome: register `alice` → add an expense → reload (still logged in, no login flash) → logout → register `bob` → empty list. Edit the token in DevTools → Application → Local Storage, trigger a request → back to login with the session-expired message.
5. (Julian) CI on the PR green, including the SonarQube Cloud quality gate.
6. Brief in this plan; AI log Entry 12; client side of the auth section in `docs/documentation.md` (§3.5) incl. the `localStorage` trade-off; `current_state.md` updated.

**Step 9 – Hamster mood PoC** · branch `feature/hamster-mood` from `main` (`2b44749`). Comes before the seed script; replaces the "visual polish" slot. Timebox: one session.
Goal: the app gets a character, Pfennig Fuchser, a grumpy but lovable hamster accountant, obsessed with saving, not greedy. Every AI-classified expense gets a verdict, the current user's recent verdicts give a mood, and the dashboard shows Pfennig Fuchser in that mood.
Agreed decisions:
1. Contract first. `ExpenseInput` gets an optional `verdict` (`integer`, `minimum: -2`, `maximum: 2`; -2 wasteful … +2 sensible, absent = not classified); `Expense` inherits it via `allOf`, and `/classify` already returns `ExpenseInput`, so no new endpoint. Stop after the `api.yaml` commit until Julian has regenerated `openapi/`.
2. Migration `003_expense_verdict.sql`: `ALTER TABLE expenses ADD COLUMN verdict SMALLINT CHECK (verdict BETWEEN -2 AND 2)`, nullable, no data deleted. 001 and 002 stay unchanged.
3. Handlers: `verdict` in `_expenseColumns`, `_rowToExpense`, INSERT and UPDATE. Create and update reject a verdict outside -2..2 with 400; the CHECK is only the backstop, so a bad value never becomes a 500. PUT stays a full replace; the client sends the verdict along. The classification log records `parsed_verdict`.
4. Persona: a `Persona` class (`id`, `name`, `voice`) and a `const personas` list in `ai_service.dart` with Pfennig Fuchser as its only entry, `defaultPersona` pointing to it. Voice: retired accountant, counts everything twice, secretly soft-hearted, never says "good job" directly, grumpy but never insulting, same language as the user. The `description` rule uses the persona voice instead of the "witty financial advisor"; the verdict rule rates the spending decision with respect to saving, never the person. Few-shot examples: at least one per verdict level (-2, -1, 0, +1, +2), German and English mixed, each comment matching its verdict (Entry 9: examples dominate). The verdict comes from the same `/classify` call, no extra request. The prompt builder becomes `@visibleForTesting`. After the live test against gpt-6-luna (2026-11-28, six texts × 2), one line after the examples: "The examples show tone only; never reuse their wording, write a fresh comment every time." (the first run copied „zweimal gezählt" and „…, fast ohne").
5. Defensive parsing: an `int` in -2..2 is kept; a `double` without fractional part (`1.0`) becomes that int; anything else (missing, `null`, string, fraction, bool, out of range) becomes null, never an exception.
6. Client form: on create, the verdict comes from the last parse, null if nothing was parsed (manual entry). On edit, the form passes `existing.verdict` into the `ExpenseInput` it sends, because PUT is a full replacement and a missing verdict clears it (stated in the `api.yaml` description, added 2026-11-28 during checkpoint 2); parsing again in the edit form replaces it. Test: "editing an expense keeps its verdict" (checkpoint 3). Known limitation (documented like the comment): editing amount or category after parsing does not update the verdict.
7. Mood: `lib/models/mood.dart`, `enum Mood { despairing, grumpy, neutral, content, proud }` and the pure function `Mood moodFromVerdicts(List<int> verdicts)` over the newest ≤ 10 non-null verdicts. Empty → neutral. Average `a`, compared in integers (`5·sum` against `n`, no float boundary errors): `a ≤ -1.2` despairing; `-1.2 < a < -0.4` grumpy; `-0.4 ≤ a ≤ 0.4` neutral; `0.4 < a < 1.2` content; `a ≥ 1.2` proud.
8. Provider getters on `ExpenseProvider`: `mood` sorts by `timestamp` DESC, then `id` DESC (list order is not reliable, `addExpense` appends at the end) and takes the first 10 non-null verdicts; `latestVerdictComment` is the `description` of the newest expense with a verdict. The provider only holds the current user's data and `clear()` resets it, so the mood is per user without extra filtering.
9. Assets: `assets/hamster/hamster_{m2,m1,0,p1,p2}.png`, registered in `pubspec.yaml`. Preparation per image: measure the actual pixel block size, downscale with nearest-neighbour to the native grid (e.g. 128 px if the blocks are 16 px at 2048), then remove the white background by a contiguous flood fill from the corners only (his white fur stays) and check the edges for leftover halo pixels. Julian sees the result before it is committed; the originals stay out of the repo. Changed 2026-11-28 (checkpoint 4, all five images delivered): the widget, mapping and theme are committed first with `hamster_0.png` as placeholder for every state; the images follow in a separate commit. Originals untouched in `../hamster_originals/` (next to the repo). Each file is checked for a real alpha channel; a solid or checkerboard background is reported to Julian, not fixed (no flood fill). Nearest-neighbour downscale only, no smoothing; all five end up on the same canvas size. Mapping −2 → `m2`, −1 → `m1`, 0 → `0`, +1 → `p1`, +2 → `p2`.
10. `HamsterAvatar(mood, size)` in `lib/widgets/hamster_avatar.dart`: `FilterQuality.none`, integer upscale of the native grid, a `Semantics` label, never shown without a text label. Optional idle bobbing (`AnimationController`, ±3 px) only if time allows, disabled under `MediaQuery.disableAnimations`.
11. Placement: `MoodCard` in `lib/widgets/mood_card.dart` at the top of the dashboard above `_TotalBanner`: avatar, mood label, speech bubble with `latestVerdictComment` (a fixed line in his voice when there is none). With no expenses the dashboard shows the neutral card plus one empty-state line in his voice. The login screen shows the neutral avatar above the title. New widgets live in `lib/widgets/`, not `main.dart`, so their coverage is measurable.
12. Theme, light only: seed colour hamster orange (sampled from the PNG) via `ColorScheme.fromSeed`. Each mood has a palette seed (despairing vest brown, grumpy muted brown-orange, neutral orange, content olive, proud visor green; no red, so never "angry"); the card uses `primaryContainer`/`onPrimaryContainer` of that scheme for readable contrast, schemes cached, `AnimatedContainer` 400 ms transition. AppBar not tinted. Dark mode stays future work.
Out of scope: budgets, savings target, XP and streaks, Rive, premium personalities, dark mode, AppBar tint, seed data (next step: fixed verdicts so alice is proud and bob is despairing), `/classify` tests with a fake `HttpClient`.
Checkpoints, each followed by a stop for Julian's review: 1. `api.yaml` (stop for regeneration). 2. Migration 003, handlers, persona, prompt, parsing, server tests. 3. Mood function, getters, edit form sends the existing verdict, provider tests. 4. Assets, avatar, mood card, theme, dashboard and login placement, widget tests; blocked until all five images exist. 5. Docs.
Done:
1. `server_app`: `dart analyze lib test bin` clean, `dart test` all green (show output).
2. `flutter_application`: `flutter analyze` clean, `flutter test` all green (show output).
3. Stop after the `api.yaml` commit respected (commit hash). (Julian) client regenerated.
4. Test names for: verdict parsing (valid -2..2, `1.0`, missing, out of range 3/-3, wrong type string/fraction/bool); migration 003 (column nullable, CHECK rejects 3); handlers (round-trip, 400 for 3 and wrong type, PUT with the verdict keeps it, PUT without it clears it); edit form ("editing an expense keeps its verdict"); prompt (persona and one example per level); mood (empty → neutral, all five states, every boundary ±0.4/±1.2 exactly and just beyond, only the newest 10, nulls ignored); getters (timestamp order, not list order; after `clear()` and loading bob's data the mood is bob's); widgets (avatar shows the right asset and label per state, dashboard mood card and empty-state line, login avatar).
5. (Julian) End-to-end in Chrome: classify a sensible and a wasteful expense, watch the mood change.
6. (Julian) CI green including the SonarQube quality gate (new coverage ≥ 80 %).
7. Brief in this plan; could-have section renamed from "Grumpy Uncle" to Pfennig Fuchser; AI log Entry 13; character-design section in `docs/documentation.md` (traits, why a calculator instead of a coin, why the mood scale avoids anger, the edit limitation).

**Step 10 – Seed script with demo data** · branch `feature/seed-demo` from `main` (`339fcf6`). Brief approved 2026-11-28.
Goal: one command fills a database with the demo users `alice` (Pfennig Fuchser proud) and `bob` (Pfennig Fuchser despairing), so the presentation never depends on the LLM.
Agreed decisions:
1. Shared user creation: the `INSERT INTO users … RETURNING id` and the copy of the 9 default categories move from `registerHandler` into `createUserWithDefaults(Session tx, String username, String passwordHash)` in `lib/auth/user_store.dart`. The register handler and the seed both call it, so a seeded user is built exactly like a registered one. Register behaviour unchanged, including the 409. The existing register tests must pass unchanged; if one needs editing, stop and report.
2. Same bcrypt setup: passwords hashed with `PasswordHasher.hash`, cost from `AuthConfig.fromEnvironment` (`BCRYPT_COST`, default 12, same validation). The script therefore also needs `JWT_SECRET` in `.env`, like the server.
3. Default passwords (fictional, public on purpose): `alice` / `alice-demo-2026`, `bob` / `bob-demo-2026`. Overridable via `SEED_ALICE_PASSWORD` / `SEED_BOB_PASSWORD` (env or repo-root `.env`) or the flags `--alice-password` / `--bob-password` (flag wins). Overrides are checked against the same 8–72 byte rule as registration. Documented trade-off: anyone who knows the defaults can log in as alice or bob; acceptable for the local dev DB only. The live demo DB must be seeded with non-public passwords (see the live-demo brief, decision 8).
4. Data in `server_app/seed/demo_data.json`: per user 15 expenses, newest first, with `title`, `category` (one of the 9 defaults), `subcategory`, `amount`, `verdict`, `description` (Pfennig Fuchser's comment), `daysAgo`, `time` (`HH:MM`). The script and the Flutter mood test read the same file. Timestamp = local date `daysAgo` days before today at `time`; `daysAgo` 1–26, so the data always covers the last 3–4 weeks and never lies in the future.
5. Verdicts. alice improved: older 5 `-1, 0, -2, 1, 0`, newest 10 `2, 2, 1, 2, 2, 1, 2, 2, 1, 2` (average 1.7, proud). bob fell apart: older 5 `1, 2, 0, 1, -1`, newest 10 `-2, -2, -1, -2, -2, -1, -2, -2, -2, -1` (average -1.7, despairing). The newest expense of each user has ±2, so the speech bubble matches the mood.
6. Language: German. `demo_data.json` is app content and uses real umlauts (UTF-8); the ae/oe/ue convention applies to docs only. Comments in Pfennig Fuchser's voice: grumpy, never insulting, never a direct "good job"; they rate the purchase, not the person.
7. Idempotent, scoped to alice and bob: one `runTx` with `DELETE FROM users WHERE lower(username) IN ('alice', 'bob')` (`ON DELETE CASCADE` removes their categories and expenses), then `createUserWithDefaults`, then `findOrCreateCategory` per expense (returns the id; same code path as the handlers), then the expense INSERTs. Nothing else is touched; any error rolls everything back.
8. Target DB: `DbConfig.fromEnvironment` (`POSTGRES_DB`, `DB_HOST`, `DB_PORT`) plus `--database <name>` via `args` (overrides `POSTGRES_DB`). The script opens the pool with `openExpenseDatabase`, which applies the migrations like the server does at startup, so a fresh `smart_spend_demo` gets the schema. The script does not create databases. It prints the target DB and each user with its expense count.
9. Command (documented in `CLAUDE.md`): `cd server_app && dart run bin/seed.dart [--database smart_spend_demo]`. Logic in `lib/seed/demo_seed.dart` (`seedDemoData(SessionExecutor db, PasswordHasher hasher, DemoData data, Map<String, String> passwords)`); `bin/seed.dart` only reads config and calls it. Never called from CI, `bin/server.dart` or the migrations.
10. One-time removal of `demotest` by hand with psql (command shown to Julian first), before/after user count; then removed from "Temporary data" in `current_state.md`. Not part of the script.
11. Tests. `server_app/test/demo_seed_test.dart` (throwaway DB via `TestServer`, cost 4): alice and bob log in through `/auth/login` with the default passwords and with overridden ones; `GET /expenses` returns 15 each with `verdict` and `description` set and timestamps in the last 27 days; verdict order from the API equals the JSON order; a second run gives the same counts with new ids; a user `carol` and her expenses are untouched; each user has the 9 default categories; an invalid override is rejected. `flutter_application/test/demo_seed_mood_test.dart` reads `../server_app/seed/demo_data.json` and checks through `ExpenseProvider.mood`: alice proud, bob despairing, `latestVerdictComment` is the newest comment.
Out of scope: creating or dropping `smart_spend_demo` (live-demo step), Docker for the seed, any LLM call, `api.yaml` changes, mood logic on the server.
Checkpoints: 1. brief (approved). 2. code, data and tests committed locally, stop before push.
Done:
1. `server_app`: `dart analyze lib test bin` clean, `dart test` all green (show output).
2. `flutter_application`: `flutter analyze` clean, `flutter test` all green (show output).
3. Test names for: login with the seed passwords, overridden passwords, invalid override, 15 expenses per user, verdict order matches JSON, idempotent rerun, other user untouched, default categories, alice proud, bob despairing, latest comment.
4. `dart run bin/seed.dart` against the dev DB, twice: output and a psql count per user (alice 15, bob 15, no other rows changed).
5. `demotest` gone (psql before/after); removed from `current_state.md`.
6. No call of the seed in `ci.yml`, `bin/server.dart` or migrations (show the `rg` output).
7. (Julian) Log in as alice and as bob in Chrome: proud and despairing hamster, comments as expected.
8. (Julian) CI on the PR green, including the SonarQube quality gate.
9. Brief in this plan; AI log Entry 14; seed command in `CLAUDE.md`; `current_state.md` updated.

**Step 11 – Demo polish** · branch `feature/demo-polish` from `main` (`9b213bd`). Brief approved 2026-11-28.
Goal: on 1 December the demo shows a meaningful November vs October comparison for alice and bob, and every expense can be opened to read Pfennig Fuchser's full comment next to the hamster matching its verdict.
Findings (2026-11-28): the analytics screen already compares calendar months (`monthOverMonthChange`, `currentMonthTotal`, `lastMonthTotal` in `expense_provider.dart`), always for the current month against the previous one. On 1 December that is December (no data) against November, shown as "saving 100 %". Month bucketing reads `timestamp.year/month` of the parsed UTC value, not local time. The seed places all rows by `daysAgo` 1–26, so there is no older month.
Agreed decisions:
1. Month stepper on the comparison card (`‹ November 2026 ›`), default = current month. Forward stops at the current month, backward stops at the oldest month with data. It compares the selected month with the month before, using the existing getters with an anchor `DateTime(y, m)`.
2. Comparison texts: previous month total 0 → "No data for the previous month" (no percentage, no division by zero). Selected month = current month with total 0 → "No expenses yet this month" instead of "saving 100 %".
3. Per-category deltas for the selected month against the previous one, from a new getter `spendByCategoryForMonth(year, month)`.
4. The summary grid's month total and count follow the stepper's selected month, so 1 December does not open on 0,00 € / 0. Average and top category stay all-time.
5. Month bucketing in local time (`timestamp.toLocal()`) in every month getter. Test with a UTC timestamp late on 30 November that is 1 December in Berlin.
6. Seed format: the existing 15 rows per user keep `daysAgo` unchanged. New rows use `monthsBack` + `day` (1–28) + `time`. A row has either `daysAgo` or both `monthsBack` and `day`; anything else is a `FormatException`. In code a sealed `DemoPlacement` (`RelativeDays`, `CalendarDay`).
7. Reference month = local calendar month of the oldest `daysAgo` row in the whole file, relative to the seeding time. `CalendarDay` rows go into the reference month minus `monthsBack`. On 28 Nov, 30 Nov and 1 Dec all `daysAgo` rows land in November and all new rows in October. A file with `CalendarDay` rows but no `daysAgo` row is rejected. The comparison shows the month of the recent rows against the month before; seeding before the 27th of a month shifts both months back by one.
8. Story, 12 new October rows per user (27 each). alice: October 804,88 € against November 402,44 € (−50 %), verdicts mostly −2/−1 with a few 0. bob: October 429,29 € against November 1103,28 € (+157 %), verdicts mostly +1/+2, one 0 and one −1. The newest 10 verdicts and the newest comment per user stay unchanged, so the moods do not change. German, real umlauts, Pfennig Fuchser's voice, no gambling, no repeated phrasings. Julian reviews all 24 rows as a table before the commit. Review changes: alice "Musik-Familienabo" 17,99 € and "Drei Pullover" +42,00 € (135,90 €), October total unchanged; every category in the file is one of the 9 defaults and every subcategory a trimmed lowercase tag (seed test), so the Edit form's category dropdown never gets an unknown value.
9. Expense detail: tapping a tile opens a modal bottom sheet (`showModalBottomSheet`, `isScrollControlled`, scrollable, max width 600) in `lib/widgets/expense_detail_sheet.dart`: title, amount, local date and time (formatted by hand, no `intl`), category · subcategory, the avatar for the verdict with its mood label, and the full comment. Edit and Delete (tooltips `Edit`/`Delete`) move into the sheet; Delete asks for confirmation. The tile keeps only the amount, which also fixes the 375 px squeeze (live-demo decision 11).
10. `Mood moodForVerdict(int verdict)` in `mood.dart`: −2 despairing, −1 grumpy, 0 neutral, +1 content, +2 proud. No verdict → no avatar and no label. Avatar 100 px (native grid; smaller would break the pixel art).
Out of scope: `api.yaml` and handler changes (only the seed code and data change on the server), comments per category view (item 4; stretch checkpoint only after checkpoints b–d are approved), the red/green colours of the comparison card, dark mode.
Checkpoints, each followed by a stop for Julian's review: a. brief (approved). b. seed format, data and tests; table of the 24 new rows. c. analytics: stepper, texts, deltas, grid, local-time bucketing, tests. d. detail sheet, mapping, tile, tests incl. 375×667. e. docs, AI log Entry 15, state; stop before push.
Done:
1. `server_app`: `dart analyze lib test bin` clean, `dart test` all green (show output).
2. `flutter_application`: `flutter analyze` clean, `flutter test` all green (show output).
3. Test names for: seed placement with `now` = 28 Nov, 30 Nov and 1 Dec; October totals (alice Oct > Nov, bob Oct < Nov); invalid placement; newest 10 verdicts unchanged; moods unchanged; local-time bucketing (UTC 30 Nov late); stepper clamps (current month, oldest month with data); "No data for the previous month"; "No expenses yet this month"; grid follows the stepper; widget test with `now` = 1 Dec: starts on December, one tap back shows November vs October, alice −50 %, bob +157 %; `moodForVerdict` for all five levels; detail sheet (fields, avatar, no avatar without verdict, Edit opens the form, Delete after confirmation); no overflow at 375×667.
4. Table of the 24 new rows shown and approved before the commit.
5. Seed run against the dev DB: psql count per user per month.
6. (Julian) Chrome at 375×667: tile → sheet → edit/delete; stepper on November vs October for alice and bob.
7. Brief in this plan; AI log Entry 15; `current_state.md` updated; stop before push.

**Step 12 – Final documentation** · branch `docs/final-documentation` from `main` (`a0fcf19`). Brief approved 2026-12-01.
Goal: a graded Ausarbeitung that matches the code, a project README for graders, and a quickstart that works on a clean clone.
Agreed decisions:
1. `docs/documentation.md` keeps the structure idea and value, requirements, architecture, data model, API, key design decisions, testing/quality, AI usage, limitations and future work, Fazit. Main text 2200–2500 words; ≈2000 is a guideline, not a cutoff.
2. Details move to separate files and are linked: `docs/details/auth.md`, `docs/details/pfennig-fuchser.md`, `docs/details/phases.md` (phase history). No in-file appendix.
3. Real umlauts in `documentation.md` and `docs/details/`. Lost characters (U+FFFD, control bytes from – and —) restored by hand.
4. `docs/ai_logs.md`: only broken bytes fixed, no wording changes; Julian sees the diff before the commit (exception to rule 4, approved).
5. Images: `docs/media/` (Julian's screenshots and diagram PNGs) first. Architecture as Mermaid from `docs/media/diagrams/diagrams.md`; ER diagram embedded as `Diagramm-ER-Vert.png`. Headless capture with a script under `tools/` only if a needed screen is missing.
6. Journal: Julian adds `docs/ai_engineering_journal.md` himself; the README links it; "wird gesondert eingereicht" is removed from the doc.
7. Fazit: Claude drafts it from AI log Entries 1–15 together with a fact list; Julian rewrites it.
8. README: pitch, screenshots, quickstart (compose, seed, server, Flutter web), links to the documentation, journal and AI logs.
9. Quickstart verified on a clean clone in `/tmp`, own compose project and DB port, removed afterwards (`docker compose down -v`).
10. Code freeze: no code changes. Found mismatches (e.g. the form hint "Vom KI-Finanzberater") are documented as limitations.
Priority if time runs short: doc and quickstart verification, then README, then state file.
Done:
1. Fact-check list.
2. Word count before/after.
3. Encoding fixed (no U+FFFD or control bytes in `docs/`).
4. New README.
5. Quickstart verified on a clean clone.
6. State placeholders filled.
7. (Julian) Reads the final doc.

**Could-have – Live phone demo via QR** · branch `feature/live-demo` from `main`, after the seed script (needs alice and bob). Brief approved 2026-11-28, not implemented. Strict timebox: two hours.
Goal: during the presentation on 1 December, students scan a QR code and use Smart Spend on their phones through a temporary public URL.
Findings from the code (2026-11-28): the API base URL is hard-coded (`const _serverUrl = 'http://localhost:8082'`, `flutter_application/lib/main.dart:15`); behind a tunnel every client has the IP `127.0.0.1`, so the register limit (10 per IP per hour, `auth_services.dart:20`) would block the 11th student; `/classify` returns 500 when the LLM call fails (`expense_handlers.dart:319`), the form shows "AI parsing failed …" and manual entry still works; `callLuna` has no timeout (`ai_service.dart:123`); `/chat` is open to every logged-in user with no limit and unused by the app.
Agreed decisions:
1. Same origin. Client: `const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8082')`; an empty value means `Uri.base.origin`. Demo build: `flutter build web --release --dart-define=API_BASE_URL=`. Local development unchanged.
2. Server: `shelf_static`; only when `STATIC_DIR` is set, `Cascade().add(createStaticHandler(dir, defaultDocument: 'index.html')).add(apiPipeline)`. The static handler sits outside the auth middleware (otherwise `main.dart.js` gets 401); a static 404/405 falls through to the API. No `/api` prefix (no `api.yaml` change). Without `STATIC_DIR` behaviour is unchanged, including `GET /`.
3. Tunnel: Cloudflare quick tunnel, no account. Install `brew install cloudflared`. Start `cloudflared tunnel --url http://localhost:8082`, stop with Ctrl+C (the URL dies with the process). ngrok rejected: its free tier shows an interstitial page in phone browsers.
4. QR code: install `brew install qrencode`; on the day `qrencode -t ANSIUTF8 "$URL"` (terminal) or `qrencode -s 12 -o /tmp/qr.png "$URL"` (slide).
5. LLM protection: reuse `RateLimiter`; `classifyLimiter` per user id (3 per minute) plus a global cap (40 per minute). `_tooManyRequests` moves from `auth_handlers.dart` to `rate_limiter.dart` so `/classify` answers like the login limits (429, `Retry-After`, same body). LLM call wrapped in `.timeout(Duration(seconds: 15))`, which ends in the existing 500 path.
6. Verdict on LLM failure stays null; no 0 fallback (a 0 would pull the mood towards neutral; the mood already skips nulls).
7. `DEMO_MODE`: `/chat` is not registered; the server binds to `127.0.0.1` and only then reads the client IP from `CF-Connecting-IP` (on `0.0.0.0` anyone on the network could forge it); the classification log goes to `/tmp` (`CLASSIFICATION_LOG=/tmp/demo_log.jsonl`), so student input never lands in `docs/`.
8. Demo data: separate database `smart_spend_demo` (`POSTGRES_DB=smart_spend_demo`), seeded with the seed script before the demo and dropped afterwards. No `--wipe-others` flag; the dev DB is never touched. The tunnel URL is public, so the demo DB is seeded with non-public passwords (`SEED_ALICE_PASSWORD` / `SEED_BOB_PASSWORD` or the flags, Step 10 decision 3), never the documented defaults.
9. bcrypt cost stays 12 (a registration wave queues a few seconds; accepted).
10. Secrets: fresh `JWT_SECRET` in the git-ignored `.env`; the OpenAI key stays server-side; `build/web` is checked for the key prefix before the demo; nothing secret is committed.
11. Mobile layout: Julian checks dashboard, form, mood card and analytics in Chrome DevTools (iPhone SE, 375×667). Known suspects: `_ExpenseTile` trailing row (amount plus two icon buttons, about 170 px, `main.dart:228`) squeezes the title; a long comment next to the 100 px avatar makes the mood card tall. Likely fixes: smaller avatar below 400 px width, edit/delete in a popup menu.
12. Shutdown after the demo: Ctrl+C on cloudflared, stop the server, drop `smart_spend_demo`. Fallback if the tunnel fails: demo on the laptop as planned.
Effort: same origin plus tests 35 min; tunnel 10; QR 5; rate limit, timeout, demo mode, tests 35; demo DB 10; mobile check plus fixes 15; rehearsal on Julian's phone over mobile data 10. Skip order if time runs out: mobile fixes (not the check), then the demo DB step (drop by hand), then the QR code (show the URL).
Out of scope: `/api` prefix, CORS restriction (open point 7), shelf server in Compose, lower bcrypt cost, `--wipe-others`.
Done:
1. `server_app`: `dart analyze lib test bin` clean, `dart test` all green (show output).
2. `flutter_application`: `flutter analyze` clean, `flutter test` all green (show output).
3. Test names for: static file served without token; `/expenses` without token still 401 with `STATIC_DIR` set; no change without `STATIC_DIR`; 429 with `Retry-After` on the 4th `/classify` within a minute; separate limits per user; global cap; LLM timeout gives 500; `CF-Connecting-IP` used only in demo mode; `/chat` absent in demo mode.
4. Local development still works without `--dart-define` (show it).
5. (Julian) App usable over the tunnel from his phone on mobile data; 429 message after four parses within a minute.
6. No secret in `git diff` or `build/web` (show the `rg` output).
7. AI log entry appended; `current_state.md` updated.
Reduced scope (2026-12-01, demo the same day): `API_BASE_URL` dart-define, `REGISTER_MAX_PER_HOUR` env, two quick tunnels (API + `build/web`), separate demo DB; no `/classify` limit (spending cap in the provider dashboard instead).

**Phase 1 – parallel:**

- Agent A: web interface redesign (Flutter only).
- Agent B: login system backend (`api.yaml`, users table, hashing, JWT, middleware, `user_id`, isolation tests).

**Phase 2 – parallel, after Phase 1 is merged:**

- Agent C: login UI and token handling in the client.
- Agent D: CSV/PDF export (Flutter only).

**Phase 3 – parallel:**

- Agent E: configurable server URL, Android build, offline cache and sync.
- Agent F: budgets with alerts.

**Phase 4:** security hardening, SonarQube findings, final documentation and presentation prep.

**Phase 5 – Could-have, only if time allows (parallel):**

- Agent G: Pfennig Fuchser persona in the AI prompt (done in Step 9); savings target, streak and XP fields (`api.yaml` + backend).
- Agent H: mood score getter, red-to-green theme, companion character with its states, streak and XP display (Flutter only, after G's `api.yaml` change is merged).

**Agent rules**

- Each agent uses its own server port (`PORT=...`), Flutter port (`--web-port`) and database (separate DB name or `:memory:` in tests).
- Only one agent at a time changes `api.yaml`; merge it and regenerate `/openapi` before the next one builds on it.
- Avoid editing the same files in parallel; merge branches at the end of each phase. Agents do not edit `.claude/current_state.md`, `docs/ai_logs.md` or the journal; they put their log entry in their final summary, and the main session appends it after merging.
- Ignored files the agents need (`server_app/secrets.json`, `.env`) are copied into each worktree via `.worktreeinclude`.

## Context management

- `CLAUDE.md` (repo root) is short: project, stack, real folder names, rules and commands. It imports `.claude/current_state.md` so the state loads automatically.
- `.claude/current_state.md` holds operational state only: finished features with AI log numbers, branch state, next steps. Only the main session updates it.
- This plan lives in `docs/` and is read when starting a phase, not loaded automatically.