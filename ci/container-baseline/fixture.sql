-- Test-only supplement to db/schema.sql from v0.1.56.
-- Never run against a production database.
PRAGMA foreign_keys = ON;
ALTER TABLE "user" ADD COLUMN slug TEXT NOT NULL DEFAULT '';
ALTER TABLE "user" ADD COLUMN is_trusted INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "user" ADD COLUMN is_banned INTEGER NOT NULL DEFAULT 0;
ALTER TABLE page ADD COLUMN include_in_sitemap INTEGER NOT NULL DEFAULT 1;
ALTER TABLE page ADD COLUMN allow_indexing INTEGER NOT NULL DEFAULT 1;
CREATE TABLE user_profile (
  user_id INTEGER PRIMARY KEY REFERENCES "user"(user_id),
  public_profile INTEGER NOT NULL DEFAULT 0,
  display_name TEXT, tagline TEXT, email TEXT NOT NULL, bio TEXT,
  meta_description TEXT, created TIMESTAMP DEFAULT current_timestamp,
  updated TIMESTAMP DEFAULT current_timestamp
);
BEGIN;
INSERT INTO role(role_id,name) VALUES (1,'Admin');
INSERT INTO "user"(user_id,source,username,roleid,name,slug) VALUES
  (1,'test','fixture',1,'Fixture Author','fixture');
INSERT INTO category(category_id,title,slug,meta_title) VALUES (1,'Fixture category','fixture','Fixture category');
INSERT INTO keyword(keyword_id,title,slug,abstract) VALUES (1,'Fixture keyword','fixture','**Fixture keyword summary**');
INSERT INTO keyword(keyword_id,title,slug) VALUES (2,'Empty keyword','empty-keyword');
INSERT INTO page(page_id,name,slug,authorid,abstract,meta_title) VALUES (1,'Fixture home','index',1,'Synthetic landing page','Fixture home');
INSERT INTO page_content(pageid,version,published,editorid,content) VALUES (1,1,'2026-01-01 00:00:00',1,'**Baseline home marker**');
INSERT INTO article(article_id,title,slug,authorid,categoryid,published,abstract,meta_title,meta_description) VALUES
  (1,'Fixture article','fixture-article',1,1,'2026-01-01 00:00:00','Synthetic article','Fixture article','Synthetic description');
INSERT INTO article_content(articleid,version,editorid,content) VALUES (1,1,1,'**Baseline article marker**');
INSERT INTO article_keyword(articleid,keywordid) VALUES (1,1);
COMMIT;
PRAGMA integrity_check;
