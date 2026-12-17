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
cleanup() {
  docker logs "$app" > "$evidence/app.log" 2>&1 || true
  docker rm -f "$app" "$cache" >/dev/null 2>&1 || true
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
cat db/schema.sql ci/container-baseline/fixture.sql | docker run --rm -i \
  --network none --user 0 --entrypoint sh -v "$db:/app/db" "$image" \
  -c 'sqlite3 -bail /app/db/mysite.sqlite && chown -R dancer:dancer /app/db'

docker run -d --name "$cache" --network "$network" --network-alias memcached-service memcached:1.6-alpine
docker run -d --name "$app" --network "$network" \
  -e PLACK_ENV=production -v "$db:/app/db" \
  -v "$repo/ci/container-baseline:/ci:ro" -v "$repo/t:/app/t:ro" "$image"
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
exit "$status"
