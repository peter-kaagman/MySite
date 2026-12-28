# Article HTML rollout

Markdown remains authoritative. The editor and its preview work on Markdown.
Saving content creates a new article_content revision with content, body_html
and render_version together. The public article reads the highest version.
A skeleton has no revisions. Saving an abstract updates article.abstract,
abstract_html and abstract_render_version together without adding a revision.
Article, keyword and category lists display that HTML. SEO and JSON-LD still
use meta_description. Keyword abstracts also use the shared renderer and
have their own stored source, HTML and render version. Pages and category
descriptions keep live rendering. See [keyword abstracts](keyword-abstracts.md).

## Manual upgrade

Use a consistent copy of the production database for the WSL test. Keep that
copy out of Git. Before production rollout, back up SQLite and pause editing.
If deploying the new code first, expect downtime until the SQL patch is applied.
Run from the checkout or /app, with the path set to the existing database:

```sh
db=/app/db/mysite.sqlite
test -f "$db" && sqlite3 -bail "$db" < db_patches/006_article_html.sql
```

Apply the patch once per existing database. Fresh databases created with
db/schema.sql already have these columns. Only proceed on success.
Article and list reads can now repair missing or stale HTML individually.
Before the benchmark, backfill all revisions and abstracts, then repeat:

```sh
perl bin/article-html.pl "$db"
perl bin/article-html.pl "$db"
```

The script never alters the schema. Review failed IDs and exit status.
The second pass should skip all records. To target article 42 and its revisions:

```sh
perl bin/article-html.pl --article 42 "$db"
```

## Verification

Test the editor, all three lists, SEO text and Mermaid in the browser.
A warm article GET should record markdown_count=0. Repeat #147 after release.
The three read counters mysite_html_hits_total, mysite_html_missing_total and
mysite_html_stale_total count individual body or abstract lookups, not requests.
They include keyword abstract lookups, with the existing metric names unchanged.
mysite_html_render_errors_total counts conversion failures during web saves
and repairs. The standalone batch reports its own results.

If repair fails, log it and serve previously stored HTML, or escaped source
if no HTML exists. Do not mark the fallback current. Failed saves preserve
the previous publication.

Increase RENDER_VERSION in MySite::RenderedContent when changing Pandoc output.
Use the same rendering environment for the batch and the application.
Existing author trust rules apply. Pandoc is not an HTML sanitizer.

Rollback can leave the added columns in place. If older code edits abstracts,
invalidate their abstract_render_version before running the backfill again.
