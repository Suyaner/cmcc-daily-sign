#!/system/bin/sh
# 公共库：配置 / 状态 / 日志 / 会话刷新 / SSO
export PATH=/system/bin:/system/xbin:/sbin:$PATH

BASE=/data/adb/cmcc_sign
PKG=com.greenpoint.android.mc10086.activity
SVC=$PKG/com.water.richprocess.MyAuthService
DB=/data/user/0/$PKG/app_webview_${PKG}/Default/Cookies
TOKEN_FILE=$BASE/token.txt
JAR=$BASE/cookies.txt
LOG=$BASE/log.txt
STATUS=$BASE/status.env
CONFIG=$BASE/config.sh
UA='Mozilla/5.0 (Linux; Android 16; M332BF Build/BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/143.0.7499.192 Mobile Safari/537.36 leadeon/12.5.6/CMCCIT'
LOGIN='https://wx.10086.cn/qwhdsso/login?dlwmh=true&actUrl=https%3A%2F%2Fwx.10086.cn%2Fqwhdhub%2Fqwhdmark%2F1021122301%3FchannelId%3DP00000132551'
CURL=/system/bin/curl
SED=/system/bin/sed
DATE=/system/bin/date
TOY=/system/bin/toybox

mkdir -p "$BASE"

log() { echo "[$($DATE '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG"; }

default_config() {
  if [ ! -f "$CONFIG" ]; then
    printf 'SIGN_TIME=00:01\nREFRESH_INTERVAL=30\n' > "$CONFIG"
  fi
}

load_config() {
  default_config
  SIGN_TIME=00:01
  REFRESH_INTERVAL=30
  PROVINCE=471
  CITY=0471
  . "$CONFIG" 2>/dev/null
  case "$PROVINCE" in ''|*[!0-9]*) PROVINCE=471 ;; esac
  case "$CITY" in ''|*[!0-9]*) CITY=0471 ;; esac
  case "$SIGN_TIME" in
    [01][0-9]:[0-5][0-9]|2[0-3]:[0-5][0-9]) ;;
    *) SIGN_TIME=00:01 ;;
  esac
  case "$REFRESH_INTERVAL" in
    ''|*[!0-9]*) REFRESH_INTERVAL=30 ;;
  esac
  [ "$REFRESH_INTERVAL" -lt 5 ] && REFRESH_INTERVAL=5
  [ "$REFRESH_INTERVAL" -gt 1440 ] && REFRESH_INTERVAL=1440
}

set_status() {
  k="$1"
  shift
  v="$*"
  [ -f "$STATUS" ] || : > "$STATUS"
  grep -v "^$k=" "$STATUS" > "$STATUS.tmp" 2>/dev/null
  printf '%s=%s\n' "$k" "$v" >> "$STATUS.tmp"
  mv "$STATUS.tmp" "$STATUS"
}

get_status() {
  [ -f "$STATUS" ] || return 0
  $SED -n "s/^$1=//p" "$STATUS" | head -1
}

is_foreground() {
  dumpsys activity activities 2>/dev/null | grep -m1 'ResumedActivity' | grep -q "$PKG"
}

extract_cookie() {
  TXT=$($TOY strings "$DB" 2>/dev/null)
  js=$(printf '%s' "$TXT" | $SED -n 's/.*\.10086\.cnJSESSIONID\(..*\)\/cmcc-service.*/\1/p' | head -1)
  uid=$(printf '%s' "$TXT" | $SED -n 's/.*\.10086\.cnUID\(..*\)\/cmcc-service.*/\1/p' | head -1)
  cmt=$(printf '%s' "$TXT" | $SED -n 's/.*\.10086\.cnComment\(..*\)\/cmcc-service.*/\1/p' | head -1)
  tid=$(printf '%s' "$TXT" | $SED -n 's/.*\.10086\.cnticketID\(..*\)\/cmcc-service.*/\1/p' | head -1)
  if [ -z "$js" ] || [ -z "$uid" ]; then
    return 1
  fi
  printf 'JSESSIONID=%s; UID=%s; Comment=%s; Path=/;HTTPOnly; ticketID=%s' "$js" "$uid" "$cmt" "$tid" > "$TOKEN_FILE"
  return 0
}


keyguard_showing() {
  dumpsys window policy 2>/dev/null | grep -q 'mIsShowing=true'
}

