#!/system/bin/sh
MODDIR=${0%/*}
BASE=/data/adb/cmcc_sign
mkdir -p "$BASE"
if [ -f "$BASE/daemon.pid" ] && kill -0 "$(cat "$BASE/daemon.pid")" 2>/dev/null; then
  exit 0
fi
setsid sh "$MODDIR/daemon.sh" >/dev/null 2>&1 &
echo $! > "$BASE/daemon.pid"
