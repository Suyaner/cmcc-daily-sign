#!/system/bin/sh
# 守护进程：心跳、按间隔刷新会话、按设置时间每日签到
SCRIPT_DIR=$(dirname "$0")
. "$SCRIPT_DIR/common.sh"

i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $i -lt 120 ]; do
  sleep 5
  i=$((i+1))
done

load_config
cmd deviceidle whitelist +$PKG >/dev/null 2>&1
cmd appops set $PKG RUN_ANY_IN_BACKGROUND allow >/dev/null 2>&1
log "daemon start v1.0.16 pid=$$"
echo $$ > "$BASE/daemon.pid"

while true; do
  load_config
  now=$($DATE +%s)
  set_status heartbeat "$now"
  set_status daemon_pid "$$"
  set_status daemon_ver "1.0.16"

  # 周期性刷新会话
  lr=$(get_status last_refresh)
  if [ -z "$lr" ] || [ $((now - lr)) -ge $((REFRESH_INTERVAL * 60)) ]; then
    sh "$SCRIPT_DIR/cmcc_sign.sh" refresh >/dev/null 2>&1
  fi

  # 登录失效且屏幕亮着未锁屏：每 3 分钟自动重试刷新（最多连续 3 次，成功后清零），失败则回到正常间隔
  if [ "$(get_status login_status)" != "valid" ]; then
    ef=$(get_status early_fail)
    case "$ef" in ''|*[!0-9]*) ef=0 ;; esac
    lr=$(get_status last_refresh)
    if [ "$ef" -lt 3 ] && screen_on && ! keyguard_showing; then
      if [ -z "$lr" ] || [ $((now - lr)) -ge 180 ]; then
        sh "$SCRIPT_DIR/cmcc_sign.sh" refresh >/dev/null 2>&1
        if [ "$(get_status login_status)" = "valid" ]; then
          set_status early_fail 0
        else
          set_status early_fail $((ef + 1))
        fi
      fi
    fi
  fi

  # 每日签到（到达设定时间后，未签到则尝试）
  d=$($DATE +%Y%m%d)
  if [ ! -f "$BASE/signed_$d" ]; then
    sign_hhmm=$(printf '%s' "$SIGN_TIME" | $SED 's/://')
    cur_hhmm=$($DATE +%H%M | $SED 's/^0*//')
    sh_hhmm=$(printf '%s' "$sign_hhmm" | $SED 's/^0*//')
    [ -z "$cur_hhmm" ] && cur_hhmm=0
    [ -z "$sh_hhmm" ] && sh_hhmm=0
    if [ "$cur_hhmm" -ge "$sh_hhmm" ]; then
      last=$(get_status last_attempt)
      if [ -z "$last" ] || [ $((now - last)) -ge 1800 ]; then
        set_status last_attempt "$now"
        sh "$SCRIPT_DIR/cmcc_sign.sh" sign >/dev/null 2>&1
        rc=$?
        if [ $rc -eq 0 ]; then
          : > "$BASE/signed_$d"
          log "daily done $d"
        else
          log "sign attempt failed rc=$rc, retry after 30min"
        fi
      fi
    fi
  fi

  sleep 30
done
