#!/usr/bin/env bash
# เปลี่ยนรหัส Wazuh API user (default: wazuh) โดยไม่พิมพ์รหัสออกจอ
# usage: sudo ./central/rotate-api-password.sh [user]
#   รหัสปัจจุบันอ่านจาก /root/wazuh-api.pass ถ้ามี ไม่งั้นจะถาม
source "$(dirname "$0")/../lib/common.sh"
require_root

API_USER="${1:-wazuh}"
[[ "$API_USER" == "wazuh-wui" ]] && fail "wazuh-wui ต้องแก้ wazuh.yml ของ dashboard ด้วย — ไม่รองรับใน script นี้"
STORE="${STORE:-/root/wazuh-api.pass}"
[[ "$API_USER" != "wazuh" ]] && STORE="/root/wazuh-api-${API_USER}.pass"
API="https://localhost:55000/security/user/authenticate?raw=true"

if [[ -s $STORE ]]; then OLD=$(cat "$STORE"); else read -rsp "รหัสปัจจุบันของ $API_USER: " OLD; echo; fi
curl -sk -u "$API_USER:$OLD" -X POST "$API" | grep -q '^eyJ' || fail "รหัสปัจจุบันไม่ถูกต้อง"

NEW="$(openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | head -c 28)Aa1.-"
bash /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh \
  -A -au "$API_USER" -ap "$OLD" -u "$API_USER" -p "$NEW" 2>&1 | grep -v "password for" || true

if curl -sk -u "$API_USER:$NEW" -X POST "$API" | grep -q '^eyJ'; then
  umask 077; echo "$NEW" > "$STORE"
  info "เปลี่ยนรหัส $API_USER แล้ว → $STORE"
else
  fail "เปลี่ยนไม่สำเร็จ — รหัสเดิมยังใช้ได้"
fi
unset OLD NEW
