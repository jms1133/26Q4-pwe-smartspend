# Current State — Claude Context & Handoff

> What a new session needs to resume: branches, current step, next steps,
> open points, last verification. Imported by `CLAUDE.md` (rule 12).
> Decisions per step: briefs in `docs/development-plan.md`. What was done and
> why: `docs/ai_logs.md` (Entries 1–14). Julian's reflections:
> `docs/ai_engineering_journal.md` (9 entries, never edited by Claude).

## Done so far

Phases 1–4 (API contract, backend CRUD, Flutter CRUD UI, AI classification),
analytics, dynamic categories, AI subcategories, KI-Kommentar: AI log
Entries 1–9. Phase 0 infrastructure (Steps 1–6: test port, Docker Compose +
PostgreSQL, SQLite → PostgreSQL, SonarQube Cloud + GitHub Actions, in-process
server tests): Entry 10. Step 7 login backend: Entry 11, merged as PR #17.
Step 8 login UI: Entry 12, merged as PR #19. Step 9 hamster mood PoC
(Pfennig Fuchser): Entry 13, merged as PR #21.

## Branches

- `main` at `339fcf6` (PR #22 merge), protected: required checks Backend,
  Frontend, SonarQube Cloud scan; no reviews; Julian can bypass
  (`enforce_admins: false`). Demo fallback: tag `pre-login` on `715d9e0`;
  see open point 8.
- Merged but not deleted: `feature/hamster-mood` (local and remote),
  `chore/state-after-login-ui` (remote). Safe to delete.
- `feature/seed-demo` (Step 10): local only, not pushed.

## Current step

Step 9 – Hamster mood PoC: done and merged (PR #21, docs commit `17586a4`).
Contract `verdict` (-2..2), migration 003, Pfennig Fuchser persona and
prompt, mood from the newest 10 verdicts, `HamsterAvatar` + `MoodCard` with
five 100×100 pixel-art images, palette without red, screenshots in
`docs/screenshots/`, image tools in `tools/` (excluded from SonarQube).
Character design: `docs/documentation.md` §3.6. Details: Entry 13.

Step 10 – Seed script: implemented on `feature/seed-demo`, checkpoint 2
reached (local commits, not pushed). Command in `CLAUDE.md`; brief in
`docs/development-plan.md`; details: Entry 14. Dev DB seeded (alice id 9,
bob id 10, 15 expenses each). Open: Julian reviews the 30 rows, push, PR,
Julian's Chrome check (Done 7) and CI/SonarQube (Done 8).

## Temporary data to clean up (not committed)

- Hamster originals (2048×2048) live outside the repo in
  `../hamster_originals/`; keep them, `python3 tools/downscale.py <dir>`
  reproduces the assets from there.

## Next steps (in order, presentation on 1 December)

1. Finish Step 10: review, push, PR, merge.
2. `docs/documentation.md` (German): architecture diagram, screenshots,
   Fazit, Docker/PostgreSQL setup, auth design. Then README.
3. In parallel, docs-only agent: encoding and umlaut pass (open point 3)
   and README rewrite (open point 2).

Next Could-have, after the seed script: live phone demo via QR code
(same origin, Cloudflare quick tunnel, `/classify` rate limit, demo DB
`smart_spend_demo`). Brief approved, not implemented; 2-hour timebox.
Brief: `docs/development-plan.md`, "Could-have – Live phone demo via QR".

Future work: `docs/development-plan.md`, "Priority order after Phase 0"
and "Could-have: Pfennig Fuchser personality" (score, savings target, care
mechanics, Rive).

## Open points

1. Follow-up from Step 6: `/classify` and `/chat` tests with a fake
   `HttpClient`.
2. `README.md` is a copy of `CLAUDE.md`; rewrite as a project README
   (docs-only agent, don't touch it otherwise).
3. SonarQube reports invalid UTF-8 in `docs/documentation.md` (line 16) and
   `docs/ai_logs.md` (line 45). Recent sections write umlauts as ae/oe/ue;
   the docs-only agent converts them to real umlauts in one pass, then
   checks that all docs are valid UTF-8 and contain no U+FFFD (�).
4. Step 9: one near-copy of the −2 example („zweimal nachgezählt") remained
   in the live rerun; prompt left as is (Julian). Editing amount or category
   does not update the verdict (documented limitation, §3.6).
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

## Last verification run

Step 9 merge (2026-11-28): PR #21 merged as `8de5091`; all PR checks green,
SonarQube Cloud quality gate OK (new coverage 91.8 %, duplication 1.1 %);
CI run `46177862254` on `main` green. Locally on the final code
(`ae48a0e`, docs-only commit after it): `dart analyze lib test bin` clean,
`dart test` 136/136; `flutter analyze` clean, `flutter test` 90/90.
Julian: Chrome end-to-end done. Details: Entry 13.

Step 8 merge (2026-11-26): PR #19 merged as `1ebf5af`; CI on `main` green.
Details: Entry 12.
