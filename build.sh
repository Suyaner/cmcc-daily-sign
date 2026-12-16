#!/bin/sh
# 打包 KernelSU 模块 zip：./build.sh
set -e
cd "$(dirname "$0")"
VER=$(sed -n 's/^version=//p' module.prop | head -1)
OUT="CMCC_Daily_Sign_v${VER}.zip"
rm -f "$OUT"
if command -v zip >/dev/null 2>&1; then
  zip -r "$OUT" module.prop service.sh daemon.sh cmcc_sign.sh common.sh update_check.sh webroot >/dev/null
else
  python3 - "$OUT" <<'EOF'
import sys, zipfile
out = sys.argv[1]
files = ['module.prop', 'service.sh', 'daemon.sh', 'cmcc_sign.sh', 'common.sh', 'update_check.sh', 'webroot/index.html']
with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
    for n in files:
        z.write(n, n)
EOF
fi
echo "built $OUT"
