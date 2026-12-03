#!/usr/bin/env bash
# เตรียม Ubuntu 24.04 สำหรับ Wazuh central
# usage: sudo ./central/01-prepare-os.sh [hostname]
source "$(dirname "$0")/../lib/common.sh"
require_root

NEW_HOSTNAME="${1:-}"
TZ_NAME="${TZ_NAME:-Asia/Bangkok}"

[[ -n "$NEW_HOSTNAME" ]] && hostnamectl set-hostname "$NEW_HOSTNAME" && info "hostname = $NEW_HOSTNAME"
timedatectl set-timezone "$TZ_NAME" && info "timezone = $TZ_NAME"

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade
DEBIAN_FRONTEND=noninteractive apt-get -y install curl gnupg apt-transport-https ufw rsyslog tcpdump openssl
info "packages installed"

# indexer ทำงานดีกว่าเมื่อไม่มี swap
swapoff -a
sed -i -E '/\sswap\s/ s/^#*/#/' /etc/fstab
info "swap disabled"

# Ubuntu LVM มักใช้ disk แค่ครึ่งเดียว → ขยายให้เต็ม
if command -v vgs >/dev/null && vgs ubuntu-vg >/dev/null 2>&1; then
  FREE_G=$(vgs --noheadings --nosuffix --units g -o vg_free ubuntu-vg | tr -d ' <')
  if awk -v f="$FREE_G" 'BEGIN{exit !(f>1)}'; then
    lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
    info "LVM extended (+${FREE_G}G)"
  fi
fi
df -h /

timedatectl | grep -q "synchronized: yes" && info "NTP synced" || warn "NTP ยังไม่ sync — ตรวจ timedatectl"
warn "แนะนำ reboot ก่อนติดตั้ง: sudo reboot"
