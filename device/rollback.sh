#!/bin/sh
# rollback.sh — вернуть стоковый pilot_default_config.json.
#
# Файл лежит рядом с этим скриптом, поэтому достаточно:
#     /usrdata/opt/var/cfg_backup_min_<число>/rollback.sh
# Скрипт кладёт оригинал на место, печатает md5 (должен совпасть с
# afb5162ac787a0763bbb458e7fd17f60) и перезапускает pilot через runsv.

D=$(dirname "$0")
SRC="$D/pilot_default_config.json"
DST=/usrdata/pilot/conf/pilot_default_config.json

if [ ! -f "$SRC" ]; then
    echo "нет оригинала: $SRC" >&2
    exit 1
fi

cp "$SRC" "$DST"
echo "восстановлен: $(md5sum "$DST")"

/usrdata/opt/bin/pilot-restart.sh
