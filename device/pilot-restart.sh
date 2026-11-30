#!/bin/sh
# pilot-restart.sh — перезапуск pilot с гарантией одного экземпляра.
#
# Грабли, собранные на живом устройстве:
#   * убить только pilot -> он остаётся зомби (Z), runsv его не поднимает;
#   * убить только runsv -> старый pilot остаётся сиротой (ppid=1) и продолжает
#     работать со СТАРЫМ конфигом, а runsvdir поднимает второй экземпляр;
#   * убить pilot, а потом runsv -> runsv успевает поднять нового pilot за ~1 с,
#     и этот новый тоже становится сиротой.
#
# Поэтому порядок: сначала runsv (перестаёт плодить), потом все pilot,
# потом добить лишних, оставив только ребёнка текущего runsv.

PATH=/usr/bin:/bin:/sbin:/usr/sbin
PILOT_BIN=/usrdata/pilot/bin/pilot

# 1) снять runsv pilot
for p in /proc/[0-9]*; do
    c=$(tr -d '\0' < "$p/cmdline" 2>/dev/null)
    [ "$c" = "runsvpilot" ] && kill -9 "${p#/proc/}" 2>/dev/null
done
sleep 1

# 2) снять все живые pilot
for p in /proc/[0-9]*; do
    c=$(tr -d '\0' < "$p/cmdline" 2>/dev/null)
    [ "$c" = "$PILOT_BIN" ] && kill -9 "${p#/proc/}" 2>/dev/null
done
sleep 3

# 3) оставить только ребёнка текущего runsv
RUNSV=""
for p in /proc/[0-9]*; do
    c=$(tr -d '\0' < "$p/cmdline" 2>/dev/null)
    [ "$c" = "runsvpilot" ] && RUNSV="${p#/proc/}"
done

if [ -n "$RUNSV" ]; then
    for p in /proc/[0-9]*; do
        st=$(cat "$p/stat" 2>/dev/null) || continue
        ppid=$(echo "$st" | awk '{print $4}')
        c=$(tr -d '\0' < "$p/cmdline" 2>/dev/null)
        if [ "$c" = "$PILOT_BIN" ] && [ "$ppid" != "$RUNSV" ]; then
            kill -9 "${p#/proc/}" 2>/dev/null
        fi
    done
fi

sleep 1
N=$(pidof pilot 2>/dev/null | wc -w)
echo "pilot: [$(pidof pilot 2>/dev/null)]  экземпляров: $N  runsv: ${RUNSV:-нет}"
