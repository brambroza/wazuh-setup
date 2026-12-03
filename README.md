# wazuh-setup

ติดตั้งและดูแล **Wazuh central (all-in-one บน Ubuntu)** สำหรับ GO Along — ดูแลลูกค้าหลายราย หลาย site จาก central เดียว

```
ลูกค้า A site 1 ─┐  agent (PC/server) ──────────────┐
                 │  Fortigate/NAS → collector(agent) ┤ 1514/1515 (allowlist / VPN)
ลูกค้า B site 1 ─┘                                    ▼
                                         Wazuh central (Ubuntu)
                                         indexer + manager + dashboard
                                         SSH/443 เฉพาะ VPN/office
```

| โฟลเดอร์ | ใช้ที่ | ทำอะไร |
|---|---|---|
| `central/` | central | เตรียม OS, ติดตั้ง, hardening, เปลี่ยนรหัส, healthcheck |
| `customer/` | central | onboard ลูกค้า / site (group + label + firewall) |
| `dashboards/` | central | dashboard ดูหลายลูกค้า / site (import ได้ทันที) |
| `agents/` | เครื่องลูกค้า | ติดตั้ง agent Linux / Windows (standalone) |
| `syslog/` | central หรือ collector | รับ syslog จาก Fortigate / switch / NAS |
| `devices/` | — | วิธีตั้งค่าแต่ละอุปกรณ์ |
| `config/` | central | ISM retention policy |

> **ห้ามใส่รหัสใน repo / แชต** — script ถามรหัสเอง หรือเก็บใน `/root/*.pass` (chmod 600)

---

## 1. ติดตั้ง central

สเปก (Wazuh quickstart, เก็บ 90 วัน): 1–25 agents = 4 vCPU/8 GB/50 GB · 26–50 = 8 vCPU/8 GB/100 GB · 51–100 = 8 vCPU/8 GB/200 GB · เกิน 100 → distributed

```bash
git clone https://github.com/brambroza/wazuh-setup.git && cd wazuh-setup

sudo ./central/01-prepare-os.sh wazuh-central && sudo reboot
sudo WAZUH_VERSION=4.14 ./central/02-install-wazuh.sh
sudo ADMIN_CIDRS="10.212.134.0/24" ./central/03-harden.sh      # VPN/LAN office ที่เข้าจัดการได้
sudo ./central/rotate-api-password.sh                           # ครั้งแรกจะถามรหัส wazuh จากไฟล์ .tar
sudo ./central/healthcheck.sh
```

Retention 90 วัน (ใช้กับ index ใหม่):
```bash
curl -sk -u admin:"$(sudo cat /root/wazuh-admin.pass)" -X PUT \
  https://localhost:9200/_plugins/_ism/policies/wazuh-alerts-retention \
  -H 'Content-Type: application/json' -d @config/ism-retention-90d.json
```

Dashboard: `https://<central-ip>` (ผ่าน VPN) · user `admin`

## 2. Onboard ลูกค้า

```bash
sudo MANAGER=<ip/dns ของ central> ./customer/onboard-customer.sh abc 203.0.113.10
```
สร้าง group `cust-abc` + label `customer=abc` + เปิด 1514/1515 ให้ IP site แล้วพิมพ์คำสั่งติดตั้ง agent ให้

ตั้งชื่อเครื่อง: `<ลูกค้า>-<site>-<เครื่อง>` เช่น `abc-bkk-srv01`

แยก site (ใช้ filter ใน dashboard):
```bash
sudo ./customer/add-site.sh abc bkk 203.0.113.10     # group site-abc-bkk + label site=bkk
```
agent ของ site นี้ใช้ `GROUP=cust-abc,site-abc-bkk` (อยู่ 2 group → ได้ label customer + site)

## 3. ติดตั้ง agent

ลงที่: **server ทุกเครื่อง** · PC ฝ่ายบัญชี/HR/ผู้บริหาร/IT ก่อน · collector 1 เครื่องต่อ site (ถ้ามีอุปกรณ์ network)

