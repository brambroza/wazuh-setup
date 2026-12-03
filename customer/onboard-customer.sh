#!/usr/bin/env bash
# สร้างลูกค้าใหม่บน central: group + label + เปิด firewall ให้ site + พิมพ์คำสั่งติดตั้ง agent
# usage: sudo ./customer/onboard-customer.sh <customer> [site-public-ip-or-cidr ...]
#   ex:  sudo ./customer/onboard-customer.sh abc 203.0.113.10 198.51.100.0/29
#   MANAGER=<dns-or-ip ของ central>  (ที่อยู่ที่ agent ใช้ต่อ — default = IP แรกของเครื่อง)
source "$(dirname "$0")/../lib/common.sh"
require_root

CUST="${1:?usage: onboard-customer.sh <customer> [site-ip ...]}"; shift
[[ "$CUST" =~ ^[a-z0-9-]+$ ]] || fail "ชื่อลูกค้าใช้ได้แค่ a-z 0-9 -"
GROUP="cust-$CUST"
MANAGER="${MANAGER:-$(hostname -I | awk '{print $1}')}"
VERSION=$(/var/ossec/bin/wazuh-control info | grep WAZUH_VERSION | cut -d'"' -f2 | tr -d v)

# 1. group
if /var/ossec/bin/agent_groups -l | grep -qw "$GROUP"; then
  warn "group $GROUP มีอยู่แล้ว"
else
  /var/ossec/bin/agent_groups -a -g "$GROUP" -q && info "สร้าง group $GROUP"
fi

# 2. label customer=<name> ให้ทุก agent ใน group
CONF="/var/ossec/etc/shared/$GROUP/agent.conf"
if ! grep -q "key=\"customer\"" "$CONF" 2>/dev/null; then
  cat > "$CONF" <<XML
<agent_config>
  <labels>
    <label key="customer">$CUST</label>
  </labels>
</agent_config>
XML
  chown wazuh:wazuh "$CONF"
  info "ตั้ง label customer=$CUST"
fi

# 3. firewall ให้ site
for src in "$@"; do
  ufw allow from "$src" to any port 1514,1515 proto tcp comment "wazuh $CUST" >/dev/null
  info "ufw 1514/1515 ← $src"
done
[[ $# -eq 0 ]] && warn "ยังไม่ได้เปิด firewall ให้ site — รันซ้ำพร้อม IP หรือใช้ VPN"

# 4. คำสั่งติดตั้ง agent (ไม่ใส่รหัส — ให้ script ถาม)
cat <<MSG

===== ติดตั้ง agent ของลูกค้า $CUST (manager v$VERSION) =====
ชื่อเครื่อง: $CUST-<site>-<host>   เช่น $CUST-bkk-srv01
รหัส enroll:  sudo cat /var/ossec/etc/authd.pass   (ส่งให้ช่างทางช่องทางปลอดภัย)

Linux:
  sudo MANAGER=$MANAGER GROUP=$GROUP NAME=$CUST-<site>-<host> VERSION=$VERSION ./agents/install-agent-linux.sh

Windows (PowerShell Run as Administrator):
  .\\agents\\install-agent-windows.ps1 -Manager $MANAGER -Group $GROUP -Name $CUST-<site>-<host> -Version $VERSION

ตรวจ: sudo /var/ossec/bin/agent_control -l | grep $CUST

มีหลาย site: sudo ./customer/add-site.sh $CUST <site> <site-ip>  (แนะนำ — ใช้ filter site ใน dashboard)
MSG
