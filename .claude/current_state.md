# Current State — Claude Context & Handoff

> What a new session needs to resume: branches, current step, next steps,
> open points, last verification. Imported by `CLAUDE.md` (rule 12).
> Decisions per step: briefs in `docs/development-plan.md`. What was done and
> why: `docs/ai_logs.md` (Entries 1–13). Julian's reflections:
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
- `feature/hamster-mood` from `2b44749`: Step 9, pushed, PR #21 open at
  `ae48a0e`. Rebased on 2026-11-28 to fix the commit author (GitHub
  noreply address); hashes below are the new ones.

## Current step

Step 9 – Hamster mood PoC (brief in `docs/development-plan.md`).
Checkpoints 1–2 done and reviewed by Julian: brief (`4890d99`),
`api.yaml` `verdict` (`c7655be`), client regenerated (`097a70c`,
`4b1137d`, Julian), PUT semantics in the contract (`eb479c9`), migration
003 + handlers + Pfennig Fuchser persona and prompt + parsing + server
tests (`7f47898`). Live test against gpt-6-luna (six texts × 2, twice):
verdicts span −2..+2, stable within one step; prompt line against reusing
example wording (`ef44816`).

Checkpoint 3 done and reviewed (`451e754`): `lib/models/mood.dart`, `mood`
and `latestVerdictComment` getters, form verdict on create/edit. Review
follow-ups: `5908338` (mood with < 10 verdicts test; verdict 400 tests incl.
40000 and PUT body check), `7f0e4c8` (classification log gitignored +
untracked, `docs/classification_log.sample.jsonl`, documentation.md note).

Checkpoint 4 (plan changed by Julian: real images included), committed:
- `c790a03`: brief decision 9 updated; `lib/widgets/hamster_avatar.dart`
  (mapping, `FilterQuality.none`, integer snap to the 100 px grid,
  Semantics), `lib/widgets/mood_card.dart` (above `_TotalBanner`, empty
  dashboard line), `lib/theme/hamster_palette.dart` (seeds, cached schemes),
  app seed hamster orange, login avatar, `assets/hamster/` in pubspec,
  `test/hamster_widgets_test.dart`; all moods → `hamster_0.png` (already the
  processed 100×100 file).
- `51c7698`: m2/m1/p1/p2 added, real mapping −2 m2, −1 m1, 0 `hamster_0`,
  +1 p1, +2 p2; test checks five distinct files, each 100×100.
- Image facts for the report: originals untouched (2048×2048 RGBA) in
  `../hamster_originals/`; all five have a real alpha channel (corners
  transparent, ~0.5–0.7 % partial alpha at edges, no solid/checkerboard
  background); grid pitch 20.48 px → native 100×100 for all five; tools:
  stdlib Python in `tools/` (`downscale.py` block-centre sampling,
  `alpha_check.py`, `grid.py`, `pitch.py`, shared `pngio.py`; no
  PIL/ImageMagick available); `python3 tools/downscale.py <dir>` reproduces
  all five assets byte-identical; non-uniform blocks m2 33, m1 19, 0 29,
  p1 22, p2 53 of 10000; p2 keeps 5 partial-alpha pixels.
- Screenshots `docs/screenshots/mood_{m2,m1,0,p1,p2}.png` (900×700,
  dashboard per state). The headless-Chrome screenshot script was not
  kept.
- Done: screenshots and cleanup (test users `moodshot`/`testhamster`
  deleted with their categories, ports 8082/5000 stopped, `/tmp/hamster/`
  removed); `ae48a0e` (screenshots + `tools/` scripts).
- Reviewed and accepted by Julian.

Done items 5 and 6 (Julian): Chrome end-to-end passed (neutral avatar for
a fresh user, mood changes after parsed expenses, editing keeps the
verdict, mood doesn't carry over between users); PR #21 CI green, SonarQube
quality gate OK (new coverage 91.8 %, duplication 1.1 %).

Next: checkpoint 5 in progress (plan rename, character-design section in
`docs/documentation.md`, AI log Entry 13), then Julian's review, commit,
merge PR #21.

## Temporary data to clean up (not committed)

- Test user `demotest` (with a few expenses) in the local dev DB, from
  Julian's Chrome end-to-end test. Kept for now (Julian); delete before the
  seed script runs.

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
   `docs/ai_logs.md` (line 45). Recent sections write umlauts as ae/oe/ue;
   the docs-only agent converts them to real umlauts in one pass, then
   checks that all docs are valid UTF-8 and contain no U+FFFD (�).
4. Step 9 open items: (d) one near-copy of the −2 example („zweimal
   nachgezählt") remained in the rerun; prompt left as is (Julian).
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

Step 9 checkpoint 5 (2026-11-28, docs only, on `ae48a0e`): `dart analyze
lib test bin` clean, `dart test` 136/136; `flutter analyze` clean,
`flutter test` 90/90.

Step 9 checkpoint 4 (2026-11-28, `51c7698`): `flutter analyze` clean,
`flutter test` 90/90. Server unchanged since `5908338` (verdict group 7/7,
`dart analyze` clean).

Step 9 checkpoint 3 (2026-11-28): `flutter analyze` clean, `flutter test`
70/70. Server at `ef44816`: `dart analyze lib test bin` clean, `dart test`
136/136.

Step 9 checkpoint 2 (2026-11-28, `1cdb065`): `dart analyze lib test bin`
clean, `dart test` 135/135. Flutter unchanged since the regeneration:
`flutter analyze` clean, `flutter test` 48/48.

Step 8 merge (2026-11-26): PR #19 merged as `1ebf5af`; all PR checks green,
SonarQube Cloud quality gate OK (new coverage 89.3 %, 0 % duplication); CI
run `45856838247` on `main` green (all three jobs). Julian: Chrome end-to-end
done. Locally before the merge: `flutter analyze` clean, `flutter test` 48/48,
`--enforce-lockfile` exit 0, `dart test` 111/111. Details: Entry 12.