```bash
# Linux
sudo MANAGER=<central> GROUP=cust-abc NAME=abc-bkk-srv01 VERSION=4.14.1 ./agents/install-agent-linux.sh
```
```powershell
# Windows (Run as Administrator)
.\agents\install-agent-windows.ps1 -Manager <central> -Group cust-abc -Name abc-bkk-pc01 -Version 4.14.1
```
`VERSION` ต้องเท่ากับหรือเก่ากว่า manager (`sudo /var/ossec/bin/wazuh-control info`)

ทดสอบ: login ผิด 2–3 ครั้ง (Windows `runas /user:fakeuser cmd` · Linux `ssh fakeuser@localhost`) → Dashboard → Threat Hunting → `agent.name: abc-bkk-srv01`

## 4. อุปกรณ์ network (syslog)

อุปกรณ์ลง agent ไม่ได้ → ส่ง syslog ไปที่ **collector ที่ site** (Linux + agent) แล้ว agent ส่งต่อแบบเข้ารหัส
ห้ามส่ง syslog ข้าม internet ตรงๆ (ไม่เข้ารหัส) — ถ้าอุปกรณ์อยู่ network เดียวกับ central ใช้ central เป็น collector ได้

```bash
sudo ./syslog/enable-syslog-input.sh
sudo ./syslog/add-syslog-source.sh fortigate-hq 192.168.88.1
sudo ./syslog/add-syslog-source.sh synology-hq 192.168.55.252
```
ตั้งค่าที่อุปกรณ์: [Fortigate](devices/fortigate.md) · [Synology](devices/synology.md)

### Troubleshooting syslog
```bash
sudo ss -ulnp | grep ':514'                 # rsyslog listen?
sudo tcpdump -ni any udp port 514 -c 5      # แพ็กเก็ตมาถึงไหม (ไม่ filter IP เผื่อโดน NAT)
```
| อาการ | สาเหตุ |
|---|---|
| tcpdump ไม่เห็นอะไร | อุปกรณ์ยังไม่ส่ง หรือ firewall ระหว่าง subnet บล็อก — Fortigate: `diagnose sniffer packet any 'udp and port 514' 4 20` |
| เห็นแพ็กเก็ตจาก IP อื่น | โดน NAT → ปิด NAT ใน policy หรือใช้ IP นั้นใน `add-syslog-source.sh` |
| เห็นแพ็กเก็ตแต่ไม่มีไฟล์ log | `sudo journalctl -u rsyslog -n 20` |

## 5. Dashboard หลาย site

```bash
sudo ./dashboards/import.sh
```
Dashboard ☰ → Dashboards → **GO Along - Multi-site Security Overview**

- Filter ลูกค้า → site → เครื่อง ด้านบน · KPI level 10+/12+/agent หลุด · ตารางลูกค้า×site · timeline · alert ด่วนล่าสุด · login ผิด
- ครั้งแรกหลังมี agent ที่มี label แล้ว: Dashboard Management → Index patterns → `wazuh-alerts-*` → 🔄 **Refresh fields** (ให้เห็น `agent.labels.*`)
- แก้แล้วอยาก export กลับเข้า repo: Dashboard Management → Saved objects → Export

## 6. ใช้งานประจำวัน

1. Endpoints summary → agent `Disconnected`?
2. Threat Hunting → `rule.level >= 10` (24 ชม.)
3. Vulnerability Detection → Critical/High ใหม่
4. File Integrity Monitoring → ไฟล์สำคัญถูกแก้

| Level | ความหมาย |
|---|---|
| 0–6 | ข้อมูล |
| 7–9 | ดูรายสัปดาห์ |
| 10–11 | ตรวจภายในวัน |
| 12–15 | ตรวจทันที + แจ้งลูกค้า |

ค้นตามลูกค้า: `agent.labels.customer: abc and rule.level >= 10`

## Security checklist ก่อนรับลูกค้า
- [ ] `healthcheck.sh` PASS ทั้งหมด
- [ ] เปลี่ยนรหัส admin + API แล้ว ไม่มีรหัส default/ที่หลุด
- [ ] จาก internet ยิง 9200 / 55000 ไม่ติด
- [ ] 1514/1515 เปิดเฉพาะ IP site / VPN
- [ ] retention policy + backup (`/var/ossec/etc`, certs, `wazuh-install-files.tar`, VM snapshot)
- [ ] ทดลอง restore แล้ว
