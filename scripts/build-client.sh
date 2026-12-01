#!/bin/sh
# Собирает клиент Lampa/lampac для Linux: NW.js + экран ввода сервера и TorrServer.
# Переменные: NWJS_VER, ARCH (linux-x64|linux-arm64), OUT.
set -eu

NWJS_VER="${NWJS_VER:-0.121.0}"
ARCH="${ARCH:-linux-x64}"
OUT="${OUT:-$(pwd)/lampa-client}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ASSETS="$SCRIPT_DIR/../assets"

case "$OUT" in ""|"/"|".") echo "ERROR: недопустимый OUT=$OUT" >&2; exit 1 ;; esac
case "$ARCH" in linux-x64|linux-arm64) ;; *) echo "ERROR: ARCH=$ARCH" >&2; exit 1 ;; esac

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: нужен $1" >&2; exit 1; }; }
need curl; need bsdtar

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK"

echo "==> NW.js v$NWJS_VER ($ARCH)"
curl -fL --retry 3 -C - -o "nwjs-$NWJS_VER.tar.gz" \
  "https://dl.nwjs.io/v$NWJS_VER/nwjs-v$NWJS_VER-$ARCH.tar.gz"

echo "==> nwjs-ffmpeg v$NWJS_VER"
curl -fL --retry 3 -C - -o "ffmpeg-$NWJS_VER.zip" \
  "https://github.com/nwjs-ffmpeg-prebuilt/nwjs-ffmpeg-prebuilt/releases/download/$NWJS_VER/$NWJS_VER-$ARCH.zip"

rm -rf "$OUT"
mkdir -p "$OUT/app"
bsdtar -xf "nwjs-$NWJS_VER.tar.gz" -C "$OUT"
if [ -d "$OUT/nwjs-v$NWJS_VER-$ARCH" ]; then
  rm -rf "$OUT/nwjs"; mv "$OUT/nwjs-v$NWJS_VER-$ARCH" "$OUT/nwjs"
fi
mkdir -p "$OUT/nwjs/lib"
bsdtar -xf "ffmpeg-$NWJS_VER.zip" -C "$OUT/nwjs/lib"
find "$OUT/nwjs/lib" -maxdepth 2 -name 'libffmpeg.so*' | while read -r f; do
  [ "$f" = "$OUT/nwjs/lib/libffmpeg.so" ] || cp -f "$f" "$OUT/nwjs/lib/"
done
chmod -R a+rX "$OUT/nwjs"

NW_BIN=""
for c in "$OUT/nwjs/nwjs" "$OUT/nwjs/nw"; do [ -x "$c" ] && NW_BIN="$c" && break; done
[ -n "$NW_BIN" ] || { echo "ERROR: нет бинарника NW.js" >&2; exit 1; }
NW_NAME="$(basename "$NW_BIN")"

echo "==> Оболочка приложения"
cat > "$OUT/app/package.json" <<'EOF'
{
  "name": "lampa-client",
  "version": "1.1.0",
  "main": "index.html",
  "node-remote": "*://*/*",
  "window": {
    "title": "Lampa",
    "width": 1600,
    "height": 900,
    "min_width": 1000,
    "min_height": 560,
    "icon": "icon.png"
  },
  "chromium-args": "--enable-webgl --ignore-gpu-blacklist --enable-parser=aac,h264,mpegaudio --enable-demuxer=mp3,mov --enable-decoder=aac,h264,mp3"
}
EOF

cp "$ASSETS/setup.html" "$OUT/app/index.html"

echo "==> Иконка"
if [ -f "$ASSETS/lampa.png" ]; then
  cp "$ASSETS/lampa.png" "$OUT/app/icon.png"
  cp "$ASSETS/lampa.png" "$OUT/lampa.png"
else
  echo "WARN: нет assets/lampa.png, ярлык будет без иконки" >&2
fi

echo "==> Лаунчер и ярлык"
cat > "$OUT/lampa" <<EOF
#!/bin/sh
# Lampa-клиент (NW.js). Первый запуск спросит сервер и TorrServer.
# Сменить сервер: lampa --set-server https://example.com
HERE="\$(cd "\$(dirname "\$0")" && pwd)"
CONFDIR="\${XDG_CONFIG_HOME:-\$HOME/.config}/lampa-linux-client"
CONF="\${LAMPA_CONFIG:-\$CONFDIR/config.json}"
case "\${1:-}" in
  --set-server)
    shift
    [ -n "\${1:-}" ] || { echo "usage: \$0 --set-server https://example.com" >&2; exit 2; }
    mkdir -p "\$CONFDIR"
    python3 - "\$CONF" "\$1" <<'PY' 2>/dev/null || printf '%s\n' "\$1" > "\$CONFDIR/server.conf"
import json,sys
p=sys.argv[1]; u=sys.argv[2]
open(p,'w').write(json.dumps({"server":u,"ts_url":"","ts_login":"","ts_password":""},indent=2))
PY
    echo "Сервер: \$1"
    exit 0 ;;
esac
mkdir -p "\$CONFDIR" 2>/dev/null || true
export LAMPA_CONFIG="\$CONF"
export LAMPA_SERVER_CONF="\$CONFDIR/server.conf"
exec "\$HERE/nwjs/$NW_NAME" "\$HERE/app" \\
  --disable-devtools \\
  --ozone-platform-hint=auto \\
  "\$@"
EOF
chmod +x "$OUT/lampa"

cat > "$OUT/lampa.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Lampa
Comment=Клиент Lampa/lampac (NW.js)
Exec=lampa
Icon=lampa
Terminal=false
Categories=AudioVideo;Player;
EOF

cat > "$OUT/install.sh" <<'EOF'
#!/bin/sh
set -eu
DIR="$(cd "$(dirname "$0")" && pwd)"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$APPS"
sed "s|^Exec=.*|Exec=$DIR/lampa|; s|^Icon=.*|Icon=$DIR/lampa.png|" "$DIR/lampa.desktop" > "$APPS/lampa.desktop"
chmod 644 "$APPS/lampa.desktop"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" || true
echo "Ярлык: $APPS/lampa.desktop"
EOF
chmod +x "$OUT/install.sh"

cat > "$OUT/README.txt" <<EOF
Клиент Lampa/lampac для Linux
- запуск: $OUT/lampa (первый запуск спросит сервер и TorrServer)
- сменить сервер: $OUT/lampa --set-server https://example.com
- настройки: \${XDG_CONFIG_HOME:-\$HOME/.config}/lampa-linux-client/config.json
- ярлык: $OUT/install.sh
- прокси: добавь в lampa --proxy-server="socks5://host:port"
Собрано $(date -u +%Y-%m-%dT%H:%MZ), NW.js $NWJS_VER, $ARCH
EOF

echo "==> Готово: $OUT"
"$NW_BIN" --version 2>/dev/null || true
