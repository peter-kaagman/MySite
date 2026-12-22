# Article HTML rollout

Markdown remains authoritative. The editor and its preview work on Markdown.
Saving content creates a new article_content revision with content, body_html
and render_version together. The public article reads the highest version.
A skeleton has no revisions. Saving an abstract updates article.abstract,
abstract_html and abstract_render_version together without adding a revision.
Article, keyword and category lists display that HTML. SEO and JSON-LD still
use meta_description. Pages and category descriptions keep live rendering.

## Upgrade

Back up SQLite and test on a copy first. Use the new image's Perl environment
and Pandoc. Pause editorial writes and stop old writers during migration.
The new code requires all four nullable columns before serving requests.
From /app with a writable SQLite volume:

```sh
perl bin/article-html.pl --migrate /app/db/mysite.sqlite
perl bin/article-html.pl /app/db/mysite.sqlite
```

The first command adds missing columns transactionally and backfills every
revision and abstract. Check the exit status and failed IDs. The second
pass should skip all rows. For a single article and all its revisions:

```sh
perl bin/article-html.pl --article 42 /app/db/mysite.sqlite
```

Deploy after migration. Check an article, the three lists, Mermaid in a
browser and the editor. Repeat the workload from #147. Warm article GETs
should record markdown_count=0. A missing or stale value triggers a repair.
On failure the request logs the failure and shows escaped source. Failed
saves leave the existing publication intact.

Increase RENDER_VERSION in MySite::ArticleHTML when changing Pandoc output.
Use the same rendering environment for the batch and the application.
Existing author trust rules apply. Pandoc is not an HTML sanitizer.

Rollback can leave the added columns in place. If older code edits abstracts,
invalidate their abstract_render_version before running the backfill again.
