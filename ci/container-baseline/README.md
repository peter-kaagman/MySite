# MySite container baseline

This experiment does not build, publish or deploy an image. It pulls v0.1.56, verifies the registry digest against the previous Hive Trivy report (pulling linux/amd64), and runs an offline (internal Docker network) smoke test with synthetic SQLite data and a disposable Memcached container. No production mounts, OAuth secrets or cluster access.

Artifacts: image identity/size, dpkg inventory, Perl configuration and installed distribution list (best effort), linked XS libraries, application logs, TAP results and Trivy JSON. Scanner and Memcached tags are not yet digest-pinned. Trivy database changes can affect findings between runs.

The checked-in db/schema.sql is older than the current DBIx model; fixture.sql supplements it solely for the test DB and seeds fictitious records. We intentionally do not apply production-oriented db_patches or modify db/schema.sql. The legacy t/002_index_route.t still expects /articles to return 200; the baseline instead verifies its intentional 301. The existing JSON-LD test is run unchanged.

Coverage: startup, HTTP health, homepage and article Markdown rendering, DBI, listing/redirect, JSON-LD, sitemap, metrics endpoint and four image format round trips with EXIF metadata reading. OAuth callback, authenticated uploads, session continuity, full dependency inventory and semantic metric validation remain future work.

The branch-only push trigger allows the first run before merging; manual dispatch is available when GitHub recognises the workflow on the default branch. The current release process remains untouched.
