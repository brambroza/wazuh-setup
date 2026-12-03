#!/usr/bin/env bash
# เปิด rsyslog รับ syslog UDP/TCP 514 — ใช้บน central (ถ้าอุปกรณ์อยู่ network เดียวกัน) หรือ collector ที่ site
# usage: sudo ./syslog/enable-syslog-input.sh
source "$(dirname "$0")/../lib/common.sh"
require_root

cat > /etc/rsyslog.d/10-remote-input.conf <<'CONF'
module(load="imudp")
input(type="imudp" port="514")
module(load="imtcp")
input(type="imtcp" port="514")
CONF
systemctl restart rsyslog
ss -ulnp | grep -q ':514 .*rsyslogd' && info "rsyslog listen 514/udp+tcp" || fail "rsyslog ไม่ listen 514"
echo "ขั้นต่อไป: sudo ./syslog/add-syslog-source.sh <name> <device-ip>"
