# Synology NAS → Wazuh

**ไม่ลง agent บน DSM** (ไม่รองรับ และหายเมื่อ update DSM) — ใช้ syslog แทน

## 1. ที่ collector / central
```bash
sudo ./syslog/enable-syslog-input.sh            # ครั้งแรกครั้งเดียว
sudo ./syslog/add-syslog-source.sh synology-<site> <nas-ip>
```

## 2. ที่ DSM 7
1. Package Center → ติดตั้ง **Log Center**
2. Log Center → **Log Sending** → ✅ Send logs to a syslog server
   - Server: IP ของ collector · Port `514` · Protocol **UDP** · Format **BSD**
   - Apply (มีปุ่ม Send test log ให้กดทดสอบ)
3. Control Panel → File Services → SMB → Advanced → เปิด **transfer logs**
   (ใช้จับการแก้/ลบไฟล์จำนวนมาก = พฤติกรรม ransomware)

## 3. Decoder + rule (แจ้งเตือนใน Dashboard)
```bash
sudo ./devices/synology/install.sh
```
| Rule | Level | เหตุการณ์ |
|---|---|---|
| 100201 | 3 | login สำเร็จ |
| 100202 | 10 | login ด้วย admin / root |
| 100203 | 8 | login นอกเวลางาน (20:00–06:00) |
| 100204 | 5 | login ผิด |
| 100205 | 10 | brute force (ผิด 5 ครั้ง / 2 นาที จาก IP เดียว) |
| 100206 | 10 | Auto Block บล็อก IP |
| 100210 / 100211 | 5 / 10 | เปิด service / เปิด SSH, Telnet, rsync, FTP |
| 100212 | 3 | ปิด service |
| 100220 | 2 | เข้า shared folder (ไม่ขึ้น alert, เกิดบ่อย) |

Dashboard → Threat Hunting → `rule.groups: synology`

ยังไม่มี: rule ลบ/แก้ไฟล์จำนวนมาก (ransomware) — ต้องได้ตัวอย่าง SMB transfer log ก่อน

## 4. Hardening ที่ NAS (สำคัญกว่า monitor)
- [ ] Immutable Snapshot (Snapshot Replication, DSM 7.2+)
- [ ] Hyper Backup ไปที่อื่นนอก NAS
- [ ] ปิด user `admin` default · เปิด 2FA · เปิด Auto Block
- [ ] ไม่เปิด DSM/SMB ออก internet
- [ ] SNMP → Zabbix (disk / RAID / อุณหภูมิ)
