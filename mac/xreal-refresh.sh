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
        printf 'RATE=%s\n' "$v" > "$CONF"
        log "очки просят $v Гц — принял"
    fi
    return 0
}

check_once() {
    local desired v list ext_id cur_hz avail m pick cmd new
    local cur_type cur_id cur_hertz line

    desired=$DESIRED_DEFAULT
    if [ -r "$CONF" ]; then
        v=$(sed -n 's/^[[:space:]]*RATE[[:space:]]*=[[:space:]]*\([0-9][0-9]*\).*/\1/p' "$CONF" | tail -1)
        [ -n "$v" ] && desired=$v
    fi

    list=$("$DP" list 2>/dev/null)
    [ -z "$list" ] && return 0

    cur_type=""; cur_id=""; cur_hertz=""
    ext_id=""; cur_hz=""; avail=""
    while IFS= read -r line; do
        case "$line" in
            "Persistent screen id:"*) cur_id=$(echo "$line" | sed 's/.*id: *//') ;;
            "Type:"*)                 cur_type=$(echo "$line" | sed 's/.*: *//') ;;
            "Hertz:"*)                cur_hertz=$(echo "$line" | sed 's/.*: *//') ;;
        esac
        case "$line" in
            "  mode "*"res:$RES hz:"*)
                m=$(echo "$line" | sed -nE "s/.*res:$RES hz:([0-9]+).*/\1/p")
                [ -n "$m" ] && avail="$avail $m"
                if [ -z "$ext_id" ] && [ -n "$cur_id" ]; then
                    case "$cur_type" in
                        *"built in"*) : ;;
                        *) ext_id="$cur_id"; cur_hz="$cur_hertz" ;;
                    esac
                fi
                ;;
        esac
    done <<EOF
$list
EOF

    [ -z "$ext_id" ] && return 0          # очки не подключены

    avail=$(echo "$avail" | tr ' ' '\n' | sort -rn -u | tr '\n' ' ')

    pick=""
    for cand in "$desired" 120 90 60; do
        for a in $avail; do
            if [ "$a" = "$cand" ]; then pick="$a"; break 2; fi
        done
    done

    [ -z "$pick" ] && { log "нет подходящего режима, доступно:${avail:- нет}"; return 0; }
    [ "$cur_hz" = "$pick" ] && return 0

    cmd=$(echo "$list" | grep '^displayplacer "' | tail -1 | sed 's/^displayplacer //')
    new=$(printf '%s' "$cmd" | sed -E "s/id:$ext_id res:[^ ]+ hz:[0-9]+/id:$ext_id res:$RES hz:$pick/")
    [ -z "$new" ] && { log "не собрал команду (id=$ext_id)"; return 0; }
    [ "$new" = "$cmd" ] && { log "команда не изменилась (id=$ext_id hz=$cur_hz)"; return 0; }

    log "переключаю $ext_id: $cur_hz -> $pick Гц"
    if eval "\"$DP\" $new" >>"$LOG" 2>&1; then
        log "ок: $pick Гц"
    else
        log "displayplacer вернул ошибку"
        if [ "$pick" != "60" ]; then
            printf 'RATE=60\n' > "$CONF"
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
