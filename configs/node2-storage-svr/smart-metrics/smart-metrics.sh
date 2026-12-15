#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="/var/lib/prometheus/node-exporter"
OUT_FILE="${OUT_DIR}/smart.prom"
TMP_FILE="${OUT_DIR}/smart.prom.$$"
DEV="/dev/sda"
MODEL="KINGSTON_SA400S3"

mkdir -p "${OUT_DIR}"

SMART_HEALTH=$(/usr/sbin/smartctl -H "${DEV}" 2>/dev/null || true)
SMART_ATTRS=$(/usr/sbin/smartctl -A "${DEV}" 2>/dev/null || true)

HEALTHY=0
if echo "${SMART_HEALTH}" | grep -qiE "PASSED|OK"; then
  HEALTHY=1
fi

TEMP=$(echo "${SMART_ATTRS}" | awk '/Temperature_Celsius|Airflow_Temperature_Cel/ {print $10; exit}')
POH=$(echo "${SMART_ATTRS}" | awk '/Power_On_Hours/ {print $10; exit}')
REALLOC=$(echo "${SMART_ATTRS}" | awk '/Reallocated_Sector_Ct|Reallocated_Event_Count/ {print $10; exit}')
SSD_LIFE=$(echo "${SMART_ATTRS}" | awk '/SSD_Life_Left|Wear_Leveling_Count|Media_Wearout_Indicator/ {print $4; exit}')

{
  echo "# HELP node_smart_healthy SMART overall health status (1=PASSED, 0=FAILED)"
  echo "# TYPE node_smart_healthy gauge"
  echo "node_smart_healthy{device=\"sda\",model=\"${MODEL}\"} ${HEALTHY}"

  if [[ "${TEMP:-}" =~ ^[0-9]+$ ]]; then
    echo "# HELP node_smart_temperature_celsius Drive temperature in Celsius"
    echo "# TYPE node_smart_temperature_celsius gauge"
    echo "node_smart_temperature_celsius{device=\"sda\",model=\"${MODEL}\"} ${TEMP}"
  fi

  if [[ "${POH:-}" =~ ^[0-9]+$ ]]; then
    echo "# HELP node_smart_power_on_hours Drive power-on hours"
    echo "# TYPE node_smart_power_on_hours counter"
    echo "node_smart_power_on_hours{device=\"sda\",model=\"${MODEL}\"} ${POH}"
  fi

  if [[ "${REALLOC:-}" =~ ^[0-9]+$ ]]; then
    echo "# HELP node_smart_reallocated_sectors Reallocated sector count"
    echo "# TYPE node_smart_reallocated_sectors gauge"
    echo "node_smart_reallocated_sectors{device=\"sda\",model=\"${MODEL}\"} ${REALLOC}"
  fi

  if [[ "${SSD_LIFE:-}" =~ ^[0-9]+$ ]]; then
    echo "# HELP node_smart_ssd_life_remaining_percent SSD remaining life percentage (normalized)"
    echo "# TYPE node_smart_ssd_life_remaining_percent gauge"
    echo "node_smart_ssd_life_remaining_percent{device=\"sda\",model=\"${MODEL}\"} ${SSD_LIFE}"
  fi
} > "${TMP_FILE}"

chmod 644 "${TMP_FILE}"
mv "${TMP_FILE}" "${OUT_FILE}"
