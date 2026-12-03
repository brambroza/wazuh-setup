#!/usr/bin/env bash
# firewall + enrollment password + เปลี่ยนรหัส admin
# usage: sudo ADMIN_CIDRS="10.212.134.0/24,192.168.88.0/24" ./central/03-harden.sh
#   ADMIN_CIDRS = network ที่เข้า SSH/Dashboard ได้ (VPN, LAN office)
source "$(dirname "$0")/../lib/common.sh"
require_root

ADMIN_CIDRS="${ADMIN_CIDRS:?ต้องตั้ง ADMIN_CIDRS เช่น 10.212.134.0/24}"
SSH_IP="${SSH_CLIENT%% *}"

# --- 1. firewall (เพิ่ม allow ก่อน enable เสมอ กันล็อกตัวเอง) ---
echo "SSH ของคุณมาจาก: ${SSH_IP:-local console}"
echo "จะอนุญาต SSH/443 จาก: $ADMIN_CIDRS"
read -rp "IP ของคุณอยู่ในช่วงนี้ใช่ไหม? (y/N) " ok
[[ "$ok" =~ ^[Yy]$ ]] || fail "ยกเลิก — แก้ ADMIN_CIDRS ก่อน"

ufw default deny incoming
ufw default allow outgoing
IFS=',' read -ra CIDRS <<< "$ADMIN_CIDRS"
for c in "${CIDRS[@]}"; do ufw allow from "$c" to any port 22,443 proto tcp; done
ufw --force enable
info "ufw enabled (9200/55000 ไม่เปิดออกนอกเครื่อง)"

# --- 2. enrollment password ---
PASS_FILE=/var/ossec/etc/authd.pass
if [[ ! -s $PASS_FILE ]]; then
  openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | head -c 32 > "$PASS_FILE"
  info "สร้าง $PASS_FILE"
fi
chown root:wazuh "$PASS_FILE" && chmod 640 "$PASS_FILE"
sed -i 's|<use_password>no</use_password>|<use_password>yes</use_password>|' /var/ossec/etc/ossec.conf
grep -q '<use_password>yes</use_password>' /var/ossec/etc/ossec.conf || fail "ไม่พบ <use_password> ใน ossec.conf — แก้ใน <auth> เอง"
restart_wazuh
info "enrollment password เปิดแล้ว (ดูรหัส: sudo cat $PASS_FILE)"

# --- 3. เปลี่ยนรหัส indexer admin ---
read -rp "เปลี่ยนรหัส indexer 'admin' ตอนนี้? (y/N) " ch
if [[ "$ch" =~ ^[Yy]$ ]]; then
  NEW="$(openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | head -c 28)Aa1.-"
  bash /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh \
    -u admin -p "$NEW" 2>&1 | grep -v "password for" || true
  umask 077; echo "$NEW" > /root/wazuh-admin.pass; unset NEW
  info "รหัส admin ใหม่อยู่ที่ /root/wazuh-admin.pass — ย้ายไป password manager"
fi

echo "ขั้นต่อไป: sudo ./central/rotate-api-password.sh  แล้ว  sudo ./central/healthcheck.sh"
