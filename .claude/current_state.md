# Current State — Claude Context & Handoff

> What a new session needs to resume: branches, current step, next steps,
> open points, last verification. Imported by `CLAUDE.md` (rule 12).
> Decisions per step: briefs in `docs/development-plan.md`. What was done and
> why: `docs/ai_logs.md` (Entries 1–12; Entry 13 for Step 9 pending). Julian's reflections:
> `docs/ai_engineering_journal.md` (9 entries, never edited by Claude).

## Done so far

Phases 1–4 (API contract, backend CRUD, Flutter CRUD UI, AI classification),
analytics, dynamic categories, AI subcategories, KI-Kommentar: AI log
Entries 1–9. Phase 0 infrastructure (Steps 1–6: test port, Docker Compose +
PostgreSQL, SQLite → PostgreSQL, SonarQube Cloud + GitHub Actions, in-process
server tests): Entry 10. Step 7 login backend: Entry 11, merged as PR #17.
Step 8 login UI: Entry 12, merged as PR #19.

## Branches

- `main` at `2b44749` (PR #20, state after Step 8), protected: required
  checks Backend, Frontend, SonarQube Cloud scan; no reviews; Julian can
  bypass (`enforce_admins: false`). Demo fallback: tag `pre-login` on
  `715d9e0`; see open point 8. Remote branches `feature/login-ui` and
  `chore/state-after-login-ui` are merged but still on GitHub.
- `feature/hamster-mood` from `2b44749`: Step 9, local only, not pushed.

## Current step

Step 9 – Hamster mood PoC (brief in `docs/development-plan.md`).
Checkpoints 1–2 done, commits `9d8ff20..1cdb065`: brief, `api.yaml`
`verdict`, client regenerated (`099a189`, Julian), PUT semantics in the
contract (`917ef93`), migration 003 + handlers + Pfennig Fuchser persona
and prompt + parsing + server tests (`1cdb065`). Julian has not yet
reviewed checkpoint 2.

Next: checkpoint 3 — `lib/models/mood.dart`, `mood` and
`latestVerdictComment` getters, create form takes the verdict from the
last parse, edit form sends `existing.verdict` back; provider tests incl.
"editing an expense keeps its verdict". Then 4 (avatar, theme, placement;
blocked on images) and 5 (docs, AI log Entry 13).

## Next steps (in order, presentation on 1 December)

1. Finish Step 9. Then seed script with demo data (users `alice`/`bob` plus
   expenses; fixed verdicts so alice is proud and bob is despairing).
2. `docs/documentation.md` (German): architecture diagram, screenshots,
   Fazit, Docker/PostgreSQL setup, auth design. Then README.
3. In parallel, docs-only agent: encoding fix (open point 3) and README
   rewrite (open point 2).

Future work: `docs/development-plan.md`, "Priority order after Phase 0".

## Open points

1. Follow-up from Step 6: `/classify` and `/chat` tests with a fake
   `HttpClient`.
2. `README.md` is a copy of `CLAUDE.md`; rewrite as a project README
   (docs-only agent, don't touch it otherwise).
3. SonarQube reports invalid UTF-8 in `docs/documentation.md` (line 16) and
   `docs/ai_logs.md` (line 45).
4. Step 9 open items: (a) regenerate `openapi/` after `917ef93` (doc
   comment only, no code change); (b) `flutter_application/assets/hamster/`
   untracked with only `hamster_0.png` (2048 px, anti-aliased): checkpoint 4
   needs all five, then measure grid, nearest-neighbour downscale, corner
   flood fill, show Julian before committing; (c) one uncommitted line in
   `docs/classification_log.jsonl` (Julian decides); (d) new prompt not yet
   tried against gpt-6-luna.
5. Local dev DB: if it was still at schema 1, the next server start applies
   migration 002 and wipes its expenses/categories; register a user again
   afterwards. Julian's local `.env` has a random `JWT_SECRET`.
6. Dependabot `pub` PRs fail `flutter pub get --enforce-lockfile` in CI
   (Dependabot resolves `test_api 0.7.14`, Flutter 3.47.7 pins `0.7.12`).
   Semver-major `pub` updates are ignored until after the course; fix by
   regenerating the lockfile on the Dependabot branch with Flutter 3.47.7.
7. CORS still sends `Access-Control-Allow-Origin: *`
   (`server_app/lib/server.dart:43`, asserted in `test/auth_test.dart:255/262`);
   the plan requires the web app's origin only. Phase 4.
8. **`pre-login` fallback needs its own empty database.** The dev DB
   `smart_spend` is at schema 2 after migration 002; the `pre-login` code
   (`715d9e0`) expects schema 1, so run it against a separate empty DB
   (e.g. `POSTGRES_DB=smart_spend_prelogin`).
9. Follow-ups from Step 8 (Entry 12, open questions): `main.dart` coverage
   29 % (no widget tests for the expense form and tiles); `_classify` handles
   401 outside `ExpenseProvider`.
10. The shelf server is not in Compose (needs `DB_HOST=db` and `migrations/`
   in the image).
11. Deferred decision: category dedup is trim + case-insensitive only;
    synonyms rely on the AI prompt and user review.

## Last verification run

Step 9 checkpoint 2 (2026-11-28, `1cdb065`): `dart analyze lib test bin`
clean, `dart test` 135/135. Flutter unchanged since the regeneration:
`flutter analyze` clean, `flutter test` 48/48.

Step 8 merge (2026-11-26): PR #19 merged as `1ebf5af`; all PR checks green,
SonarQube Cloud quality gate OK (new coverage 89.3 %, 0 % duplication); CI
run `45856838247` on `main` green (all three jobs). Julian: Chrome end-to-end
done. Locally before the merge: `flutter analyze` clean, `flutter test` 48/48,
`--enforce-lockfile` exit 0, `dart test` 111/111. Details: Entry 12.
