#!/usr/bin/env bash
# Run on a disposable lab deployment. This recreates postgres and restarts redis.
set -euo pipefail
cd "$(dirname "$0")/.."
export COMPOSE_FILE="${1:-docker-compose.yml}"
docker compose ps
docker compose exec -T backend node --input-type=module <<'NODE'
import {lookup} from 'node:dns/promises';
import {connect} from 'node:net';
for (const [host,port] of [['postgres',5432],['redis',6379]]) {
  const {address} = await lookup(host);
  await new Promise((resolve,reject) => {
    const s = connect({host,port}, () => {s.end(); resolve()});
    s.setTimeout(5000, () => s.destroy(new Error('TCP timeout')));
    s.on('error',reject);
  });
  console.log('backend ->',host,address,port,'TCP OK');
}
NODE
for svc in frontend backend postgres redis; do
  id=$(docker compose ps -q "$svc")
  docker inspect -f '{{.Name}} {{.State.Health.Status}} {{range $name, $net := .NetworkSettings.Networks}}{{$name}} {{$net.IPAddress}}{{end}}' "$id"
  test "$(docker inspect -f '{{.State.Health.Status}}' "$id")" = healthy
done
curl -fsS http://127.0.0.1:8080/ | grep -i TaskFlow
curl -fsS http://127.0.0.1:8080/health | jq -e '.status=="ok" and .redis=="ok" and .postgres=="ok"'
old=$(docker compose ps -q postgres)
BASE_URL=http://127.0.0.1:8080 bash scripts/persistence-test.sh
new=$(docker compose ps -q postgres)
test "$old" != "$new"
echo "PostgreSQL container changed: ${old:0:12} -> ${new:0:12}"
docker compose exec -T postgres sh -ec 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT id,title FROM tasks ORDER BY id DESC LIMIT 1"'
docker compose restart redis
docker compose up --wait --wait-timeout 120 --no-build -d
docker compose exec -T redis redis-cli ping | grep PONG
curl -fsS http://127.0.0.1:8080/health | jq -e '.status=="ok" and .redis=="ok" and .postgres=="ok"'
docker compose ps