# 亮屏且未锁屏时：打开 App 首页 → 自动点击首页「天天领奖」入口进入 H5 页 → H5 会触发重新登录并刷新 WebView cookie
# 结束后 force-stop App；锁屏/熄灭屏幕时不做
ui_tap_refresh() {
  if ! screen_on || keyguard_showing; then return 1; fi
  am start -n $PKG/com.mc10086.cmcc.base.StartPageActivity >/dev/null 2>&1
  sleep 6
  uiautomator dump --compressed /data/local/tmp/.cmcc_ui.xml >/dev/null 2>&1
  node=$(grep -o '<node[^>]*text="天天领奖"[^>]*>' /data/local/tmp/.cmcc_ui.xml 2>/dev/null | head -1)
  if [ -z "$node" ]; then
    sleep 3
    uiautomator dump --compressed /data/local/tmp/.cmcc_ui.xml >/dev/null 2>&1
    node=$(grep -o '<node[^>]*text="天天领奖"[^>]*>' /data/local/tmp/.cmcc_ui.xml 2>/dev/null | head -1)
  fi
  ok=1
  b=$(printf '%s' "$node" | $SED -n 's/.*bounds="\[\([0-9]*\),\([0-9]*\)\]\[\([0-9]*\),\([0-9]*\)\]".*/\1 \2 \3 \4/p')
  if [ -n "$b" ]; then
    set -- $b
    input tap $(( ($1+$3)/2 )) $(( ($2+$4)/2 )) >/dev/null 2>&1
    i=0
    while [ $i -lt 14 ]; do
      sleep 5
      i=$((i+1))
      if extract_cookie && sso_login; then ok=0; break; fi
    done
  fi
  am force-stop $PKG >/dev/null 2>&1
  if [ $ok -eq 0 ]; then
    log "ui tap: webview session refreshed"
  else
    log "ui tap: refresh failed"
  fi
  return $ok
}
screen_on() {
  dumpsys power 2>/dev/null | grep -q 'mWakefulness=Awake'
}

# 屏幕熄灭时，启动 App 主界面让 H5 自动登录刷新 WebView cookie（约 40 秒），成功后提取会话并 SSO 校验
# 屏幕亮着时不做（避免打开 App 打断用户）；结束会 force-stop App
app_launch_refresh() {
  if screen_on; then return 1; fi
  [ -r "$DB" ] || return 1
  am start -n $PKG/com.mc10086.cmcc.base.StartPageActivity >/dev/null 2>&1
  i=0
  ok=1
  while [ $i -lt 14 ]; do
    sleep 5
    i=$((i+1))
    if extract_cookie && sso_login; then ok=0; break; fi
  done
  if screen_on; then
    input keyevent 26 >/dev/null 2>&1
  fi
  am force-stop $PKG >/dev/null 2>&1
  if [ $ok -eq 0 ]; then
    log "app launch: webview session refreshed"
  else
    log "app launch: refresh timeout (screen off, no new cookie in 70s)"
  fi
  return $ok
}

# 后台静默刷新会话：启动 MyAuthService（无界面）→ 提取 cookie → 非前台则 force-stop
refresh_session() {
  cmd deviceidle whitelist +$PKG >/dev/null 2>&1
  cmd appops set $PKG RUN_ANY_IN_BACKGROUND allow >/dev/null 2>&1
  am start-service -n $SVC >/dev/null 2>&1
  sleep 10
  rc=0
  extract_cookie || rc=1
  if ! is_foreground; then
    am force-stop $PKG >/dev/null 2>&1
  fi
  return $rc
}

# SSO 换取 H5 会话；成功时设置 PAGE
sso_login() {
  # 每次 SSO 使用全新 cookie jar：旧的 QWHD_SESSION_TOKEN 会导致落地页 302 -> notice/403
  rm -f "$JAR"
  html=$($CURL -sS -A "$UA" --max-time 30 "$LOGIN")
  login_path=$(printf '%s' "$html" | $SED -n "s/.*var loginPath = '\([^']*\)'.*/\1/p" | head -1)
  if [ -z "$login_path" ]; then SSO_MSG="loginPath parse fail"; return 1; fi
  if [ ! -f "$TOKEN_FILE" ]; then SSO_MSG="no token file"; return 1; fi
  TOKEN=$(cat "$TOKEN_FILE")
  body='{"jwtToken":"","token":"'"$TOKEN"'","provinceCode":"'"$PROVINCE"'","cityCode":"'"$CITY"'","userCheckId":"deadbeef","carrierOperator":"002","appVersionCode":"12.5.6","took":32}'
  resp=$($CURL -sS -A "$UA" --max-time 30 -b "$JAR" -c "$JAR" \
    -H "Content-Type: application/json;charset=UTF-8" \
    -H "Origin: https://wx.10086.cn" \
    -H "Referer: $LOGIN" \
    -H "x-requested-with: com.greenpoint.android.mc10086.activity" \
    --data-binary "$body" "https://wx.10086.cn/qwhdsso$login_path")
  case "$resp" in
    *'"code":"SUCCESS"'*) ;;
    *)
      SSO_MSG=$(printf '%s' "$resp" | $SED -n 's/.*"msg":"\([^"]*\)".*/\1/p')
      [ -z "$SSO_MSG" ] && SSO_MSG="sso failed"
      return 1
      ;;
  esac
  url=$(printf '%s' "$resp" | $SED -n 's/.*"url":"\([^"]*\)".*/\1/p' | head -1)
  if [ -z "$url" ]; then SSO_MSG="no url"; return 1; fi
  PAGE=$url
  $CURL -sS -A "$UA" -b "$JAR" -c "$JAR" --max-time 30 -o /dev/null "$url"
  return 0
}

api() {
  $CURL -sS -A "$UA" --max-time 30 -b "$JAR" -c "$JAR" \
    -H "Content-Type: application/json;charset=UTF-8" \
    -H "login-check: 1" \
    -H "Origin: https://wx.10086.cn" \
    -H "Referer: $PAGE" \
    -H "x-requested-with: XMLHttpRequest" \
    -H "accept: */*" \
    -H "sec-fetch-site: same-origin" \
    -H "sec-fetch-mode: cors" \
    -H "sec-fetch-dest: empty" \
    --data-binary "$2" "https://wx.10086.cn$1"
}
