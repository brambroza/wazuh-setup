#!/usr/bin/env bash
# shared helpers — source this file, do not run it
set -euo pipefail

require_root() { [[ $EUID -eq 0 ]] || { echo "ต้องรันด้วย sudo/root" >&2; exit 1; }; }
info()  { echo -e "\e[32m[OK]\e[0m $*"; }
warn()  { echo -e "\e[33m[WARN]\e[0m $*"; }
fail()  { echo -e "\e[31m[FAIL]\e[0m $*" >&2; exit 1; }

# restart whichever Wazuh daemon exists on this host (manager on central, agent on collector)
restart_wazuh() {
  systemctl daemon-reload
  if systemctl cat wazuh-manager >/dev/null 2>&1; then
    systemctl restart wazuh-manager
  else
    systemctl restart wazuh-agent
  fi
}
