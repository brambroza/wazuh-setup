#!/usr/bin/env bash
# ติดตั้ง Wazuh all-in-one (indexer + manager + dashboard)
# usage: sudo WAZUH_VERSION=4.14 ./central/02-install-wazuh.sh
source "$(dirname "$0")/../lib/common.sh"
require_root

WAZUH_VERSION="${WAZUH_VERSION:-4.14}"
WORKDIR=/root/wazuh-install
mkdir -p "$WORKDIR"; cd "$WORKDIR" || exit 1

curl -sO "https://packages.wazuh.com/${WAZUH_VERSION}/wazuh-install.sh"
bash ./wazuh-install.sh -a

chmod 600 wazuh-install-files.tar
apt-mark hold wazuh-indexer wazuh-manager wazuh-dashboard filebeat
info "packages held (กัน apt upgrade โดยไม่ตั้งใจ)"

cat <<MSG

รหัสทั้งหมดอยู่ใน: $WORKDIR/wazuh-install-files.tar
  sudo tar -O -xf $WORKDIR/wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt
- ย้ายรหัสไป password manager — อย่าแปะในแชต/ticket
- ห้ามลบไฟล์ .tar (ใช้ตอนเพิ่ม node)
ขั้นต่อไป: sudo ADMIN_CIDRS=... ./central/03-harden.sh
MSG
