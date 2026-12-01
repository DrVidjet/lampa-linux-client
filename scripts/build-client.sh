#!/bin/sh
# Собирает клиент Lampa/lampac для Linux: NW.js + экран ввода сервера при первом запуске.
# Переменные: NWJS_VER, ARCH (linux-x64|linux-arm64), OUT.
set -eu

NWJS_VER="${NWJS_VER:-0.121.0}"
ARCH="${ARCH:-linux-x64}"
OUT="${OUT:-$(pwd)/lampa-client}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ICON_DIR="$SCRIPT_DIR/../assets"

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
  "version": "1.0.0",
  "main": "index.html",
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

cat > "$OUT/app/index.html" <<'EOF'
<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<title>Lampa</title>
<style>
  html,body{margin:0;height:100%;background:#15171a;color:#e8e8e8;font:16px/1.4 system-ui,sans-serif}
  #wrap{height:100%;display:flex;align-items:center;justify-content:center}
  .box{width:min(560px,90vw);background:#1d2024;border:1px solid #2c3137;border-radius:14px;padding:28px 30px}
  h1{margin:0 0 6px;font-size:22px;font-weight:600}
  p{margin:0 0 16px;color:#9aa3ad;font-size:14px}
  input{width:100%;box-sizing:border-box;padding:12px 14px;border-radius:9px;border:1px solid #343a41;background:#121417;color:#fff;font-size:16px}
  input:focus{outline:none;border-color:#4f8ef7}
  button{margin-top:14px;width:100%;padding:12px;border:0;border-radius:9px;background:#4f8ef7;color:#fff;font-size:16px;cursor:pointer}
  button:hover{background:#3d7ce6}
  #err{color:#ff6b6b;font-size:13px;margin-top:10px;min-height:16px}
  #loading{height:100%;display:flex;align-items:center;justify-content:center;color:#9aa3ad}
</style>
</head>
<body>
<div id="wrap" hidden>
  <div class="box">
    <h1>Подключение к серверу</h1>
    <p>Введите адрес вашего сервера Lampa / lampac.</p>
    <input id="url" placeholder="https://example.com" autofocus autocomplete="off" spellcheck="false">
    <button id="go">Подключиться</button>
    <div id="err"></div>
  </div>
</div>
<div id="loading">Загрузка…</div>
<script>
(function () {
  var fs = null, conf = window.process && window.process.env ? window.process.env.LAMPA_SERVER_CONF : '';
  try { fs = require('fs'); } catch (e) {}
  function norm(u) {
    u = (u || '').trim();
    if (!/^https?:\/\//i.test(u)) u = 'https://' + u;
    return u.replace(/\/+$/, '') + '/';
  }
  function valid(u) { return /^https?:\/\/[^\/\s]+/i.test(u); }
  function open(u) {
    document.getElementById('loading').hidden = false;
    document.getElementById('wrap').hidden = true;
    location.replace(u);
  }
  var saved = '';
  try { if (conf && fs && fs.existsSync(conf)) saved = fs.readFileSync(conf, 'utf8').trim(); } catch (e) {}
  if (saved && valid(saved)) { open(saved); return; }

  document.getElementById('loading').hidden = true;
  document.getElementById('wrap').hidden = false;
  var input = document.getElementById('url'), err = document.getElementById('err');
  function connect() {
    var u = norm(input.value);
    if (!valid(u)) { err.textContent = 'Некорректный адрес'; return; }
    try { if (conf && fs) fs.writeFileSync(conf, u); } catch (e) {}
    try { localStorage.setItem('lampa_server', u); } catch (e) {}
    open(u);
  }
  input.addEventListener('keydown', function (e) { if (e.key === 'Enter') connect(); });
  document.getElementById('go').addEventListener('click', connect);
})();
</script>
</body>
</html>
EOF

echo "==> Иконка"
if [ -f "$ICON_DIR/lampa.png" ]; then
  cp "$ICON_DIR/lampa.png" "$OUT/app/icon.png"
  cp "$ICON_DIR/lampa.png" "$OUT/lampa.png"
else
  echo "WARN: нет assets/lampa.png, ярлык будет без иконки" >&2
fi

echo "==> Лаунчер и ярлык"
cat > "$OUT/lampa" <<EOF
#!/bin/sh
# Lampa-клиент (NW.js). Первый запуск спросит адрес сервера.
# Сменить сервер: lampa --set-server https://example.com
HERE="\$(cd "\$(dirname "\$0")" && pwd)"
CONF="\${LAMPA_SERVER_CONF:-\${XDG_CONFIG_HOME:-\$HOME/.config}/lampa-linux-client/server.conf}"
case "\${1:-}" in
  --set-server)
    shift
    [ -n "\${1:-}" ] || { echo "usage: \$0 --set-server https://example.com" >&2; exit 2; }
    mkdir -p "\$(dirname "\$CONF")"
    printf '%s\n' "\$1" | sed 's#/*\$#/#' > "\$CONF"
    echo "Сервер: \$(cat "\$CONF")"
    exit 0 ;;
esac
if [ ! -s "\$CONF" ] && [ -n "\${LAMPA_SERVER:-}" ]; then
  mkdir -p "\$(dirname "\$CONF")"
  printf '%s\n' "\$LAMPA_SERVER" | sed 's#/*\$#/#' > "\$CONF"
fi
mkdir -p "\$(dirname "\$CONF")" 2>/dev/null || true
export LAMPA_SERVER_CONF="\$CONF"
exec "\$HERE/nwjs/$NW_NAME" "\$HERE/app" \\
  --disable-devtools \\
  --ozone-platform-hint=auto \\
  "\$@"
EOF
chmod +x "$OUT/lampa"

# иконка: копируется в build-client.sh; дублировать не нужно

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
- запуск: $OUT/lampa (при первом запуске спросит адрес сервера)
- сменить сервер: $OUT/lampa --set-server https://example.com
- ярлык: $OUT/install.sh
- прокси: добавь в lampa --proxy-server="socks5://host:port"
Собрано $(date -u +%Y-%m-%dT%H:%MZ), NW.js $NWJS_VER, $ARCH
EOF

echo "==> Готово: $OUT"
"$NW_BIN" --version 2>/dev/null || true
