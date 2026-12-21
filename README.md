# iGamepad

iPhone как геймпад для Linux-ПК. Без App Store, без рекламы, без облака — всё по локальному Wi-Fi.

- **ios/** — нативное iOS-приложение (SwiftUI, iOS 15+): экранный геймпад в стиле NVIDIA GeForce NOW overlay — два стика (левый: движение, правый: камера; мягкий отклик с малой мёртвой зоной), D-pad, ABXY, LB/RB/LT/RT, Back/Guide/Start; настраиваемая раскладка (перетаскивание элементов), прозрачность, вибрация игры (CoreHaptics) и отклик кнопок; автопоиск ПК по UDP-broadcast, ручной ввод IP.
- **pc/igamepad_server.py** — сервер для Linux (чистый Python 3, без зависимостей): принимает пакеты по UDP и создаёт через `/dev/uinput` виртуальный **Xbox 360-геймпад** (`045e:028e`) — его видят SDL, Wine/Proton и нативные игры.
- **.github/workflows/build.yml** — сборка неподписанного `.ipa` на macOS-раннере GitHub Actions (артефакт `iGamepad-ipa`).

## Протокол

Ввод (iPhone → ПК, UDP **53534**, little-endian, 22 байта):

| поле | тип | описание |
|---|---|---|
| magic | 4 байта | `IGP1` |
| seq | u32 | счётчик пакетов |
| buttons | u32 | биты: 0 A, 1 B, 2 X, 3 Y, 4 LB, 5 RB, 6 LT, 7 RT, 8 Back, 9 Start, 10 Guide, 11 L3, 12 R3, 13 D-Up, 14 D-Down, 15 D-Left, 16 D-Right |
| lx, ly, rx, ry | i16 | стики: x вправо +, y вниз + |
| lt, rt | u8 | триггеры 0..255 |

Beacon (ПК → iPhone, UDP broadcast **53536**, раз в секунду): `IGP1 <ip> <port>\n`.

ACK (ПК → iPhone, unicast-ответ на каждый входной пакет, с того же порта 53534): `IGP2\n`. Плашка в приложении зелёная, только пока приходят ACK; если ответов нет 2.5 с — красная «нет ответа».

Rumble (ПК → iPhone, unicast на порт отправителя, при изменении и каждые 0.5 с пока активно): `IGP3 <strong> <weak>\n`, силы 0..255. Сервер получает force-feedback от игры через uinput (`FF_RUMBLE`, виртуальный пад рекламирует `EV_FF`/`FF_RUMBLE`) и пересылает на телефон; приложение воспроизводит вибрацию через CoreHaptics (Taptic Engine), авто-стоп через 1.5 с без обновлений.

## ПК (Arch Linux)

```bash
./pc/igamepad_server.py                # режим геймпада (по умолчанию)
./pc/igamepad_server.py --mode mouse   # запасной режим: стик = мышь, A = ЛКМ, dpad = стрелки, X/Y = Q/E, Back/Start = Esc
./pc/igamepad_server.py --verbose      # логировать входящие пакеты
```

Сервер печатает свой IP — он же автоматически попадёт в приложение (или введи вручную в настройках: тап по плашке сверху).
Остановить: `Ctrl+C`. При выходе виртуальное устройство удаляется.

Требования: доступ к `/dev/uinput` (проверка: `test -r /dev/uinput && echo ok`). Для устройств с тегом `uaccess` udev сам выдаёт ACL на время сессии; виртуальный геймпад получает `ID_INPUT_JOYSTICK=1` и доступен играм.

Проверка, что устройство появилось: `grep -A5 "X-Box 360" /proc/bus/input/devices`.

## iPhone

1. Скачай `iGamepad.ipa` со страницы релиза **iGamepad v1.0**: https://github.com/besiple/gamepad/releases/download/v1.0/iGamepad.ipa (или из артефакта `iGamepad-ipa` последнего запуска workflow **build-ipa** во вкладке Actions).
2. Установи `iGamepad.ipa` своим способом сайдлоада (подпись/сертификат).
3. Запусти сервер на ПК, открой приложение на iPhone (оба в одной Wi-Fi сети). При первом запуске разреши «Локальная сеть».
4. Плашка сверху: зелёная — ПК найден и отвечает; красная — нет ответа (проверь IP/фаервол); тап по плашке — ручной ввод IP.

## Сборка IPA вручную / в CI

Workflow `.github/workflows/build.yml` делает всё сам при push в `main` (XcodeGen → xcodebuild без подписи → PlistBuddy → zip Payload → артефакт `iGamepad-ipa`).
Локально на macOS: `cd ios && xcodegen generate && open iGamepad.xcodeproj`.

## Заметки

- `The Walking Dead: Season Two` (Steam appid 261030) имеет **Full controller support** — виртуальный Xbox-геймпад подходит.
- Если геймпад не виден в игре через Proton: проверь `/proc/bus/input/devices` во время работы сервера и попробуй `--mode mouse`.
- Firewall: разреши входящий UDP 53534 и 53536 (53536 — только приём broadcast, обычно не требуется).
