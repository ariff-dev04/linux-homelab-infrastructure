#!/usr/bin/env bash
set -euo pipefail
OUT_DIR="/var/lib/node_exporter/textfile"
OUT_FILE="${OUT_DIR}/smart.prom"
TMP_FILE="${OUT_DIR}/smart.prom.$$"

mkdir -p "${OUT_DIR}"

{
  echo "# HELP node_smart_healthy SMART overall health status (1=PASSED, 0=FAILED)"
  echo "# TYPE node_smart_healthy gauge"
  echo "# HELP node_smart_temperature_celsius Drive temperature in Celsius"
  echo "# TYPE node_smart_temperature_celsius gauge"
  echo "# HELP node_smart_power_on_hours Drive power-on hours"
  echo "# TYPE node_smart_power_on_hours counter"
  echo "# HELP node_smart_reallocated_sectors Reallocated sector count"
  echo "# TYPE node_smart_reallocated_sectors gauge"
  echo "# HELP node_smart_ssd_life_remaining_percent SSD remaining life percentage (normalized)"
  echo "# TYPE node_smart_ssd_life_remaining_percent gauge"

  for dev_name in sda sdb sdc; do
    DEV="/dev/${dev_name}"
    [[ -b "${DEV}" ]] || continue

    MODEL=$(lsblk -dn -o MODEL "${DEV}" 2>/dev/null | xargs | tr ' ' '_' || echo "UNKNOWN")
    SMART_HEALTH=$(/usr/sbin/smartctl -H "${DEV}" 2>/dev/null || true)
    SMART_ATTRS=$(/usr/sbin/smartctl -A "${DEV}" 2>/dev/null || true)

    HEALTHY=0
    if echo "${SMART_HEALTH}" | grep -qiE "PASSED|OK"; then
      HEALTHY=1
    fi
    echo "node_smart_healthy{device=\"${dev_name}\",model=\"${MODEL}\"} ${HEALTHY}"

    TEMP=$(echo "${SMART_ATTRS}" | awk '/Temperature_Celsius|Airflow_Temperature_Cel/ {print $10; exit}')
    POH=$(echo "${SMART_ATTRS}" | awk '/Power_On_Hours/ {print $10; exit}')
    REALLOC=$(echo "${SMART_ATTRS}" | awk '/Reallocated_Sector_Ct|Reallocated_Event_Count/ {print $10; exit}')
    SSD_LIFE=$(echo "${SMART_ATTRS}" | awk '/SSD_Life_Left|Wear_Leveling_Count|Media_Wearout_Indicator/ {print $4; exit}')

    [[ "${TEMP:-}" =~ ^[0-9]+$ ]] && echo "node_smart_temperature_celsius{device=\"${dev_name}\",model=\"${MODEL}\"} ${TEMP}"
    [[ "${POH:-}" =~ ^[0-9]+$ ]] && echo "node_smart_power_on_hours{device=\"${dev_name}\",model=\"${MODEL}\"} ${POH}"
    [[ "${REALLOC:-}" =~ ^[0-9]+$ ]] && echo "node_smart_reallocated_sectors{device=\"${dev_name}\",model=\"${MODEL}\"} ${REALLOC}"
    [[ "${SSD_LIFE:-}" =~ ^[0-9]+$ ]] && echo "node_smart_ssd_life_remaining_percent{device=\"${dev_name}\",model=\"${MODEL}\"} ${SSD_LIFE}"
  done
} > "${TMP_FILE}"

chmod 644 "${TMP_FILE}"
mv "${TMP_FILE}" "${OUT_FILE}"
