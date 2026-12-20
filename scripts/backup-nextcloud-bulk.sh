#!/usr/bin/env bash
# ==============================================================================
# Script Name: backup-nextcloud-bulk.sh
# Description: Dedicated Gigabit LAN-only rsync DR for Nextcloud bulk data
#              (Node 1 -> Node 2 /DATA/Backups/nextcloud-bulk, bypasses GDrive)
# Author:      Muhammad 'Ariff
# ==============================================================================

set -euo pipefail

NODE2_USER="arifflabs"
NODE2_IP="192.168.1.63"
SSH_KEY="/home/arifflabs/.ssh/id_ed25519"
KNOWN_HOSTS="/home/arifflabs/.ssh/known_hosts"
DEST_BASE="/DATA/Backups/nextcloud-bulk"

SRC_NCDATA="/home/arifflabs/homelab/nextcloud/nc-data/"
SRC_STORAGE="/home/arifflabs/homelab/nextcloud/Storage/"

SSH_CMD="ssh -i ${SSH_KEY} -o UserKnownHostsFile=${KNOWN_HOSTS} -o BatchMode=yes -o ConnectTimeout=5"

echo "[$(date +'%Y-%m-%d %H:%M:%S')] Starting Nextcloud Bulk LAN DR -> ${NODE2_IP}"

# Pre-flight reachability check (non-fatal if Node 2 is offline for maintenance)
if ! ${SSH_CMD} "${NODE2_USER}@${NODE2_IP}" "true" 2>/dev/null; then
  echo "[$(date +'%Y-%m-%d %H:%M:%S')] WARN: Node 2 (${NODE2_IP}) unreachable. Skipping sync."
  exit 0
fi

# Sync nc-data (7.0G)
echo "[$(date +'%Y-%m-%d %H:%M:%S')] Syncing nc-data..."
sudo -n /usr/bin/rsync -rlpt --delete --info=stats2 \
  -e "${SSH_CMD}" \
  "${SRC_NCDATA}" \
  "${NODE2_USER}@${NODE2_IP}:${DEST_BASE}/nc-data/"

# Sync Storage (7.9G)
echo "[$(date +'%Y-%m-%d %H:%M:%S')] Syncing Storage..."
sudo -n /usr/bin/rsync -rlpt --delete --info=stats2 \
  -e "${SSH_CMD}" \
  "${SRC_STORAGE}" \
  "${NODE2_USER}@${NODE2_IP}:${DEST_BASE}/Storage/"

echo "[$(date +'%Y-%m-%d %H:%M:%S')] SUCCESS: Nextcloud Bulk LAN DR completed."
