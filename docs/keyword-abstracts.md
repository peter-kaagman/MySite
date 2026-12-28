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

The schema patch preserves keyword IDs, slugs and relationships.

## Site-specific taxonomy migration (#164)

On the unmodified production database, pause editing, take a consistent SQLite
backup, apply 007 first (unless those three columns already exist), then run:

```sh
sqlite3 -bail "$db" < db_patches/008_keyword_taxonomy.sql
sqlite3 -readonly "$db" "PRAGMA integrity_check;" "PRAGMA foreign_key_check;"
```

This one-time data patch reproduces the reviewed WSL changes: category PTL
becomes ESP32, the ten English keyword abstracts are installed, nine keyword
IDs are preserved, and the reviewed 38 relationships replace the active assignments across 28
non-deleted articles (six deliberately have no keyword). Obsolete keywords are removed. Existing article revisions,
authors and other data are not replaced. The ESP32 category description and
metadata are kept as reviewed in WSL (Dutch).

The preflight checks the exact 54 old keyword IDs, names and slugs (and empty
abstracts), the 28 active article IDs and titles and the original PTL category.
If they do not match, stop and review the differences rather than bypassing
the guard. The transaction also checks the final ten keywords and 38 active
links before committing. The CLI must run with `-bail` so errors cannot be
ignored. Re-running 008 or applying it to the already modified WSL copy is
intentionally rejected. Do not copy that database back over production.

The final count query should show Cloud Architecture 5; Declarative Design,
Kubernetes, MySite Performance, Observability, PTL and Perl 4 each; Identity
Management, Microsoft Graph and OAuth2 3 each. Integrity should return `ok`
and the foreign key check should return no rows. Any old keyword without a
meaningful replacement may return 404; no alias mapping is installed.

Backfill from the same rendering environment as the application:

```sh
perl bin/article-html.pl --keywords "$db"
perl bin/article-html.pl --keywords "$db"
```

The existing article-only invocation is unchanged. The second keyword pass
should skip all records. Failed conversions are reported with a nonzero exit
status. When renderer output changes, bump the shared RENDER_VERSION and use
both backfill modes.

## Sitemap

The sitemap includes each keyword with a non-empty slug and at least one
non-deleted article exactly once. Empty and removed keywords are omitted. No
`lastmod` is emitted for keywords: membership and abstracts can change
independently of the articles and there is no reliable modified timestamp.

## Verification

- A public keyword page shows its rendered introduction and the linked articles.
- An empty abstract does not leave a placeholder; deleted keywords return 404.
- Repeated GETs on a current representation do not run Pandoc.
- Anonymous and unauthorized users cannot save; authorized writes require the
  session CSRF token. Markdown and rendered HTML are persisted atomically.
- Verify old article/list rendering and check the existing metadata, internal
  links and sitemap after the separately reviewed taxonomy changes.

The added columns can remain when rolling back to the previous application.
