#!/bin/bash
# xreal-refresh.sh — держит нужную частоту на очках XREAL (внешний экран мака).
#
# Зачем: macOS не даёт выставить высокую частоту внешнего экрана из GUI и после
# каждого переподключения возвращается на 60 Гц, потому что в EDID очков не
# выставлен флаг "preferred timing".
#
# Логика одного прохода:
#   1. желаемая частота из ~/.config/xreal-refresh.conf (по умолчанию 120);
#   2. что macOS реально предлагает внешнему экрану;
#   3. если желаемой нет — спускаемся 120 -> 90 -> 60 (первая доступная);
#   4. если частота уже нужная — тихо выходим.
#
# Запуск:
#   xreal-refresh.sh            один проход (ручная проверка)
#   xreal-refresh.sh --daemon   цикл с паузой 15 с (так его держит launchd)

CONF="$HOME/.config/xreal-refresh.conf"
LOG="$HOME/Library/Logs/xreal-refresh.log"
DESIRED_DEFAULT=120
INTERVAL=15
RES="1920x1080"

# Желаемую частоту можно задать пунктом меню «Refresh Rate» в лаунчере на очках:
# он пишет /usrdata/opt/var/refresh.conf, демон забирает его по SSH раз в минуту.
# Если очки недоступны (не подключены / другой хост) — работает локальный конфиг.
REMOTE_HOST=root@169.254.1.1
REMOTE_CONF=/usrdata/opt/var/refresh.conf
REMOTE_PASS="$HOME/.xreal_pass"
REMOTE_EVERY=4          # каждый 4-й цикл по 15 с = раз в минуту

# launchd даёт минимальный PATH (/usr/bin:/bin:/usr/sbin:/sbin), а displayplacer
# живёт в /opt/homebrew/bin — без этого демон молча ничего не находил
PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
DP=$(command -v displayplacer 2>/dev/null)
[ -z "$DP" ] && DP="/opt/homebrew/bin/displayplacer"

mkdir -p "$(dirname "$CONF")" "$(dirname "$LOG")" 2>/dev/null

save_rate() {
    local tmp
    tmp=$(mktemp "$CONF.XXXXXX") || return 1
    {
        if [ -r "$CONF" ]; then grep -v '^[[:space:]]*RATE[[:space:]]*=' "$CONF"; fi
        printf 'RATE=%s\n' "$1"
    } > "$tmp" && mv "$tmp" "$CONF" || { rm -f "$tmp"; return 1; }
}

log() {
    if [ -f "$LOG" ] && [ "$(stat -f%z "$LOG" 2>/dev/null || echo 0)" -gt 262144 ]; then
        tail -c 131072 "$LOG" > "$LOG.tmp" 2>/dev/null && mv "$LOG.tmp" "$LOG"
    fi
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"
}

read_remote() {
    # забирает выбор из меню лаунчера на очках; ошибки глушим — это необязательный путь
    local v
    [ -r "$REMOTE_PASS" ] || return 0
    command -v sshpass >/dev/null 2>&1 || return 0
    v=$(sshpass -p "$(cat "$REMOTE_PASS" 2>/dev/null)" ssh \
            -o ConnectTimeout=2 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
            -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa \
            -o LogLevel=ERROR "$REMOTE_HOST" "cat $REMOTE_CONF 2>/dev/null" 2>/dev/null \
        | sed -n 's/^[[:space:]]*RATE[[:space:]]*=[[:space:]]*\([0-9][0-9]*\).*/\1/p' | tail -1)
    [ -z "$v" ] && return 0
    # выбор с очков становится локальным конфигом: он переживёт переподключение
    if [ "$(sed -n 's/^RATE=\([0-9][0-9]*\).*/\1/p' "$CONF" 2>/dev/null | tail -1)" != "$v" ]; then
        save_rate "$v"
        log "очки просят $v Гц — принял"
    fi
    return 0
}

check_once() {
    local desired v list ext_id cur_hz avail pick screen target cand a

    desired=$DESIRED_DEFAULT
    if [ -r "$CONF" ]; then
        v=$(sed -n 's/^[[:space:]]*RATE[[:space:]]*=[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$CONF" | tail -1)
        [ -n "$v" ] && desired=$v
    fi

    list=$("$DP" list 2>/dev/null)
    [ -z "$list" ] && return 0

    screen=""
    if [ -r "$CONF" ]; then
        screen=$(sed -n 's/^SCREEN_ID=//p' "$CONF" | tail -1)
    fi
    # displayplacer lists the modes of every monitor, including the built-in one.
    target=$(printf '%s\n' "$list" | awk -v screen="$screen" -v res="$RES" '
        /^Persistent screen id:/ { id=$NF; type=""; hz=""; next }
        /^Type:/ { type=tolower($0); next }
        /^Hertz:/ { hz=$NF; next }
        /^[[:space:]]+mode / && id && type && type !~ /built in/ {
            if (screen ? id != screen : type !~ /(xreal|nreal)/) next
            if ($3 != "res:" res || $4 !~ /^hz:[0-9]+$/) next
            if (!chosen) { chosen=id; current=hz }
            if (chosen == id) rates=rates " " substr($4,4)
        }
        END { if (chosen && current) print chosen, current, rates }
    ')
    [ -n "$target" ] || return 0
    read -r ext_id cur_hz avail <<< "$target"

    pick=""
    for cand in "$desired" 120 90 60; do
        for a in $avail; do
            if [ "$a" = "$cand" ]; then pick="$a"; break 2; fi
        done
    done

    [ -z "$pick" ] && { log "нет подходящего режима, доступно:${avail:- нет}"; return 0; }
    [ "$cur_hz" = "$pick" ] && return 0

    log "переключаю $ext_id: $cur_hz -> $pick Гц"
    if "$DP" "id:$ext_id res:$RES hz:$pick" >>"$LOG" 2>&1; then
        log "ок: $pick Гц"
    else
        log "displayplacer вернул ошибку"
        if [ "$pick" != "60" ]; then
            save_rate 60
            log "записал RATE=60 в конфиг — следующий проход поставит 60 Гц"
        fi
    fi
    return 0
}

if [ "$1" = "--daemon" ]; then
    log "демон стартовал (pid $$, интервал ${INTERVAL}s)"
    i=0
    while :; do
        [ $((i % REMOTE_EVERY)) -eq 0 ] && read_remote
        check_once
        i=$((i + 1))
        sleep "$INTERVAL"
    done
else
    read_remote
    check_once
fi
