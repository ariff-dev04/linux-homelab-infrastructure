#!/usr/bin/env bash
set -euo pipefail

SRC="/mnt/storage-primary/"
DST="/mnt/storage-backup/"
LOG="/home/arifflabs/backups/storage-mirror.log"

if ! mountpoint -q /mnt/storage-primary || ! mountpoint -q /mnt/storage-backup; then
  echo "[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: One or both storage drives are not mounted. Aborting mirror." | tee -a "${LOG}"
  exit 1
fi

echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Starting rsync mirror (${SRC} -> ${DST})..." | tee -a "${LOG}"
sudo rsync -a --delete --stats "${SRC}" "${DST}" >> "${LOG}" 2>&1
echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Storage mirror completed successfully." | tee -a "${LOG}"
