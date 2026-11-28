-- Pfennig Fuchser's verdict on each expense: -2 wasteful ... +2 sensible.
-- Set by /classify together with the KI-Kommentar; NULL for manually entered
-- expenses and for every row that existed before this migration, so no data
-- is deleted. Applied once by lib/db/migrations.dart inside its transaction;
-- never edit after it has been applied anywhere.
--
-- The handlers reject values outside -2..2 with 400 before they reach the
-- database. The CHECK is the backstop for anything that bypasses them
-- (psql, the seed script, a future handler).
ALTER TABLE expenses
  ADD COLUMN verdict SMALLINT
    CONSTRAINT expenses_verdict_range CHECK (verdict BETWEEN -2 AND 2);
