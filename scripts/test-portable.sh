#!/bin/sh
# Проверяет собранный портативный клиент и делает smoke-запуск (если есть Xvfb).
set -eu

PORTABLE="${1:-$(pwd)/lampa-portable}"

fail() { echo "FAIL: $*" >&2; exit 1; }

[ -x "$PORTABLE/lampa" ] || fail "нет $PORTABLE/lampa"
[ -f "$PORTABLE/app/index.html" ] || fail "нет app/index.html"
[ -f "$PORTABLE/app/frame.html" ] || fail "нет app/frame.html"
[ -f "$PORTABLE/lampa.desktop" ] || fail "нет lampa.desktop"
[ -f "$PORTABLE/install.sh" ] || fail "нет install.sh"
[ -f "$PORTABLE/nwjs/lib/libffmpeg.so" ] || fail "нет libffmpeg.so"

NW_BIN=""
for c in "$PORTABLE/nwjs/nwjs" "$PORTABLE/nwjs/nw"; do
  [ -x "$c" ] && NW_BIN="$c" && break
done
[ -n "$NW_BIN" ] || fail "нет бинарника NW.js"
echo "NW.js: $("$NW_BIN" --version 2>&1 | head -1)"

# Windows-мусор не должен попасть в пакет
for pat in '*.exe' '*.dll' '*.pak'; do
  if find "$PORTABLE/app" -maxdepth 1 -name "$pat" | grep -q .; then
    fail "в app остались Windows-файлы ($pat)"
  fi
done

if command -v xvfb-run >/dev/null 2>&1; then
  set +e
  timeout 20 xvfb-run -a "$PORTABLE/lampa" --no-sandbox --disable-gpu >/tmp/lampa-smoke.log 2>&1
  rc=$?
  set -e
  if [ "$rc" -ne 124 ]; then
    echo "--- smoke log:"; tail -30 /tmp/lampa-smoke.log
    fail "smoke-запуск завершился с кодом $rc (ожидался 124 = процесс жив)"
  fi
  echo "Smoke: OK"
else
  echo "Smoke: пропущен (нет xvfb-run)"
fi

echo "Все проверки пройдены"
