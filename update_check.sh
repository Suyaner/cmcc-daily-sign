#!/system/bin/sh
# 多源版本检测：抓取各源的最新版本号，取最高写入 /data/adb/cmcc_sign/upd_ver
B=/data/adb/cmcc_sign
mkdir -p "$B"
rm -f "$B/upd_ver" "$B/upd.done" "$B/upd.tmp"
T="$B/upd.tmp"
: > "$T"

A='https://gh-proxy.com/https://github.com/Suyaner/cmcc-daily-sign/tags.atom'
J='https://fastly.jsdelivr.net/gh/Suyaner/cmcc-daily-sign@latest/update.json'
R1='https://gh-proxy.com/https://raw.githubusercontent.com/Suyaner/cmcc-daily-sign/main/update.json'
R2='https://ghproxy.net/https://raw.githubusercontent.com/Suyaner/cmcc-daily-sign/main/update.json'
TAGS='https://gh-proxy.com/https://api.github.com/repos/Suyaner/cmcc-daily-sign/tags?per_page=100'
R0='https://raw.githubusercontent.com/Suyaner/cmcc-daily-sign/main/update.json'

# Atom feed: <title>vX.Y.Z</title>
curl -fsS --connect-timeout 2 --max-time 4 "$A" 2>/dev/null \
  | tr '\n' ' ' | grep -oE '<title>v[0-9]+\.[0-9]+\.[0-9]+' | sed 's/<title>v//' >> "$T"

# update.json sources
for u in "$J" "$R1" "$R2" "$R0"; do
  curl -fsS --connect-timeout 2 --max-time 4 "$u" 2>/dev/null \
    | grep -oE '"version"[ ]*:[ ]*"v?[0-9][0-9.]*' | sed 's/.*"//; s/^v//' | head -1 >> "$T"
done

# GitHub tags API
curl -fsS --connect-timeout 2 --max-time 4 "$TAGS" 2>/dev/null \
  | grep -oE '"name"[ ]*:[ ]*"v[0-9][0-9.]*' | sed 's/.*"//; s/^v//' >> "$T"

MAX=""
while read -r v; do
  case "$v" in ''|*[!0-9.]*) continue;; esac
  if [ -z "$MAX" ]; then
    MAX="$v"
    continue
  fi
  hi=$(printf '%s\n%s\n' "$MAX" "$v" | sort -V | tail -1)
  if [ "$hi" = "$v" ] && [ "$v" != "$MAX" ]; then
    MAX="$v"
  fi
done < "$T"

if [ -n "$MAX" ]; then
  printf '%s\n' "$MAX" > "$B/upd_ver"
fi
rm -f "$T"
echo 1 > "$B/upd.done"
