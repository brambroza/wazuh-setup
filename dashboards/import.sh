#!/usr/bin/env bash
# import dashboard เข้า Wazuh Dashboard (ใช้ id ของ index pattern wazuh-alerts-* ในเครื่องจริง)
# usage: sudo ./dashboards/import.sh [file.ndjson]
#   DASH_URL=https://localhost (default)
source "$(dirname "$0")/../lib/common.sh"
require_root

FILE="${1:-$(dirname "$0")/multi-site-overview.ndjson}"
DASH="${DASH_URL:-https://localhost}"
[[ -f "$FILE" ]] || fail "ไม่พบไฟล์ $FILE"

AP=$(cat /root/wazuh-admin.pass 2>/dev/null) || true
[[ -z "$AP" ]] && { read -rsp "indexer admin password: " AP; echo; }

IP_ID=$(curl -sk -u "admin:$AP" "$DASH/api/saved_objects/_find?type=index-pattern&per_page=100" \
  | python3 -c 'import sys,json
d=json.load(sys.stdin)
print(next((o["id"] for o in d.get("saved_objects",[]) if o["attributes"]["title"]=="wazuh-alerts-*"),""))')
[[ -n "$IP_ID" ]] || fail "ไม่พบ index pattern wazuh-alerts-* (รหัสผิด หรือยังไม่เคยเปิด Dashboard)"
info "index pattern id = $IP_ID"

TMP=$(mktemp --suffix=.ndjson)
trap 'rm -f "$TMP"' EXIT
python3 - "$FILE" "$IP_ID" > "$TMP" <<'PY'
import sys, json
src, ip = sys.argv[1], sys.argv[2]
for line in open(src, encoding="utf-8"):
    o = json.loads(line)
    for r in o.get("references", []):
        if r["type"] == "index-pattern":
            r["id"] = ip
    print(json.dumps(o, ensure_ascii=False))
PY

RES=$(curl -sk -u "admin:$AP" -X POST "$DASH/api/saved_objects/_import?overwrite=true" \
  -H "osd-xsrf: true" --form file=@"$TMP")
unset AP
if echo "$RES" | grep -q '"success":true'; then
  info "import สำเร็จ: $(echo "$RES" | grep -o '"successCount":[0-9]*')"
  echo "เปิด: Dashboard ☰ → Dashboards → 'GO Along - Multi-site Security Overview'"
else
  fail "import ไม่สำเร็จ: $RES"
fi
