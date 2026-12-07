#!/usr/bin/env bash
# ติดตั้ง decoder + rule ของ Synology บน central — ถ้า config ผิดจะ rollback ให้
# usage: sudo ./devices/synology/install.sh
source "$(dirname "$0")/../../lib/common.sh"
require_root

DIR="$(dirname "$0")"
DEC=/var/ossec/etc/decoders/synology_decoders.xml
RUL=/var/ossec/etc/rules/synology_rules.xml

for f in "$DEC" "$RUL"; do [[ -f $f ]] && cp -a "$f" "$f.bak"; done
install -o wazuh -g wazuh -m 660 "$DIR/synology_decoders.xml" "$DEC"
install -o wazuh -g wazuh -m 660 "$DIR/synology_rules.xml" "$RUL"

if /var/ossec/bin/wazuh-analysisd -t >/tmp/synology-test.log 2>&1; then
  rm -f "$DEC.bak" "$RUL.bak"
  systemctl restart wazuh-manager
  info "ติดตั้ง Synology decoder/rule แล้ว"
  echo "ทดสอบ: sudo /var/ossec/bin/wazuh-logtest  แล้ววาง log 1 บรรทัดจาก /var/log/synology*.log"
else
  cat /tmp/synology-test.log
  for f in "$DEC" "$RUL"; do
    if [[ -f $f.bak ]]; then mv "$f.bak" "$f"; else rm -f "$f"; fi
  done
  fail "config ผิด — rollback แล้ว (ส่ง error ด้านบนมา)"
fi
