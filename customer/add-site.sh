#!/usr/bin/env bash
# เพิ่ม site ให้ลูกค้า: group site-<customer>-<site> + label site=<site> + เปิด firewall ให้ IP site
# agent ของ site นี้ต้องอยู่ 2 group: cust-<customer>,site-<customer>-<site>
#   → ได้ label customer + site ใช้ filter ใน dashboard
# usage: sudo ./customer/add-site.sh <customer> <site> [site-public-ip-or-cidr ...]
#   ex:  sudo ./customer/add-site.sh abc bkk 203.0.113.10
source "$(dirname "$0")/../lib/common.sh"
require_root

CUST="${1:?usage: add-site.sh <customer> <site> [ip ...]}"
SITE="${2:?usage: add-site.sh <customer> <site> [ip ...]}"; shift 2
[[ "$CUST$SITE" =~ ^[a-z0-9-]+$ ]] || fail "ชื่อใช้ได้แค่ a-z 0-9 -"
/var/ossec/bin/agent_groups -l | grep -qw "cust-$CUST" || fail "ยังไม่มีลูกค้า $CUST — รัน onboard-customer.sh ก่อน"

GROUP="site-$CUST-$SITE"
MANAGER="${MANAGER:-$(hostname -I | awk '{print $1}')}"
VERSION=$(/var/ossec/bin/wazuh-control info | grep WAZUH_VERSION | cut -d'"' -f2 | tr -d v)

if /var/ossec/bin/agent_groups -l | grep -qw "$GROUP"; then
  warn "group $GROUP มีอยู่แล้ว"
else
  /var/ossec/bin/agent_groups -a -g "$GROUP" -q && info "สร้าง group $GROUP"
fi

CONF="/var/ossec/etc/shared/$GROUP/agent.conf"
if ! grep -q 'key="site"' "$CONF" 2>/dev/null; then
  cat > "$CONF" <<XML
<agent_config>
  <labels>
    <label key="site">$SITE</label>
  </labels>
</agent_config>
XML
  chown wazuh:wazuh "$CONF"
  info "ตั้ง label site=$SITE"
fi

for src in "$@"; do
  ufw allow from "$src" to any port 1514,1515 proto tcp comment "wazuh $CUST-$SITE" >/dev/null
  info "ufw 1514/1515 ← $src"
done

cat <<MSG

===== ติดตั้ง agent site $CUST/$SITE =====
Linux:
  sudo MANAGER=$MANAGER GROUP=cust-$CUST,$GROUP NAME=$CUST-$SITE-<host> VERSION=$VERSION ./agents/install-agent-linux.sh
Windows:
  .\\agents\\install-agent-windows.ps1 -Manager $MANAGER -Group "cust-$CUST,$GROUP" -Name $CUST-$SITE-<host> -Version $VERSION

agent ที่ติดตั้งไปแล้ว (ย้ายเข้า site):
  sudo /var/ossec/bin/agent_groups -a -i <agent-id> -g $GROUP -q
MSG
