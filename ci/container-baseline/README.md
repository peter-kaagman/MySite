# MySite container validation

The release Dockerfile is `Dockerfile_MySite`. It builds the checked-in
Carton snapshot in a builder and copies only the required Perl runtime
and dependencies into the Debian slim runtime. Builder, upstream Perl
runtime and Debian base digests are pinned; update and test them together.

The container-validation workflow builds a local image only, never pushes
an image or deploys to Hive. It runs the 122-assertion uninstrumented
regression suite (30 smoke, 24 JSON-LD, 68 functional), using a disposable
SQLite database, synthetic OAuth, internal Docker network, Memcached and
test-only image volume. It then repeats the runtime inspections supporting
the advisory decisions (Net::Server, Plack, IO::Socket::SSL and File::Temp).
No real credentials, production data or live cluster access are needed.

Validation also records base digests, lockfile hashes, loaded Perl versions,
OS packages, linked libraries, CPAN audit reports, and Trivy JSON. The
consolidation branch additionally compares the candidate with the immutable
v0.1.56 registry reference using the same Trivy database, read-only.
Advisory findings are retained, not automatically suppressed. Scanner and
expected-version pins must be reviewed when upgrading dependencies;
version-specific runtime assertions deliberately fail if assumptions change.

To run the regression suite locally after building the release image:

```sh
docker build --platform linux/amd64 -f Dockerfile_MySite -t mysite-candidate:local .
MYSITE_FUNCTIONAL_TESTS=1 bash ci/container-baseline/baseline.sh mysite-candidate:local evidence/local
```

The test fixture supplements the legacy db/schema.sql only for the
disposable SQLite database. It does not change the production schema or
apply production migration patches. The old t/002_index_route.t expectation
of HTTP 200 on /articles is superseded by the intentional redirect check.
The JSON-LD test is run unchanged.

See [security assessment](../../docs/security/assessment.md) for historical
experiments, evidence, remaining risks and conditions for re-evaluation.
The historical workflows remain available in Git history. Release tags
and the existing publish workflow remain under maintainer control.
