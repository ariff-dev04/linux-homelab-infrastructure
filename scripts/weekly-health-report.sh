#!/usr/bin/env bash
# ==============================================================================
# Script Name: weekly-health-report.sh
# Description: Weekly 2-Node Cluster Health Summary (Prometheus -> Discord)
# Author:      Muhammad 'Ariff
# ==============================================================================

set -euo pipefail

ENV_FILE="/home/arifflabs/.homelab-discord.env"
if [[ ! -f "${ENV_FILE}" ]]; then
  echo "ERROR: Missing ${ENV_FILE}" >&2
  exit 1
fi
# shellcheck source=/dev/null
source "${ENV_FILE}"

# Helper: Query Prometheus inside the container and extract scalar value
prom_query() {
  local expr="$1"
  docker exec prometheus wget -qO- --post-data="query=${expr}" \
    "http://localhost:9090/api/v1/query" \
    | python3 -c "import sys,json; d=json.load(sys.stdin)['data']['result']; print(f'{float(d[0][\"value\"][1]):.1f}' if d else 'N/A')"
}

# Node 1 (ariff.lab) Metrics
N1_RAM=$(prom_query '100 * (1 - (node_memory_MemAvailable_bytes{node="node1-ariff-lab"} / node_memory_MemTotal_bytes{node="node1-ariff-lab"}))')
N1_DISK=$(prom_query '100 - (node_filesystem_avail_bytes{node="node1-ariff-lab",mountpoint="/"} / node_filesystem_size_bytes{node="node1-ariff-lab",mountpoint="/"} * 100)')
N1_UP=$(prom_query '(time() - node_boot_time_seconds{node="node1-ariff-lab"}) / 86400')

# Node 2 (storage-svr) Metrics
N2_RAM=$(prom_query '100 * (1 - (node_memory_MemAvailable_bytes{node="node2-storage-svr"} / node_memory_MemTotal_bytes{node="node2-storage-svr"}))')
N2_DISK=$(prom_query '100 - (node_filesystem_avail_bytes{node="node2-storage-svr",mountpoint="/"} / node_filesystem_size_bytes{node="node2-storage-svr",mountpoint="/"} * 100)')
N2_UP=$(prom_query '(time() - node_boot_time_seconds{node="node2-storage-svr"}) / 86400')
N2_SMART=$(prom_query 'node_smart_healthy{node="node2-storage-svr"}')
N2_LIFE=$(prom_query 'node_smart_ssd_life_remaining_percent{node="node2-storage-svr"}')
N2_TEMP=$(prom_query 'node_smart_temperature_celsius{node="node2-storage-svr"}')

SMART_STATUS="PASSED"
[[ "${N2_SMART}" != "1.0" ]] && SMART_STATUS="CHECK REQUIRED (${N2_SMART})"

DATE_NOW=$(date +'%Y-%m-%d %H:%M MYT')

PAYLOAD=$(python3 -c "
import json
embed = {
  'title': 'Weekly 2-Node Homelab Health Report',
  'description': 'Automated Prometheus telemetry summary (${DATE_NOW})',
  'color': 3066993,
  'fields': [
    {
      'name': 'Node 1: ariff.lab (192.168.1.62)',
      'value': 'Uptime: **${N1_UP} days**\nRAM Used: **${N1_RAM}%**\nRoot Disk: **${N1_DISK}%**',
      'inline': False
    },
    {
      'name': 'Node 2: storage-svr (192.168.1.63)',
      'value': 'Uptime: **${N2_UP} days**\nRAM Used: **${N2_RAM}%**\nRoot/DATA Disk: **${N2_DISK}%**\nSSD SMART: **${SMART_STATUS}** | Life: **${N2_LIFE}%** | Temp: **${N2_TEMP}C**',
      'inline': False
    }
  ]
}
print(json.dumps({'embeds': [embed]}))
")

curl -fsS -H "Content-Type: application/json" -d "${PAYLOAD}" "${DISCORD_WEBHOOK_URL}" >/dev/null
echo "[$(date +'%Y-%m-%d %H:%M:%S')] SUCCESS: Weekly health report sent to Discord."
