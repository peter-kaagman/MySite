# Keyword abstracts

The keyword page shows a Markdown introduction below the keyword title and
above the existing article list. Admins and Editors can edit it there; the
article owner's permission to assign a keyword does not allow editing that
shared description. An empty abstract adds no visible content. The existing
SEO metadata generation remains separate.

Markdown is the source of truth. Keyword columns match article abstracts:
`abstract`, `abstract_html`, and `abstract_render_version`. The shared
`MySite::RenderedContent` module uses the same Pandoc conversion and render
version as before. An edit renders before saving all three fields together;
a public read repairs missing or stale HTML using compare-and-set, with the
same failure fallback as articles. The existing HTML cache metrics now
include keyword abstracts.

## Upgrade and backfill

Back up the database and apply the schema patch before deploying the code.
Fresh databases created with `db/schema.sql` already contain these fields.
For a manually extended database (such as the keyword research copy), first
check `PRAGMA table_info(keyword);` and **do not** run the patch again if all
three columns already exist. Stop and investigate any partial migration.

```sh
db=/app/db/mysite.sqlite
test -f "$db" && sqlite3 -bail "$db" < db_patches/007_keyword_abstract.sql
```

The patch preserves keyword IDs, slugs and relationships. It does not import
the site-specific keyword cleanup from #164. Apply that reviewed data change
separately to the current database, not by replacing a running production
database with a development snapshot.

Backfill from the same rendering environment as the application:

```sh
perl bin/article-html.pl --keywords "$db"
perl bin/article-html.pl --keywords "$db"
```

The existing article-only invocation is unchanged. The second keyword pass
should skip all records. Failed conversions are reported with a nonzero exit
status. When renderer output changes, bump the shared RENDER_VERSION and use
both backfill modes.

## Verification

- A public keyword page shows its rendered introduction and the linked articles.
- An empty abstract does not leave a placeholder; deleted keywords return 404.
- Repeated GETs on a current representation do not run Pandoc.
- Anonymous and unauthorized users cannot save; authorized writes require the
  session CSRF token. Markdown and rendered HTML are persisted atomically.
- Verify old article/list rendering and check the existing metadata, internal
  links and sitemap after the separately reviewed taxonomy changes.

The added columns can remain when rolling back to the previous application.
