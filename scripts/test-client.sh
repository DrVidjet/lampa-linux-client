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

# --set-server пишет конфиг
TMP_CONF="$(mktemp)"
rm -f "$TMP_CONF"
LAMPA_SERVER_CONF="$TMP_CONF" "$DIR/lampa" --set-server https://example.com >/dev/null
[ -f "$TMP_CONF" ] || fail "--set-server не создал конфиг"
grep -q '^https://example.com/$' "$TMP_CONF" || fail "неверный адрес в конфиге: $(cat "$TMP_CONF")"
rm -f "$TMP_CONF"
echo "--set-server: OK"

# конфиг по умолчанию не должен существовать (первый запуск спрашивает сервер)
if [ -f "$DIR/server.conf" ]; then fail "в пакете не должно быть server.conf"; fi

if [ "${SKIP_SMOKE:-0}" = "1" ]; then
  echo "Smoke: пропущен (SKIP_SMOKE=1)"
elif command -v xvfb-run >/dev/null 2>&1; then
  set +e
  LAMPA_SERVER_CONF="$(mktemp -u)" timeout 20 xvfb-run -a "$DIR/lampa" --no-sandbox --disable-gpu >/tmp/lampa-smoke.log 2>&1
  rc=$?
  set -e
  if [ "$rc" -ne 124 ]; then
    echo "--- smoke log:"; tail -30 /tmp/lampa-smoke.log
    fail "smoke-запуск завершился с кодом $rc (ожидался 124)"
  fi
  echo "Smoke: OK"
else
  echo "Smoke: пропущен (нет xvfb-run)"
fi

echo "Все проверки пройдены"
