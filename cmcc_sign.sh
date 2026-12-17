#!/system/bin/sh
# 中国移动 App 自动签到：refresh / check / sign
SCRIPT_DIR=$(dirname "$0")
. "$SCRIPT_DIR/common.sh"

case "$1" in
  refresh)
    load_config
    ts=$($DATE +%s)
    if refresh_session; then
      set_status last_refresh "$ts"
      set_status last_refresh_result "ok"
      if sso_login; then
        set_status login_status "valid"
      elif app_launch_refresh; then
        set_status login_status "valid"
        log "refresh: login refreshed via app launch"
      else
        set_status login_status "invalid"
        log "refresh: sso check fail ($SSO_MSG)"
      fi
      set_status login_checked "$ts"
      exit 0
    else
      set_status last_refresh "$ts"
      set_status last_refresh_result "fail"
      log "refresh: session refresh failed"
      exit 1
    fi
    ;;

  check)
    ts=$($DATE +%s)
    if sso_login; then
      set_status login_status "valid"
      set_status login_checked "$ts"
      exit 0
    elif app_launch_refresh; then
      set_status login_status "valid"
      set_status login_checked "$ts"
      exit 0
    else
      set_status login_status "invalid"
      set_status login_checked "$ts"
      log "check: login invalid ($SSO_MSG)"
      exit 1
    fi
    ;;

  sign)
    load_config
    ts=$($DATE +%s)
    d=$($DATE +%Y%m%d)
    set_status last_sign_ts "$ts"
    if ! refresh_session; then
      set_status last_sign_result "refresh failed"
      log "sign: refresh failed $d"
      exit 1
    fi
    if ! sso_login; then
      if ! app_launch_refresh; then
        set_status last_sign_result "sso fail"
        set_status login_status "invalid"
        set_status login_checked "$ts"
        log "sign: sso fail ($SSO_MSG)"
        exit 1
      fi
    fi
    set_status login_status "valid"
    set_status login_checked "$ts"
    st=$(api /qwhdhub/api/mark/mark31/markstatus '{}')
    case "$st" in
      *'"date":"'$d'","status":"1"'*)
        set_status last_sign_date "$d"
        set_status last_sign_result "already signed"
        log "already signed $d"
        exit 0
        ;;
    esac
    r=$(api /qwhdhub/api/mark/mark31/domark '{"date":"'$d'"}')
    case "$r" in
      *'"code":"SUCCESS"'*|*'"success":true'*)
        set_status last_sign_date "$d"
        set_status last_sign_result "signed"
        log "signed $d"
        exit 0
        ;;
      *)
        set_status last_sign_result "fail"
        log "domark fail: $r"
        exit 1
        ;;
    esac
    ;;

  *)
    echo "usage: $0 refresh|check|sign"
    exit 2
    ;;
esac
