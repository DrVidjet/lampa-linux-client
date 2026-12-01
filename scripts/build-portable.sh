#!/bin/sh
# Собирает портативную Lampa для Linux (NW.js).
# Переменные: LAMPA_VER, NWJS_VER, ARCH (linux-x64|linux-arm64), OUT.
set -eu

LAMPA_VER="${LAMPA_VER:-1.4.1}"
NWJS_VER="${NWJS_VER:-0.121.0}"
ARCH="${ARCH:-linux-x64}"
OUT="${OUT:-$(pwd)/lampa-portable}"

case "$OUT" in
  ""|"/"|".") echo "ERROR: недопустимый OUT=$OUT" >&2; exit 1 ;;
esac
case "$ARCH" in
  linux-x64|linux-arm64) ;;
  *) echo "ERROR: ARCH должен быть linux-x64 или linux-arm64" >&2; exit 1 ;;
esac

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: нужен $1" >&2; exit 1; }; }
need curl; need bsdtar

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK"

echo "==> Lampa v$LAMPA_VER"
curl -fL --retry 3 -C - -o "lampa-$LAMPA_VER.zip" \
  "https://github.com/yumata/lampa/releases/download/v$LAMPA_VER/lampa-portable.zip"

echo "==> NW.js v$NWJS_VER ($ARCH)"
curl -fL --retry 3 -C - -o "nwjs-$NWJS_VER.tar.gz" \
  "https://dl.nwjs.io/v$NWJS_VER/nwjs-v$NWJS_VER-$ARCH.tar.gz"

echo "==> nwjs-ffmpeg v$NWJS_VER ($ARCH)"
curl -fL --retry 3 -C - -o "nwjs-ffmpeg-$NWJS_VER.zip" \
  "https://github.com/nwjs-ffmpeg-prebuilt/nwjs-ffmpeg-prebuilt/releases/download/$NWJS_VER/$NWJS_VER-$ARCH.zip"

rm -rf "$OUT"
mkdir -p "$OUT/app"
echo "==> Распаковка приложения"
bsdtar -xf "lampa-$LAMPA_VER.zip" -C "$OUT/app"

echo "==> Чистка Windows-файлов"
rm -rf "$OUT/app/locales" "$OUT/app/swiftshader" 2>/dev/null || true
rm -f "$OUT/app"/*.bin "$OUT/app"/*.dat "$OUT/app"/*.dll "$OUT/app"/*.exe \
      "$OUT/app"/*.log "$OUT/app"/*.pak "$OUT/app/vk_swiftshader_icd.json" 2>/dev/null || true

echo "==> Распаковка рантайма"
bsdtar -xf "nwjs-$NWJS_VER.tar.gz" -C "$OUT"
if [ -d "$OUT/nwjs-v$NWJS_VER-$ARCH" ]; then
  rm -rf "$OUT/nwjs"
  mv "$OUT/nwjs-v$NWJS_VER-$ARCH" "$OUT/nwjs"
fi

echo "==> ffmpeg с проприетарными кодеками"
mkdir -p "$OUT/nwjs/lib"
bsdtar -xf "nwjs-ffmpeg-$NWJS_VER.zip" -C "$OUT/nwjs/lib"
find "$OUT/nwjs/lib" -maxdepth 2 -name 'libffmpeg.so*' | while read -r f; do
  [ "$f" = "$OUT/nwjs/lib/libffmpeg.so" ] || cp -f "$f" "$OUT/nwjs/lib/"
done

# права на чтение/запуск для всех (в tar их сохранит и другой пользователь)
chmod -R a+rX "$OUT/nwjs"

NW_BIN=""
for c in "$OUT/nwjs/nwjs" "$OUT/nwjs/nw"; do
  [ -x "$c" ] && NW_BIN="$c" && break
done
[ -n "$NW_BIN" ] || { echo "ERROR: не найден бинарник NW.js" >&2; ls -la "$OUT/nwjs" >&2; exit 1; }
NW_NAME="$(basename "$NW_BIN")"

echo "==> Лаунчер и ярлык"
cp "$OUT/app/frame/icon.png" "$OUT/lampa.png"

cat > "$OUT/lampa" <<EOF
#!/bin/sh
# Портативная Lampa (NW.js). Прокси: добавь --proxy-server="socks5://host:port"
HERE="\$(cd "\$(dirname "\$0")" && pwd)"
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
Comment=Онлайн-кинотеатр Lampa (NW.js)
Exec=lampa
Icon=lampa
Terminal=false
Categories=AudioVideo;Player;
EOF

cat > "$OUT/install.sh" <<'EOF'
#!/bin/sh
# Устанавливает ярлык текущего пользователя на эту копию Lampa.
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
Lampa portable для Linux
- запуск: $OUT/lampa
- ярлык: $OUT/install.sh
- прокси: открой файл lampa и добавь --proxy-server="socks5://host:port"
Собрано $(date -u +%Y-%m-%dT%H:%MZ), Lampa $LAMPA_VER, NW.js $NWJS_VER, $ARCH
EOF

echo "==> Готово: $OUT"
"$NW_BIN" --version 2>/dev/null || true
