#!/system/bin/sh
# 中国移动 App 自动签到：refresh / check / sign
SCRIPT_DIR=$(dirname "$0")
. "$SCRIPT_DIR/common.sh"

# 尝试 SSO 校验；失败则（仅屏幕熄灭时）拉起 App 主界面刷新 WebView 会话再校验
ensure_login() {
  if sso_login; then return 0; fi
  if app_launch_refresh; then return 0; fi
  # 自动点击 App 入口（会亮屏/弹出 App）默认关闭，仅当你显式设置 ALLOW_UI_TAP=1 时启用
  if [ "$ALLOW_UI_TAP" = "1" ] && ui_tap_refresh; then return 0; fi
  return 1
}

case "$1" in
  refresh)
    load_config
    ts=$($DATE +%s)
    if refresh_session && ensure_login; then
      set_status login_status "valid"
      set_status last_refresh "$ts"
      set_status last_refresh_result "ok"
      set_status login_checked "$ts"
      exit 0
    fi
    set_status login_status "invalid"
    set_status last_refresh "$ts"
    set_status last_refresh_result "fail"
    set_status login_checked "$ts"
    log "refresh: login refresh failed ($SSO_MSG)"
    exit 1
    ;;

  check)
    ts=$($DATE +%s)
    if ensure_login; then
      set_status login_status "valid"
      set_status login_checked "$ts"
      exit 0
    fi
    set_status login_status "invalid"
    set_status login_checked "$ts"
    log "check: login invalid ($SSO_MSG)"
    exit 1
    ;;

  sign)
    load_config
    ts=$($DATE +%s)
    d=$($DATE +%Y%m%d)
    set_status last_sign_ts "$ts"
    if ! ensure_login; then
      set_status last_sign_result "sso fail"
      set_status login_status "invalid"
      set_status login_checked "$ts"
      log "sign: login failed ($SSO_MSG)"
      exit 1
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
