#!/usr/bin/env bash
set -Eeuo pipefail

IMAGE="${1:?usage: smoke-test.sh <image>}"
TEST_DIR="$(mktemp -d)"
NAME="xlxd-smoke-$$"
cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  # Containers create root-owned files on Linux runners.
  docker run --rm -v "$TEST_DIR:/test" --entrypoint /bin/sh "$IMAGE" -c 'rm -rf /test/*' || true
  rm -rf "$TEST_DIR"
}
trap cleanup EXIT
trap 'rc=$?; echo "Smoke test failed at line $LINENO: $BASH_COMMAND" >&2; docker logs "$NAME" 2>&1 || true; docker exec "$NAME" cat /var/log/apache2/dashboard-error.log 2>&1 || true; exit "$rc"' ERR

wait_healthy() {
  for _ in $(seq 1 90); do
    status="$(docker inspect -f '{{.State.Health.Status}}' "$NAME")"
    if [ "$status" = healthy ]; then return; fi
    sleep 2
  done
  echo "Container did not become healthy" >&2
  return 1
}

for dashboard in dashboard1 dashboard2; do
  echo "Testing $dashboard"
  mkdir -p "$TEST_DIR/$dashboard/config" "$TEST_DIR/$dashboard/data"
  docker run -d --name "$NAME" \
    -e DASHBOARD="$dashboard" -e XLXNUM=XLX987 \
    -e XLXD_BIND=0.0.0.0 -e XLXD_AMBE_IP=127.0.0.1 \
    -e APACHE_PORT=8080 -e CALLHOME=0 -e EMAIL=test@example.com \
    -e URL=http://localhost:8080 -e COUNTRY=TestCountry \
    -e DESCRIPTION=SmokeTest -e MODULEA=SmokeModule \
    -v "$TEST_DIR/$dashboard/config:/xlxd-config" \
    -v "$TEST_DIR/$dashboard/data:/xlxd-data" \
    -p 127.0.0.1::8080 "$IMAGE"
  wait_healthy
  port="$(docker port "$NAME" 8080/tcp | head -1)"
  curl -fsS "http://$port/" > "$TEST_DIR/$dashboard.html"
  grep -q XLX987 "$TEST_DIR/$dashboard.html"
  grep -q test@example.com "$TEST_DIR/$dashboard.html"
  # Empty reflectors have no module columns on the users page.
  docker exec -w "/var/www/$dashboard" "$NAME" php -r '
    require "pgs/config.inc.php";
    if ($PageOptions["ModuleNames"]["A"] !== "SmokeModule" || $CallingHome["Active"] !== false) exit(1);
  '
  for page in repeaters peers; do
    curl -fsS "http://$port/index.php?show=$page" > "$TEST_DIR/$dashboard-$page.html"
    grep -q XLX987 "$TEST_DIR/$dashboard-$page.html"
  done
  docker exec "$NAME" test -s "/xlxd-config/$dashboard.ini"
  docker exec "$NAME" grep -q '^CALLSIGN=XLX999' /xlxd-config/xlxd.ini
  docker exec "$NAME" grep -q 'CALLSIGN=XLX987' /xlxd/xlxd.ini
  docker exec "$NAME" grep -q XLX987 /var/log/xlxd.xml
  docker exec "$NAME" sh -c 'test "$(cat /var/log/xlxd.pid)" = "$(pgrep -x xlxd)"'
  docker exec "$NAME" sh -c '! grep -Eiq "PHP (Fatal|Warning|Parse|Notice)|Uncaught" /var/log/apache2/dashboard-error.log'

  # Edit the persistent config, restart, and verify it survives rendering.
  docker exec "$NAME" sh -c 'printf "\n[YSF]\nAUTOLINK_MODULE=C\n" >> /xlxd-config/xlxd.ini'
  docker restart "$NAME"
  wait_healthy
  docker exec "$NAME" grep -q AUTOLINK_MODULE=C /xlxd/xlxd.ini
  # Docker can allocate a new ephemeral host port on restart.
  port="$(docker port "$NAME" 8080/tcp | head -1)"
  curl -fsS "http://$port/" > "$TEST_DIR/$dashboard-restarted.html"
  grep -q XLX987 "$TEST_DIR/$dashboard-restarted.html"
  docker exec "$NAME" sh -c '! grep -Eiq "PHP (Fatal|Warning|Parse|Notice)|Uncaught" /var/log/apache2/dashboard-error.log'
  docker logs "$NAME"
  docker rm -f "$NAME"
  echo "$dashboard passed (startup, HTTP, overrides, PID, restart, persistence)"
done
