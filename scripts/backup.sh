#!/usr/bin/env bash
# ==============================================================================
# Script Name: backup.sh
# Description: Unified 2-Node 3-2-1 Disaster Recovery Backup Pipeline
#              (Node 1 Local 7-Day + Cross-Node LAN rsync + Google Drive rclone)
# Author:      Muhammad 'Ariff
# ==============================================================================

set -euo pipefail

# 1. Define Variables
SOURCE_DIR="/home/arifflabs/homelab"
BACKUP_DIR="/home/arifflabs/backups"
NODE2_HOST="arifflabs@192.168.1.63"
NODE2_BACKUP_DIR="/DATA/Backups/node1-ariff-lab"
NODE2_STAGING_DIR="${BACKUP_DIR}/node2-sync"
SSH_OPTS="-o BatchMode=yes -o ConnectTimeout=10"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
ARCHIVE_NAME="homelab-backup-${TIMESTAMP}.tar.gz"
LOG_FILE="${BACKUP_DIR}/backup.log"
RETENTION_DAYS=7

# 2. Ensure backup directories exist with strict permissions (Owner Only)
mkdir -p "${BACKUP_DIR}" \
         "${NODE2_STAGING_DIR}/adguardhome/conf" \
         "${NODE2_STAGING_DIR}/Documents" \
         "${NODE2_STAGING_DIR}/Personal"
chmod 700 "${BACKUP_DIR}"

echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Starting unified 2-node homelab backup..." | tee -a "${LOG_FILE}"

# 3. Create compressed tar.gz archive of Node 1 IaC & service configs
# Excludes bulky Nextcloud data blobs (nc-data/Storage) to protect 15 GiB Drive quota
sudo -n /usr/bin/tar -czf "${BACKUP_DIR}/${ARCHIVE_NAME}" \
    --exclude="homelab/nextcloud/nc-data" \
    --exclude="homelab/nextcloud/Storage" \
    -C "/home/arifflabs" "homelab"

# 4. Change ownership of the backup file back to arifflabs and lock permissions
sudo -n /usr/bin/chown arifflabs:arifflabs "${BACKUP_DIR}/${ARCHIVE_NAME}"
chmod 600 "${BACKUP_DIR}/${ARCHIVE_NAME}"

# 5. Calculate backup file size for audit logging
BACKUP_SIZE=$(du -h "${BACKUP_DIR}/${ARCHIVE_NAME}" | cut -f1)
echo "[$(date +'%Y-%m-%d %H:%M:%S')] SUCCESS: Created ${ARCHIVE_NAME} (Size: ${BACKUP_SIZE})" | tee -a "${LOG_FILE}"

# 6. Enforce 7-Day Rolling Retention Policy on Node 1
find "${BACKUP_DIR}" -maxdepth 1 -name "homelab-backup-*.tar.gz" -type f -mtime +${RETENTION_DAYS} -delete
echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Retention cleanup complete (kept last ${RETENTION_DAYS} days)." | tee -a "${LOG_FILE}"

# 7. Cross-Node LAN Sync (Node 1 <-> Node 2: storage-svr / 192.168.1.63)
# Non-fatal on Node 2 downtime so off-site Google Drive sync still completes.
if ssh ${SSH_OPTS} "${NODE2_HOST}" "mkdir -p '${NODE2_BACKUP_DIR}' && chmod 700 '${NODE2_BACKUP_DIR}'" 2>>"${LOG_FILE}"; then
    # 7a. Push Node 1 7-day rolling archives to Node 2 (True 3-2-1: 2nd physical disk)
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Pushing Node 1 archives to ${NODE2_HOST}:${NODE2_BACKUP_DIR}..." | tee -a "${LOG_FILE}"
    if rsync -rlptz --delete --include="homelab-backup-*.tar.gz" --exclude="*" \
        -e "ssh ${SSH_OPTS}" "${BACKUP_DIR}/" "${NODE2_HOST}:${NODE2_BACKUP_DIR}/" >>"${LOG_FILE}" 2>&1; then
        echo "[$(date +'%Y-%m-%d %H:%M:%S')] SUCCESS: Node 1 -> Node 2 archive push complete." | tee -a "${LOG_FILE}"
    else
        echo "[$(date +'%Y-%m-%d %H:%M:%S')] WARN: Node 1 -> Node 2 archive push encountered errors (see log)." | tee -a "${LOG_FILE}"
    fi

    # 7b. Pull Node 2 critical DNS configs & family docs (Excludes Media/Downloads/Gallery/Backups)
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Pulling Node 2 AdGuard Home & critical /DATA folders..." | tee -a "${LOG_FILE}"
    if rsync -rlptz --delete -e "ssh ${SSH_OPTS}" "${NODE2_HOST}:/home/arifflabs/adguardhome/docker-compose.yml" "${NODE2_STAGING_DIR}/adguardhome/" >>"${LOG_FILE}" 2>&1 \
        && ssh ${SSH_OPTS} "${NODE2_HOST}" "sudo -n /usr/bin/cat /home/arifflabs/adguardhome/conf/AdGuardHome.yaml" > "${NODE2_STAGING_DIR}/adguardhome/conf/AdGuardHome.yaml" 2>>"${LOG_FILE}" \
        && chmod 600 "${NODE2_STAGING_DIR}/adguardhome/conf/AdGuardHome.yaml" \
        && rsync -rlptz --delete -e "ssh ${SSH_OPTS}" "${NODE2_HOST}:/DATA/Documents/" "${NODE2_STAGING_DIR}/Documents/" >>"${LOG_FILE}" 2>&1 \
        && rsync -rlptz --delete -e "ssh ${SSH_OPTS}" "${NODE2_HOST}:/DATA/Personal/" "${NODE2_STAGING_DIR}/Personal/" >>"${LOG_FILE}" 2>&1; then
        echo "[$(date +'%Y-%m-%d %H:%M:%S')] SUCCESS: Node 2 -> Node 1 critical config/data pull complete." | tee -a "${LOG_FILE}"
    else
        echo "[$(date +'%Y-%m-%d %H:%M:%S')] WARN: Node 2 -> Node 1 pull encountered errors (check permissions in log)." | tee -a "${LOG_FILE}"
    fi
else
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] WARN: Node 2 (${NODE2_HOST}) unreachable over SSH; skipping LAN sync." | tee -a "${LOG_FILE}"
fi

# 8. Off-Site Sync to Google Drive (3-2-1 DR Strategy)
echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: Syncing backups off-site to drive:homelab-backups..." | tee -a "${LOG_FILE}"
rclone sync "${BACKUP_DIR}" "drive:homelab-backups" --log-file="${LOG_FILE}" --log-level=INFO
echo "[$(date +'%Y-%m-%d %H:%M:%S')] SUCCESS: Off-site rclone sync complete." | tee -a "${LOG_FILE}"
