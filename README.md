# Lampa Linux Client

Портативная Lampa для Linux на NW.js: собирает Linux-клиент из официальной
Windows-сборки Lampa и Linux-рантайма NW.js, упаковывает в `tar.gz` и AppImage.

## Что внутри

| Компонент | Источник |
|---|---|
| Lampa | [yumata/lampa](https://github.com/yumata/lampa) `lampa-portable.zip` (v1.4.1) |
| Рантайм | [NW.js](https://dl.nwjs.io/) (linux-x64 / linux-arm64) |
| Кодеки | [nwjs-ffmpeg-prebuilt](https://github.com/nwjs-ffmpeg-prebuilt/nwjs-ffmpeg-prebuilt) (проприетарный ffmpeg) |

Скрипты только скачивают и упаковывают чужие сборки; сам код Lampa не входит
в репозиторий.

## Сборка

```sh
# портативная папка (lampa-portable/)
./scripts/build-portable.sh

# другая архитектура / версии
ARCH=linux-arm64 ./scripts/build-portable.sh
LAMPA_VER=1.4.1 NWJS_VER=0.121.0 ./scripts/build-portable.sh

# AppImage (нужен готовый lampa-portable/)
./scripts/build-appimage.sh
```

Скриптам нужны `curl` и `bsdtar` (`libarchive-tools` в Debian/Ubuntu,
`bsdtar` в Fedora, `libarchive` в Arch).

## Запуск

```sh
./lampa-portable/lampa
```

Прокси: в файле `lampa` добавить `--proxy-server="socks5://host:port"`.

AppImage:

```sh
chmod +x Lampa-*.AppImage
./Lampa-*.AppImage
```

## Тесты

```sh
./scripts/test-portable.sh        # структура + версия NW.js + smoke под Xvfb
```

CI (`.github/workflows/ci.yml`) собирает и прогоняет тесты на Ubuntu 22.04,
Ubuntu 24.04 и в контейнерах Debian 12, Fedora, Arch Linux.

## Релизы

Тег `v*` запускает `.github/workflows/release.yml`: собираются
`tar.gz` и AppImage для `x86_64` и `aarch64`, затем публикуется GitHub Release.

```sh
git tag v1.4.1 && git push origin v1.4.1
```

## Ограничения

- Официальная portable-сборка Lampa — **v1.4.1 (2022)**, интерфейс старый.
- NW.js работает через X11/XWayland; на чистом Wayland возможны артефакты.
- AppImage собирается на Ubuntu 24.04; проверяйте на своей системе.

## Лицензия

MIT — только для скриптов репозитория. Lampa, NW.js и ffmpeg имеют собственные
лицензии.
