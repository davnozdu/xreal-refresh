# xreal-refresh — 120 Гц на очках XREAL, подключённых к маку

[![GitHub Sponsors](https://img.shields.io/badge/GitHub%20Sponsors-%D0%BE%D1%82%20%245-EA4AAA?labelColor=24292f&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/davnozdu) [![PayPal](https://img.shields.io/badge/PayPal-%D0%BF%D0%BE%D0%B4%D0%B4%D0%B5%D1%80%D0%B6%D0%B0%D1%82%D1%8C%20%D0%BF%D1%80%D0%BE%D0%B5%D0%BA%D1%82-00457C?labelColor=0070ba&logo=paypal&logoColor=white)](https://paypal.me/davnozdu) [![ЮMoney](https://davnozdu.github.io/support/badges/yoomoney.svg)](https://yoomoney.ru/to/41001241988579)

Две независимые части, решающие одну задачу: очки работают на 120 Гц, а не падают
на 60, и частота переключается из меню лаунчера.

```
mac/     демон на маке: держит нужную частоту на внешнем экране (displayplacer)
device/  правки на очках: пункт меню «Refresh Rate», конфиг pilot, скрипт рестарта
docs/    почему macOS не даёт 120 и как это обойти через EDID
```

## Почему это вообще нужно

Тайминг выбирает **хост**, очки только объявляют возможности в EDID. У очков в EDID
не выставлен флаг «preferred timing», поэтому macOS для внешнего экрана берёт свои
60 Гц и не показывает высокие частоты в Настройках. Отсюда два пути:

1. **демон на маке** (работает уже) — переключает режим через `displayplacer`,
   с откатом 120 → 90 → 60, если хост не тянет;
2. **EDID на очках** (спроектировано, не применено) — объявить 120 родным режимом,
   тогда любой хост стартует с него сам: `docs/edid-120-default.md`.

## Установка на маке

```sh
cp mac/xreal-refresh.sh ~/bin/ && chmod +x ~/bin/xreal-refresh.sh
cp mac/com.davnozdu.xreal-refresh.plist ~/Library/LaunchAgents/
mkdir -p ~/.config && echo 'RATE=120' > ~/.config/xreal-refresh.conf
launchctl load -w ~/Library/LaunchAgents/com.davnozdu.xreal-refresh.plist
```

Демон автоматически выбирает экран с XREAL или NREAL в поле `Type` и читает
только его режимы. Если macOS показывает общее название или подключены две
пары очков, добавьте в `~/.config/xreal-refresh.conf` строку `SCREEN_ID=UUID`,
подставив значение `Persistent screen id` из `displayplacer list` для очков.
При отсутствии совпадения демон пропустит переключение.

Проверка: `tail -f ~/Library/Logs/xreal-refresh.log`, затем вручную поставить 60 Гц
(`displayplacer ... hz:60 ...`) — демон вернёт 120 в течение 15 с.

Зависимость: `brew install displayplacer`. `sshpass` нужен только для чтения
выбора из меню лаунчера (`/usrdata/opt/var/refresh.conf`); без него демон работает
на локальном конфиге.

## Как это работает

```
каждые 15 с
  раз в минуту: забрать RATE из /usrdata/opt/var/refresh.conf на очках (по SSH)
  спросить displayplacer list, какие частоты предлагает macOS внешнему экрану
  выбрать: желаемая -> 120 -> 90 -> 60
  если текущая не та — переключить, сохранив встроенный экран как есть
  если displayplacer вернул ошибку — записать RATE=60 и откатиться
```

`launchd` держит скрипт через `KeepAlive` (цикл внутри), а не `StartInterval`:
проверено, что `StartInterval` схлопывается и подтормаживает. И PATH в агенте
минимальный — `/opt/homebrew/bin` прописан в скрипте, иначе `displayplacer`
молча не находится.

## Очки: пункт меню и конфиг

```
пункт меню      /usrdata/opt/bin/refresh.sh  (цикл 120 -> 90 -> 60 -> 120)
                регистрация: /usrdata/opt/packages/refresh/app.conf
конфиг pilot    device/pilot_default_config.min.json  (36 ужатых таймеров)
рестарт pilot   device/pilot-restart.sh
откат конфига   device/rollback.sh (кладётся рядом с бэкапом)
полный дифф     device/pilot_default_config.min.diff
```

`device/pilot-restart.sh` обязателен: `kill pilot` оставляет зомби, `kill runsv`
оставляет старый pilot сиротой со старым конфигом, а «pilot, потом runsv» плодит
второй экземпляр. Рабочий порядок — в скрипте, подробности в `docs/pilot-timers-min.md`.

## Поддержать проект

Проект делается в свободное время и бесплатно. Если он сэкономил вам время — можно отблагодарить:

[![GitHub Sponsors](https://img.shields.io/badge/GitHub%20Sponsors-%D0%BE%D1%82%20%245-EA4AAA?labelColor=24292f&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/davnozdu) [![PayPal](https://img.shields.io/badge/PayPal-%D0%BF%D0%BE%D0%B4%D0%B4%D0%B5%D1%80%D0%B6%D0%B0%D1%82%D1%8C%20%D0%BF%D1%80%D0%BE%D0%B5%D0%BA%D1%82-00457C?labelColor=0070ba&logo=paypal&logoColor=white)](https://paypal.me/davnozdu) [![ЮMoney](https://davnozdu.github.io/support/badges/yoomoney.svg)](https://yoomoney.ru/to/41001241988579)

Спонсорство по желанию: код и релизы остаются открытыми для всех.
