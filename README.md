# Lampa Linux Client

Клиент Lampa/lampac для Linux на NW.js. При первом запуске спрашивает адрес
сервера, сохраняет его и открывает Lampa; авторизацию (вход по паролю) и
балансеры отдаёт сам lampac.

## Как работает

1. Запуск `./lampa` → окно «Подключение к серверу».
2. Вводишь адрес (например `https://media.example.com`) → настройка всегда
   пишется в `~/.config/lampa-linux-client/server.conf` (или в
   `$XDG_CONFIG_HOME/lampa-linux-client/server.conf`).
3. Открывается сервер: Lampa подтягивает `lampainit.js`, балансеры и экран
   «Вход по паролю» (accsdb), как в Android-приложении.
4. Сервер сам подставляет TorrServer (`/ts/`) и парсер — вручную ничего
   настраивать не нужно.

Сменить сервер:

```sh
./lampa --set-server https://media.example.com
```

## Сборка

```sh
./scripts/build-client.sh          # → lampa-client/
ARCH=linux-arm64 ./scripts/build-client.sh
./scripts/build-appimage.sh        # → dist/Lampa-<ver>-<arch>.AppImage
```

Нужны `curl` и `bsdtar` (`libarchive-tools` в Debian/Ubuntu, `bsdtar` в Fedora,
`libarchive` в Arch).

## Ярлык

```sh
./lampa-client/install.sh
```

Копирует `.desktop` в `~/.local/share/applications/` с абсолютными `Exec`/`Icon`.

## Тесты

```sh
./scripts/test-client.sh
```

Проверяет структуру, `--set-server`, отсутствие предустановленного сервера и
делает smoke-запуск под Xvfb.

CI (`.github/workflows/ci.yml`) собирает и тестирует на Ubuntu 22.04, Ubuntu
24.04 и в контейнерах Debian 12, Fedora, Arch Linux.

## Релизы

Тег `v*` запускает `.github/workflows/release.yml`: `tar.gz` и AppImage для
`x86_64` и `aarch64`, затем GitHub Release.

```sh
git tag v1.0.0 && git push origin v1.0.0
```

## Ограничения

- Нужен доступ к серверу lampac; без него источников и авторизации не будет.
- NW.js работает через X11/XWayland; на чистом Wayland возможны артефакты.
- AppImage собран на Ubuntu 24.04.

## Структура

```
scripts/build-client.sh     сборка клиента (NW.js + оболочка)
scripts/build-appimage.sh   упаковка AppImage
scripts/test-client.sh      проверки и smoke
assets/lampa.png            иконка
```

## Лицензия

MIT — только для скриптов и оболочки. Lampa, NW.js и ffmpeg имеют собственные
лицензии.
