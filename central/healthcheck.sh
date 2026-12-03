#!/usr/bin/env bash
# ตรวจความพร้อมของ central — ไม่พิมพ์รหัสออกจอ แปะผลให้คนอื่นดูได้
# usage: sudo ./central/healthcheck.sh
source "$(dirname "$0")/../lib/common.sh"
require_root
set +e
PASS=0; FAILN=0
ok()  { echo -e "\e[32m PASS\e[0m $*"; PASS=$((PASS+1)); }
bad() { echo -e "\e[31m FAIL\e[0m $*"; FAILN=$((FAILN+1)); }

AP=$(cat /root/wazuh-admin.pass 2>/dev/null) || true
[[ -z "$AP" ]] && { read -rsp "indexer admin password: " AP; echo; }
WP=$(cat /root/wazuh-api.pass 2>/dev/null) || true
[[ -z "$WP" ]] && { read -rsp "API wazuh password: " WP; echo; }

for s in wazuh-indexer wazuh-manager wazuh-dashboard filebeat; do
  systemctl is-active -q "$s" && ok "service $s" || bad "service $s"
done

H=$(curl -sk -u "admin:$AP" https://localhost:9200/_cluster/health | grep -o '"status":"[a-z]*"' | cut -d'"' -f4)
[[ "$H" == "green" ]] && ok "indexer health green" || bad "indexer health: ${H:-auth fail}"

filebeat test output 2>&1 | grep -q "talk to server... OK" && ok "filebeat → indexer" || bad "filebeat test output"

curl -sk -u "wazuh:$WP" -X POST "https://localhost:55000/security/user/authenticate?raw=true" | grep -q '^eyJ' \
  && ok "API auth" || bad "API auth"

ufw status | grep -q "Status: active" && ok "ufw active" || bad "ufw inactive"
ufw status | grep -Eq '\b(9200|55000)\b' && bad "ufw เปิด 9200/55000" || ok "9200/55000 ไม่เปิดใน ufw"

grep -q '<use_password>yes</use_password>' /var/ossec/etc/ossec.conf && [[ -s /var/ossec/etc/authd.pass ]] \
  && ok "enrollment password" || bad "enrollment password"

USE=$(df --output=pcent / | tail -1 | tr -dc 0-9)
(( USE < 70 )) && ok "disk ${USE}%" || bad "disk ${USE}% (เกิน 70%)"

NOW=$(date "+%Y/%m/%d %H")
grep -iE "error|critical" /var/ossec/logs/ossec.log | grep -q "^$NOW" \
  && bad "มี error ใน ossec.log ชั่วโมงนี้ (tail /var/ossec/logs/ossec.log)" || ok "ไม่มี error ใหม่ใน ossec.log"

echo; echo "agents:"; /var/ossec/bin/agent_control -l | grep -E "ID:" | sed 's/^/  /'
echo; echo "ผล: PASS $PASS / FAIL $FAILN"
unset AP WP
(( FAILN == 0 ))
