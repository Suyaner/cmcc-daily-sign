#!/system/bin/sh
MODDIR=${0%/*}
BASE=/data/adb/cmcc_sign
mkdir -p "$BASE"
# 只有 pid 对应进程确实是本模块守护时才跳过（避免重启后 PID 复用误判）
p=$(cat "$BASE/daemon.pid" 2>/dev/null)
if [ -n "$p" ] && tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -q 'cmcc_sign/daemon'; then
  exit 0
fi
setsid sh "$MODDIR/daemon.sh" >/dev/null 2>&1 &
