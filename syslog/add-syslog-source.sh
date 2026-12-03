#!/usr/bin/env bash
# เพิ่มอุปกรณ์ที่ส่ง syslog (Fortigate, switch, Synology ฯลฯ) ให้ Wazuh อ่าน
# usage: sudo ./syslog/add-syslog-source.sh <name> <device-ip>
#   ex:  sudo ./syslog/add-syslog-source.sh fortigate-hq 192.168.88.1
#        sudo ./syslog/add-syslog-source.sh synology 192.168.55.252
# ทำ: rsyslog แยกไฟล์ตาม IP → ufw เปิด 514 ให้ IP นั้น → localfile ใน ossec.conf → logrotate
source "$(dirname "$0")/../lib/common.sh"
require_root

NAME="${1:?usage: add-syslog-source.sh <name> <device-ip>}"
SRC="${2:?usage: add-syslog-source.sh <name> <device-ip>}"
[[ "$NAME" =~ ^[a-z0-9-]+$ ]] || fail "ชื่อใช้ได้แค่ a-z 0-9 -"
[[ -f /etc/rsyslog.d/10-remote-input.conf ]] || fail "รัน ./syslog/enable-syslog-input.sh ก่อน"
LOG="/var/log/$NAME.log"
OSSEC=/var/ossec/etc/ossec.conf

# 1. rsyslog: แยก log ของ IP นี้ไปไฟล์ของตัวเอง
cat > "/etc/rsyslog.d/20-$NAME.conf" <<CONF
if \$fromhost-ip == '$SRC' then $LOG
& stop
CONF
systemctl restart rsyslog
info "rsyslog: $SRC → $LOG"

# 2. firewall
if ufw status | grep -q "Status: active"; then
  ufw allow from "$SRC" to any port 514 comment "syslog $NAME" >/dev/null
  info "ufw 514 ← $SRC"
fi

# 3. Wazuh localfile (ข้ามถ้ามีแล้ว)
if grep -q "<location>$LOG</location>" "$OSSEC"; then
  warn "ossec.conf มี $LOG อยู่แล้ว"
else
  cp "$OSSEC" "$OSSEC.bak-$(date +%F-%H%M)"
  cat >> "$OSSEC" <<XML

<ossec_config>
  <localfile>
    <log_format>syslog</log_format>
    <location>$LOG</location>
  </localfile>
</ossec_config>
XML
  info "เพิ่ม $LOG ใน ossec.conf (backup ไว้แล้ว)"
fi

# 4. logrotate
cat > "/etc/logrotate.d/syslog-$NAME" <<ROT
$LOG {
  daily
  rotate 7
  compress
  delaycompress
  missingok
  notifempty
  postrotate
    /usr/lib/rsyslog/rsyslog-rotate
  endscript
}
ROT

restart_wazuh
info "เสร็จ — ทดสอบ: sudo tcpdump -ni any port 514 and host $SRC -c 5  และ  sudo tail -f $LOG"
