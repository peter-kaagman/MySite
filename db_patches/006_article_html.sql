-- Apply once to an existing MySite database with sqlite3 -bail.
BEGIN TRANSACTION;

ALTER TABLE article_content ADD COLUMN body_html TEXT;
ALTER TABLE article_content ADD COLUMN render_version INTEGER;
ALTER TABLE article ADD COLUMN abstract_html TEXT;
ALTER TABLE article ADD COLUMN abstract_render_version INTEGER;

COMMIT;
