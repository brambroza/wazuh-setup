#!/usr/bin/env bash
# ติดตั้ง Wazuh agent บน Linux (Ubuntu/Debian/RHEL/Rocky/Alma) — standalone, copy ไปเครื่องลูกค้าได้เลย
# usage: sudo MANAGER=<ip/dns> GROUP=cust-abc NAME=abc-bkk-srv01 VERSION=4.14.1 ./install-agent-linux.sh
#   ENROLL_PASS ไม่ใส่ = ถามตอนรัน (แนะนำ)
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "ต้องรันด้วย sudo"; exit 1; }

MANAGER="${MANAGER:?ต้องตั้ง MANAGER}"
GROUP="${GROUP:?ต้องตั้ง GROUP เช่น cust-abc}"
NAME="${NAME:-$(hostname -s)}"
VERSION="${VERSION:?ต้องตั้ง VERSION = เวอร์ชันของ manager เช่น 4.14.1 (agent ห้ามใหม่กว่า manager)}"
[[ -z "${ENROLL_PASS:-}" ]] && { read -rsp "enrollment password: " ENROLL_PASS; echo; }

# เช็กว่าต่อ manager ได้ก่อนติดตั้ง
for p in 1514 1515; do
  timeout 5 bash -c "</dev/tcp/$MANAGER/$p" 2>/dev/null || { echo "ต่อ $MANAGER:$p ไม่ได้ — เช็ก firewall/VPN"; exit 1; }
done
echo "[OK] ต่อ $MANAGER:1514/1515 ได้"

export WAZUH_MANAGER="$MANAGER" WAZUH_REGISTRATION_PASSWORD="$ENROLL_PASS" \
       WAZUH_AGENT_GROUP="$GROUP" WAZUH_AGENT_NAME="$NAME"

if command -v apt-get >/dev/null; then
  apt-get install -y curl gnupg >/dev/null
  curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor -o /usr/share/keyrings/wazuh.gpg --yes
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
    > /etc/apt/sources.list.d/wazuh.list
  apt-get update -qq
  apt-get install -y "wazuh-agent=${VERSION}-1"
  apt-mark hold wazuh-agent
elif command -v dnf >/dev/null || command -v yum >/dev/null; then
  PM=$(command -v dnf || command -v yum)
  rpm --import https://packages.wazuh.com/key/GPG-KEY-WAZUH
  cat > /etc/yum.repos.d/wazuh.repo <<REPO
[wazuh]
name=Wazuh repository
baseurl=https://packages.wazuh.com/4.x/yum/
gpgcheck=1
gpgkey=https://packages.wazuh.com/key/GPG-KEY-WAZUH
enabled=1
protect=1
REPO
  "$PM" install -y "wazuh-agent-${VERSION}"
  sed -i 's/^enabled=1/enabled=0/' /etc/yum.repos.d/wazuh.repo
else
  echo "ไม่รองรับ package manager นี้"; exit 1
fi
unset ENROLL_PASS WAZUH_REGISTRATION_PASSWORD

systemctl daemon-reload
systemctl enable --now wazuh-agent
sleep 10
if grep -q "Connected to the server" /var/ossec/logs/ossec.log; then
  echo "[OK] agent $NAME ต่อ manager แล้ว"
else
  echo "[WARN] ยังไม่เห็น 'Connected' — ดู: sudo tail -30 /var/ossec/logs/ossec.log"
fi
