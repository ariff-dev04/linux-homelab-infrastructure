# Standard Operating Procedure (SOP): 24/7 Pure-AC Operation & Post-Power-Outage Recovery

**Document ID:** `SOP-OPS-001` (v3.0)  
**Target Cluster:** Node 1 `ariff.lab` (`192.168.1.62`) & Node 2 `storage-svr` (`192.168.1.63`) — Ubuntu Server 26.04.1 LTS  
**L1 Power Fabric:** CyberPower UT800EG UPS -> Starway 5-Gang Non-Surge PDU -> Both Dell Latitude nodes (internal batteries removed, pure AC, BIOS **Wake on AC** enabled)  
**Operating Mode:** 24/7 Unattended Headless Cluster (`systemd` sleep/suspend/hibernate targets masked)

## 1. Post-Outage OSI Verification Checklist — Node 1 (`ariff.lab` / `192.168.1.62`)

After mains power returns and BIOS Wake-on-AC boots both nodes, verify from Layer 1 to Layer 7:

1. **L1–L3 (Storage Mounts, Memory, Thermals & Wired NIC):**
```bash
df -h / /mnt/storage_primary /mnt/storage_backup && free -m && lsblk
ip -br -4 a show eno1
ethtool eno1 | grep -E "Speed:|Link detected:"
systemctl --failed
systemctl status e1000e-offload-fix.service homelab-net-watchdog.timer --no-pager
ping -c 3 192.168.1.254 && ping -c 3 1.1.1.1
```

2. **L4 (Firewall LAN-Only Policy, Fail2ban & Listening Ports):**
```bash
sudo ufw status numbered
sudo fail2ban-client status sshd
sudo ss -tulnp | grep -E ':(22|53|80|3000|3001|8080|8089)\b'
```

3. **L5–L7 (22 Docker Containers, Tunnel & Public Edge):**
```bash
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
docker logs --tail 20 homelab_tunnel
dig @127.0.0.1 google.com +short
curl -sI https://ariffzakaria.dev | head -n 5
```

## 2. Post-Outage OSI Verification Checklist — Node 2 (`storage-svr` / `192.168.1.63`)

```bash
# L1–L3: LVM Root (438 GB), Wired Gigabit Link & Unit Health
df -h / && free -m && lsblk
ip -br -4 a show eno1
ethtool eno1 | grep -E "Speed:|Link detected:"
systemctl --failed
systemctl status e1000e-offload-fix.service --no-pager
ping -c 3 192.168.1.62

# L4–L7: LAN-Only UFW (22/80/445), Fail2ban, CasaOS & Samba
sudo ufw status numbered
sudo fail2ban-client status sshd
sudo ss -tulnp | grep -E ':(22|80|445)\b'
```

## 3. Planned Maintenance Shutdown (Graceful Order)

To preserve database integrity and prevent USB storage/Samba corruption before cutting UPS/PDU power:

1. **Node 2 (`storage-svr`):** Ensure no active Samba file transfers, then run `sudo shutdown -h now`.
2. **Node 1 (`ariff.lab`):** Flush filesystems and power off cleanly via `sync && sudo shutdown -h now`.
3. Wait for both chassis LEDs to turn off completely before switching off the Starway PDU or CyberPower UPS.
