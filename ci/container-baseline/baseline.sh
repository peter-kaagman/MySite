#!/usr/bin/env bash
set -euo pipefail

image=${1:?Usage: baseline.sh IMAGE}
evidence=${2:?Usage: baseline.sh IMAGE EVIDENCE_DIR}
repo=$(pwd)
mkdir -p "$evidence"
evidence=$(realpath "$evidence")
name="mysite-baseline-${GITHUB_RUN_ID:-$$}"
network="$name"
db="$name-db"
app="$name-app"
cache="$name-cache"
identity="$name-identity"
images="$name-images"
functional=${MYSITE_FUNCTIONAL_TESTS:-0}
test_config=""
cleanup() {
  docker logs "$app" > "$evidence/app.log" 2>&1 || true
  docker logs "$identity" > "$evidence/identity.log" 2>&1 || true
  docker rm -f "$app" "$cache" "$identity" >/dev/null 2>&1 || true
  if [ "$functional" = 1 ]; then docker volume rm "$images" >/dev/null 2>&1 || true; fi
  if [ -n "$test_config" ]; then rm -f "$test_config"; fi
  docker volume rm "$db" >/dev/null 2>&1 || true
  docker network rm "$network" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker image inspect "$image" --format '{{json .Id}} {{json .RepoDigests}} {{.Size}} {{.Architecture}} {{json .Config.User}}' > "$evidence/image.txt"
docker run --rm --network none --entrypoint dpkg-query "$image" -W > "$evidence/debian-packages.txt"
docker run --rm --network none --entrypoint perl "$image" -V > "$evidence/perl-config.txt"
docker run --rm --network none --entrypoint perl "$image" -MExtUtils::Installed -e '
  my $ins = ExtUtils::Installed->new;
  for my $mod (sort $ins->modules) {
    my $version = eval { $ins->version($mod) } // "unknown";
    print "$mod\t$version\n";
  }
' > "$evidence/perl-distributions.txt"
docker run --rm --network none --entrypoint sh "$image" -c '
  for p in perl plackup pandoc sqlite3 cpanm gcc make; do
    command -v "$p" || true
  done
  for lib in /usr/local/lib/perl5 /app/local/lib/perl5; do
    if [ -d "$lib" ]; then
      find "$lib" -name "*.so" -type f -print -exec ldd {} \;
    fi
  done
' > "$evidence/runtime-libraries.txt"

docker network create --internal "$network"
docker volume create "$db"
{
  cat db/schema.sql ci/container-baseline/fixture.sql
  if [ "$functional" = 1 ]; then
    cat <<'SQL'
INSERT INTO role(role_id,name) VALUES (2,'Visitor');
INSERT INTO "user"(user_id,source,username,roleid,name,slug) VALUES
  (2,'google','fixture-admin@example.invalid',1,'CI Administrator','ci-admin'),
  (3,'google','fixture-visitor@example.invalid',2,'CI Visitor','ci-visitor');
SQL
  fi
} | docker run --rm -i \
  --network none --user 0 --entrypoint sh -v "$db:/app/db" "$image" \
  -c 'sqlite3 -bail /app/db/mysite.sqlite && chown -R dancer:dancer /app/db'

extra=()
if [ "$functional" = 1 ]; then
  # Only the disposable test deployment uses synthetic OAuth endpoints and credentials.
  test_config="$(mktemp)"
  python - "$repo/environments/production.yml" "$test_config" <<'PY'
import pathlib, sys
source = pathlib.Path(sys.argv[1]).read_text()
original = '    redirect_uri: "https://mysite.prjv.nl/auth/callback/google"'
assert source.count(original) == 1
fixture = """    redirect_uri: "http://127.0.0.1:5000/auth/callback/google"
    authorize_url: "http://fixture-identity:8080/authorize"
    token_url: "http://fixture-identity:8080/token"
    userinfo_url: "http://fixture-identity:8080/userinfo"
"""
pathlib.Path(sys.argv[2]).write_text(source.replace(original, fixture.rstrip()))
PY
  chmod 644 "$test_config"
  docker volume create "$images"
  docker run --rm --network none --user 0 --entrypoint sh \
    --mount "type=volume,source=$images,target=/app/public/images/site,volume-nocopy" \
    "$image" -c 'chown dancer:dancer /app/public/images/site'
  docker run -d --name "$identity" --network "$network" --network-alias fixture-identity \
    -v "$repo/ci/container-baseline:/ci:ro" python:3.13-alpine python /ci/oauth-mock.py
  extra=(-e GOOGLE_CLIENT_ID=ci-fixture-client -e GOOGLE_CLIENT_SECRET=ci-fixture-secret
    -v "$test_config:/app/environments/production.yml:ro"
    --mount "type=volume,source=$images,target=/app/public/images/site,volume-nocopy")
fi

docker run -d --name "$cache" --network "$network" --network-alias memcached-service memcached:1.6-alpine
docker run -d --name "$app" --network "$network" \
  -e PLACK_ENV=production -v "$db:/app/db" \
  -v "$repo/ci/container-baseline:/ci:ro" -v "$repo/t:/app/t:ro" "${extra[@]}" "$image"
ready=0
for attempt in $(seq 1 30); do
  if docker exec "$app" perl -MLWP::Simple -e 'exit(defined(get("http://127.0.0.1:5000/health")) ? 0 : 1);'; then
    ready=1
    break
  fi
  sleep 2
done
test "$ready" = 1 || { echo "MySite did not become ready"; docker logs "$app" --tail 60 || true; exit 1; }
status=0
docker exec "$app" perl /ci/smoke.pl | tee "$evidence/smoke.tap" || status=1
docker exec "$app" prove /app/t/003_article_jsonld.t | tee "$evidence/jsonld.tap" || status=1
if [ "$functional" = 1 ]; then
  docker exec "$app" prove -I/app/lib /app/t/article_html.t /app/t/keyword_html.t /app/t/observability_metrics.t /app/t/request_timing.t /app/t/request_timing_psgi.t \
    | tee "$evidence/timing.tap" || status=1
  docker exec "$app" perl /ci/functional.pl | tee "$evidence/functional.tap" || status=1
fi
exit "$status"
