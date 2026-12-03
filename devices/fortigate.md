# Fortigate → Wazuh

Fortigate ลง agent ไม่ได้ ให้ส่ง syslog ไปที่ **collector** (หรือ central ถ้าอยู่ network เดียวกัน)
Wazuh มี decoder/rule ของ Fortigate มาให้แล้ว (`decoder.name: fortigate*`)

## 1. ที่ collector / central
```bash
sudo ./syslog/enable-syslog-input.sh            # ครั้งแรกครั้งเดียว
sudo ./syslog/add-syslog-source.sh fortigate-<site> <fortigate-ip>
```

## 2. ที่ Fortigate (CLI)
```
config log syslogd setting
    set status enable
    set server "<collector-ip>"
    set mode udp
    set port 514
    set format default
end
```
ถ้า collector อยู่คนละ interface ให้กำหนด `set source-ip <ip ของ interface ที่ออกไปหา collector>`

GUI: Log & Report → Log Settings → Remote Logging and Archiving → Send logs to syslog

เลือก log ที่จะส่ง: Log Settings → Event Logging = All, Local Traffic = ตามต้องการ
(Forward traffic ทั้งหมดจะเยอะมาก — เปิดเฉพาะ deny/UTM ก็พอสำหรับ security)

## 3. ทดสอบ
- login admin ผิด 1 ครั้ง → Dashboard → Threat Hunting → `decoder.name: fortigate*`
- ไม่มี log เข้า → ดู [Troubleshooting](../README.md#troubleshooting-syslog)
