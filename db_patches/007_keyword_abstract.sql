-- Apply once to an existing MySite database with sqlite3 -bail.
BEGIN TRANSACTION;

ALTER TABLE keyword ADD COLUMN abstract TEXT NOT NULL DEFAULT '';
ALTER TABLE keyword ADD COLUMN abstract_html TEXT;
ALTER TABLE keyword ADD COLUMN abstract_render_version INTEGER;

COMMIT;
