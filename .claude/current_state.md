# Current State — Claude Context & Handoff

> What a new session needs to resume: branches, current step, next steps,
> open points, last verification. Imported by `CLAUDE.md` (rule 12).
> Decisions per step: briefs in `docs/archive/development-plan.md`. What was done and
> why: `docs/archive/ai_logs.md` (Entries 1–16). Julian's reflections:
> `docs/ai_engineering_journal.md` (never edited by Claude).

## Done so far

Phases 1–4 (API contract, backend CRUD, Flutter CRUD UI, AI classification),
analytics, dynamic categories, AI subcategories, KI-Kommentar: AI log
Entries 1–9. Phase 0 infrastructure (Steps 1–6: test port, Docker Compose +
PostgreSQL, SQLite → PostgreSQL, SonarQube Cloud + GitHub Actions, in-process
server tests): Entry 10. Step 7 login backend: Entry 11, merged as PR #17.
Step 8 login UI: Entry 12, merged as PR #19. Step 9 hamster mood PoC
(Pfennig Fuchser): Entry 13, merged as PR #21. Step 10 seed script:
Entry 14, merged as PR #23.
Step 11 demo polish (month stepper, detail sheet, two-month seed):
Entry 15, merged as PR #24. Step 12 final documentation: Entry 16,
merged as PR #26. Live demo: Entry 17, `feature/live-demo`; runbook in `~/smart-spend-demo/`.

## Branches

- `main` at `a0fcf19` (PR #25 merge, docs only; last code merge PR #24
  `b801f7c`), protected: required checks Backend,
  Frontend, SonarQube Cloud scan; no reviews; Julian can bypass
  (`enforce_admins: false`). Demo fallback: tag `pre-login` on `715d9e0`;
  see open point 8.
- Merged but not deleted: `feature/hamster-mood`, `feature/seed-demo`,
  `feature/demo-polish`, `chore/claude-md-ai-log-format`,
  `chore/state-after-hamster-mood` (local and remote),
  `chore/state-after-login-ui` (remote). Safe to delete.

## Current step

Code freeze (2026-11-30). Step 11 merged (PR #24, `b801f7c`); details:
Entry 15. Step 12 (final documentation, brief in
`docs/archive/development-plan.md`) on `docs/final-documentation`, ready for
Julian's review. Dropped to future work (§9 of the doc): one-command start
`run.sh` (no brief) and the live phone demo via QR (brief stays in
`docs/archive/development-plan.md`).

## Temporary data to clean up (not committed)

- Hamster originals (2048×2048) live outside the repo in
  `../hamster_originals/`; keep them, `python3 tools/downscale.py <dir>`
  reproduces the assets from there.

## Next steps (in order, presentation on 1 December)

1. Julian: read `docs/documentation.md`, rewrite the Fazit draft (§10),
   fill `docs/ai_engineering_journal.md` (file is empty), check images.
2. Push `docs/final-documentation`, PR, merge after green checks.
3. Tag `main` as presentation fallback; presentation 1 Dec.

Live phone demo via QR: brief approved, not implemented, now future work.
Brief: `docs/archive/development-plan.md`, "Could-have – Live phone demo via QR".

Future work: `docs/archive/development-plan.md`, "Priority order after Phase 0"
and "Could-have: Pfennig Fuchser personality" (score, savings target, care
mechanics, Rive).

## Open points

1. Follow-up from Step 6: `/classify` and `/chat` tests with a fake
   `HttpClient`.
4. Step 9: one near-copy of the −2 example („zweimal nachgezählt") remained
   in the live rerun; prompt left as is (Julian). Editing amount or category
   does not update the verdict (documented limitation, §9 and
   `docs/details/pfennig-fuchser.md`).
5. Local dev DB: if it was still at schema 1, the next server start applies
   migration 002 and wipes its expenses/categories; register a user again
   afterwards. Julian's local `.env` has a random `JWT_SECRET`.
6. Dependabot `pub` PRs fail `flutter pub get --enforce-lockfile` in CI
   (Dependabot resolves `test_api 0.7.14`, Flutter 3.47.7 pins `0.7.12`).
   Semver-major `pub` updates are ignored until after the course; fix by
   regenerating the lockfile on the Dependabot branch with Flutter 3.47.7.
7. CORS still sends `Access-Control-Allow-Origin: *`
   (`server_app/lib/server.dart:43`, asserted in `test/auth_test.dart:255/262`);
   the plan requires the web app's origin only. Not fixed before the
   presentation; documented as a known limitation (§9).
8. **`pre-login` fallback needs its own empty database.** The dev DB
   `smart_spend` is at schema 3 (migration 003); the `pre-login` code
   (`715d9e0`) expects schema 1, so run it against a separate empty DB
   (e.g. `POSTGRES_DB=smart_spend_prelogin`).
9. Follow-ups from Step 8 (Entry 12, open questions): `main.dart` coverage
   29 % (no widget tests for the expense form and tiles); `_classify` handles
   401 outside `ExpenseProvider`.
10. The shelf server is not in Compose (needs `DB_HOST=db` and `migrations/`
   in the image).
11. Deferred decision: category dedup is trim + case-insensitive only;
    synonyms rely on the AI prompt and user review.
12. Shell environment: `flutter` needs `/usr/bin:/bin` on PATH in addition
    to the SDK paths (otherwise "env: bash: No such file or directory").
13. Follow-up from Step 11 (Entry 15): run CI tests with TZ=Europe/Berlin
    (after 1 December).
14. Form hint under the comment field still says "Vom KI-Finanzberater"
    (`flutter_application/lib/main.dart:600`); documented in §9, fix after
    the code freeze.

## Last verification run

Step 12 (2026-12-01): `dart test` 177/177, `flutter test` 114/114 on
`a0fcf19`. Quickstart on a clean clone of `a0fcf19` (own compose project,
DB port 5433, server port 8092): migrations 1–3 applied, seed alice 27 /
bob 27, both log in and list 27 expenses, `flutter build web` OK; removed
with `docker compose down -v`.

Step 11 merge (2026-11-29): PR #24 merged as `b801f7c`, CI run
`46205623931` on `main` green; PR #25 (docs only) merged as `a0fcf19`, CI
run `46278830307` green. PR checks green (Backend, Frontend, SonarQube
Cloud); new-code coverage 98.5 % (4 of 266 new lines uncovered, 0
uncovered conditions). Julian checked the new features in Chrome.
Details: Entry 15.

Step 10 merge (2026-11-28): PR #23 merged as `9b213bd`; PR checks green
(Backend, Frontend, SonarQube Cloud); CI run `46191333646` on `main` green.
Locally before the PR: `dart test` 152/152, `flutter test` 94/94. Details:
Entry 14.

Step 9 merge (2026-11-28): PR #21 merged as `8de5091`; all PR checks green,
SonarQube Cloud quality gate OK (new coverage 91.8 %, duplication 1.1 %);
CI run `46177862254` on `main` green. Locally on the final code
(`ae48a0e`, docs-only commit after it): `dart analyze lib test bin` clean,
`dart test` 136/136; `flutter analyze` clean, `flutter test` 90/90.
Julian: Chrome end-to-end done. Details: Entry 13.
