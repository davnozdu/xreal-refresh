# Минимальные таймеры интерфейса pilot (XREAL One)

Статус: **применено** 30.11.2026. Конфиг пропатчен, pilot перезапущен, картинка идёт.

## Что сделано

```
файл:     /usrdata/pilot/conf/pilot_default_config.json
было:     md5 afb5162ac787a0763bbb458e7fd17f60  (стоковый)
стало:    md5 406cbc66079300c850e5c69bc31e404d  (31 157 байт)
изменено: 36 значений в 36 строках, структура JSON не тронута
```

Проверено после применения: JSON валиден, pilot поднялся (pid 31360, состояние S, один
экземпляр), `fps=120`, `1920x1080`, ошибки линка `l0/l1 = 0`.

## Бэкап и откат

```
бэкап:     /usrdata/opt/var/cfg_backup_min_1800835991/
           ├── pilot_default_config.json   (стоковый, md5 afb5162a…)
           ├── md5.txt
           └── rollback.sh

откат:     /usrdata/opt/var/cfg_backup_min_1800835991/rollback.sh
```

`rollback.sh` кладёт стоковый файл на место, печатает md5 и перезапускает pilot.
Копии также лежат на маке: `~/Downloads/xrealfirm/cfgwork/{orig.json,min.json,min.diff}`.

## Что изменено

| ключ | было | стало | что даёт |
|---|---|---|---|
| `toggle_transition_duration_ms` | 1000 | 150 | переключение 2D/3D: 1 с -> 150 мс |
| `depth_transition_duration_ms` | 500 | 150 | смена глубины |
| `fov_factor_transition_duration_ms` | 500 | 150 | смена FOV |
| `pupil_level_transition_duration_ms` | 300 | 100 | смена IPD |
| `recenter_transition_duration_ms` | 500 | 150 | анимация recenter |
| `recenter_duration_ms` | 800 | 250 | сам recenter |
| `gesture_pinch_activation_time_ms` | 300 | 80 | срабатывание пинча |
| `home_long_press_duration_sec` | 1.8 | 0.8 | «домой» долгим пинчем |
| `menu_show_delay_sec` | 0.05 | 0.02 | появление меню |
| `navigation_tip_show_delay_ms` | 400 | 100 | подсказка навигации |
| `text_ui_move_speed` | 80 | 160 | скорость листания меню (больше = быстрее) |
| `fading_time_up` | 2500 | 400 | авт. яркость: вверх |
| `fading_time_down` | 1000 | 300 | авт. яркость: вниз |
| `fading_interval_up` | 1800 | 400 | пауза между шагами вверх |
| `fading_interval_down` | 1500 | 400 | пауза между шагами вниз |
| `handover_duration` | 3000 | 500 | перехват ручной яркости |
| `double_click_time` | 0.3 | 0.2 | окно двойного клика |
| `press_repeat_interval` | 0.5 | 0.1 | автоповтор кнопки |
| `ec_press_continue_interval` | 0.5 | 0.1 | удержание кнопки EC |
| `press_time` | 1 | 0.5 | порог долгого нажатия |
| `error_delay` | 20.0 | 5.0 | задержка «нет сигнала» (DP) |
| `boot_wait_time1` | 0.25 | 0.05 | пауза на boot-пути OSD |
| `boot_wait_time2` | 7 | 1 | вторая пауза на boot-пути OSD |
| `open_last_time` | 0.2 | 0.05 | закрытие/открытие экрана (fade) |
| `close_last_time` | 0.5 | 0.1 | то же в другую сторону |
| `hand_control_suspend_timeout` | 5 | 2 | пауза до усыпления управления рукой |
| `time_out` | 3.6 | 1.5 | таймаут колеса прокрутки |
| `palm_static_time` | 0.1 | 0.05 | задержка «ладонь стоит» |
| `no_hand_duration_sec` | 3.0 | 1.5 | нет руки -> выход из активного режима |
| `quit_active_state_delay_sec` | 1.5 | 0.5 | задержка выхода |
| `active_hand_static_duration_sec` | 5.0 | 1.5 | рука неподвижна -> состояние |
| `action_trigger_delay_ms` | 100 | 30 | задержка действия «палец вверх» |
| `ultra_wide_head_area_recheck_delay` | 5 | 2 | перепроверка зоны головы |
| `follow_check_rotation_time_interval` | 30 | 5 | проверка поворота головы (follow) |
| `hover_check_rotation_time_interval` | 30 | 5 | проверка поворота (hover) |
| `video_in_start_time_interval` | 0.1 | 0.02 | интервал старта видео |

## Почему именно такие значения

Ставили минимум, при котором элемент интерфейса ещё работает:

```
переходы flinger        150 мс вместо 500–1000 — ниже 100 глаз начинает видеть
                        рывок, а не плавность
пинч                    80 мс — минимальная задержка, при которой жест не
                        срабатывает от случайного касания
двойной клик            0.2 с вместо 0.3 — ниже 0.15 второй клик перестаёт
                        распознаваться как двойной
долгое нажатие          0.5 с вместо 1.0 — ниже 0.3 обычное нажатие начинает
                        считаться долгим
boot_wait_time2         1 с вместо 7 — самая рискованная правка: по имени не
                        понять, ждёт ли это хост или держит OSD. Если старт с
                        хоста покажется рваным — вернуть первым делом.
```

`mouse_move_event_frequency` (125 Гц) намеренно не трогали: это частота опроса
курсора, она уже совпадает с 120-Гц панелью, понижение сделает курсор дёрганым.

## Перезапуск pilot: правильный порядок

Три способа проверены на живом устройстве, два из них ломают состояние:

```
kill pilot                -> процесс остаётся зомби (Z), runsv его не поднимает
kill runsv                -> старый pilot остаётся сиротой (ppid=1) со старым
                             конфигом, runsvdir поднимает второй экземпляр
kill pilot, потом runsv   -> runsv успевает поднять нового pilot за ~1 с, и тот
                             тоже становится сиротой
```

Рабочий порядок — в `/usrdata/opt/bin/pilot-restart.sh`:

```
1. снять runsv pilot (перестаёт плодить экземпляры)
2. снять все живые /usrdata/pilot/bin/pilot
3. дождаться, пока runsvdir поднимет пару заново
4. добить лишних, оставив только ребёнка текущего runsv
```

Проверка результата: `cmdline` должен быть ровно `/usrdata/pilot/bin/pilot` у одного
процесса. `pidof pilot` врёт — показывает и зомби с пустым cmdline.

## Правки после первого применения

```
double_click_time, press_time, press_repeat_interval, ec_press_continue_interval
    -> возвращены к стоковым значениям (0.3 / 1.0 / 0.5 / 0.5).
       С ужатыми порогами (0.2 / 0.5 / 0.1 / 0.1) одиночные нажатия уезжали
       в двойные, а удержание — в автоповтор: кнопки переставали «понимать» клики.
       Копия конфига до этой правки: cfg_backup_min_1800835991/before-keyfix.json

display.dp.error_delay
    5.0 -> 1.0 (требование владельца): надпись «нет видеосигнала» появляется
    через секунду вместо пяти. Стоковое значение было 20.0.
```

Текущий md5 применённого конфига: `59940905180296bfd6cf2c4b89c1ae7f`.

## Как откатывать по частям

Каждое значение правится одной строкой в конфиге:

```
sed -i 's/"toggle_transition_duration_ms": 150/"toggle_transition_duration_ms": 1000/' \
    /usrdata/pilot/conf/pilot_default_config.json
/usrdata/opt/bin/pilot-restart.sh
```

Полный откат — `rollback.sh` из бэкапа.
