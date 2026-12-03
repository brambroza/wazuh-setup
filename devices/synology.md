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

## 3. ข้อจำกัด
Wazuh **ไม่มี decoder ของ Synology** — log เข้าแต่ยังไม่แยก field / ไม่มี rule แจ้งเตือน
ต้องเพิ่ม custom decoder + rule ใน `/var/ossec/etc/decoders/local_decoder.xml` และ `rules/local_rules.xml`
(เก็บตัวอย่าง log จาก `/var/log/synology-<site>.log` 20–30 บรรทัดก่อนเขียน)

## 4. Hardening ที่ NAS (สำคัญกว่า monitor)
- [ ] Immutable Snapshot (Snapshot Replication, DSM 7.2+)
- [ ] Hyper Backup ไปที่อื่นนอก NAS
- [ ] ปิด user `admin` default · เปิด 2FA · เปิด Auto Block
- [ ] ไม่เปิด DSM/SMB ออก internet
- [ ] SNMP → Zabbix (disk / RAID / อุณหภูมิ)
