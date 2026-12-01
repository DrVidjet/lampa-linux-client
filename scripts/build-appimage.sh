#!/bin/sh
# Собирает AppImage из готовой портативной папки.
# Переменные: PORTABLE, DIST, VERSION, ARCH_LABEL (x86_64|aarch64).
set -eu

PORTABLE="${PORTABLE:-$(pwd)/lampa-portable}"
DIST="${DIST:-$(pwd)/dist}"
VERSION="${VERSION:-1.4.1}"
ARCH_LABEL="${ARCH_LABEL:-$(uname -m)}"

case "$ARCH_LABEL" in
  x86_64|aarch64) ;;
  *) echo "ERROR: ARCH_LABEL должен быть x86_64 или aarch64" >&2; exit 1 ;;
esac

[ -x "$PORTABLE/lampa" ] || { echo "ERROR: нет $PORTABLE/lampa" >&2; exit 1; }
case "$DIST" in ""|"/"|".") echo "ERROR: недопустимый DIST=$DIST" >&2; exit 1 ;; esac

NW_BIN=""
for c in "$PORTABLE/nwjs/nwjs" "$PORTABLE/nwjs/nw"; do
  [ -x "$c" ] && NW_BIN="$c" && break
done
[ -n "$NW_BIN" ] || { echo "ERROR: нет бинарника NW.js" >&2; exit 1; }
NW_NAME="$(basename "$NW_BIN")"

APPDIR="$DIST/AppDir"
rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin"

echo "==> AppDir"
cp -a "$PORTABLE/nwjs" "$APPDIR/usr/bin/nwjs"
cp -a "$PORTABLE/app"  "$APPDIR/usr/bin/app"
cp "$PORTABLE/lampa.png" "$APPDIR/lampa.png"
cp "$PORTABLE/lampa.png" "$APPDIR/.DirIcon"
chmod -R a+rX "$APPDIR"

cat > "$APPDIR/lampa.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Lampa
Comment=Онлайн-кинотеатр Lampa (NW.js)
Exec=lampa
Icon=lampa
Terminal=false
Categories=AudioVideo;Player;
EOF

cat > "$APPDIR/AppRun" <<EOF
#!/bin/sh
HERE="\$(dirname "\$(readlink -f "\$0")")"
exec "\$HERE/usr/bin/nwjs/$NW_NAME" "\$HERE/usr/bin/app" \\
  --disable-devtools \\
  --ozone-platform-hint=auto \\
  "\$@"
EOF
chmod +x "$APPDIR/AppRun"

echo "==> appimagetool ($ARCH_LABEL)"
TOOL="$DIST/appimagetool-$ARCH_LABEL.AppImage"
curl -fL --retry 3 -o "$TOOL" \
  "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-$ARCH_LABEL.AppImage"
chmod +x "$TOOL"

OUTFILE="$DIST/Lampa-$VERSION-$ARCH_LABEL.AppImage"
rm -f "$OUTFILE"
ARCH="$ARCH_LABEL" "$TOOL" --appimage-extract-and-run --no-appstream "$APPDIR" "$OUTFILE"
chmod +x "$OUTFILE"

echo "==> Готово: $OUTFILE ($(du -h "$OUTFILE" | cut -f1))"
