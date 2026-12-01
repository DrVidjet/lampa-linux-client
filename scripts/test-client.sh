#!/bin/sh
# Проверяет собранный клиент и делает smoke-запуск (если есть Xvfb).
set -eu

DIR="${1:-$(pwd)/lampa-client}"
fail() { echo "FAIL: $*" >&2; exit 1; }

[ -x "$DIR/lampa" ] || fail "нет $DIR/lampa"
[ -f "$DIR/app/index.html" ] || fail "нет app/index.html"
[ -f "$DIR/app/package.json" ] || fail "нет app/package.json"
[ -f "$DIR/lampa.desktop" ] || fail "нет lampa.desktop"
[ -f "$DIR/install.sh" ] || fail "нет install.sh"
[ -f "$DIR/nwjs/lib/libffmpeg.so" ] || fail "нет libffmpeg.so"

NW_BIN=""
for c in "$DIR/nwjs/nwjs" "$DIR/nwjs/nw"; do [ -x "$c" ] && NW_BIN="$c" && break; done
[ -n "$NW_BIN" ] || fail "нет бинарника NW.js"
echo "NW.js: $("$NW_BIN" --version 2>&1 | head -1)"

# --set-server пишет config.json
TMP_CONF="$(mktemp -u)"
LAMPA_CONFIG="$TMP_CONF" "$DIR/lampa" --set-server https://example.com >/dev/null
[ -f "$TMP_CONF" ] || fail "--set-server не создал конфиг"
grep -q '"server": "https://example.com"' "$TMP_CONF" || fail "--set-server: неверный server"
grep -q '"ts_url"' "$TMP_CONF" || fail "--set-server: нет ts_url"
grep -q '"ts_login"' "$TMP_CONF" || fail "--set-server: нет ts_login"
grep -q '"ts_password"' "$TMP_CONF" || fail "--set-server: нет ts_password"
echo "--set-server: OK"
rm -f "$TMP_CONF"

# в пакете не должно быть конфига (первый запуск спрашивает)
[ -f "$DIR/config.json" ] && fail "в пакете не должно быть config.json"

if [ "${SKIP_SMOKE:-0}" = "1" ]; then
  echo "Smoke: пропущен (SKIP_SMOKE=1)"
elif command -v xvfb-run >/dev/null 2>&1; then
  TMP_CFG="$(mktemp -u)"
  set +e
  LAMPA_CONFIG="$TMP_CFG" timeout 20 xvfb-run -a "$DIR/lampa" --no-sandbox --disable-gpu >/tmp/lampa-smoke.log 2>&1
  rc=$?
  set -e
  rm -f "$TMP_CFG"
  if [ "$rc" -ne 124 ]; then
    echo "--- smoke log:"; tail -30 /tmp/lampa-smoke.log
    fail "smoke-запуск завершился с кодом $rc (ожидался 124)"
  fi
  echo "Smoke: OK"
else
  echo "Smoke: пропущен (нет xvfb-run)"
fi

echo "Все проверки пройдены"
