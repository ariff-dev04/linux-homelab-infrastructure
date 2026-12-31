# Daily & Weekly Homelab Operations Runbook (2-Node Cluster)

**Cluster:** Node 1 (`homelab-svr` / `192.168.1.62`) & Node 2 (`storage-svr` / `192.168.1.63`)
**Goal:** Maintain 100% fleet health while building daily Linux CLI & Ansible muscle memory.

---

## 1. Daily 5-Minute Morning NOC Sweep

### A. One-Sweep Fleet Audit (Ansible from Node 1)
```bash
cd /home/arifflabs/homelab/ansible
ansible-playbook playbooks/health-check.yml
```
**Verify:**
- `failed=0` and `unreachable=0` on both nodes.
- `EEE status: disabled` on both `eno1` NICs.
- `Failed systemd units: 0` on both nodes.
- Node 1 `/mnt/storage-pool` shows `~915G` mounted (confirms Maiwo USB 3.0 `mergerfs` pool is live).

### B. Manual CLI Muscle-Memory Drill (Pick 2–3 Daily — Type by Hand!)
```bash
# 1. Compute & Storage (Node 1)
uptime && free -h
df -h / /mnt/storage-pool
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT

# 2. Containers & Backups (Node 1)
docker ps --format "table {{.Names}}\t{{.Status}}"
ls -lh /home/arifflabs/backups/ | tail -n 5

# 3. Network & Security (Node 1 or Node 2)
sudo ss -tulnp
sudo fail2ban-client status sshd

# 4. Whole-House DNS Check (Node 2)
dig +short @192.168.1.63 doubleclick.net   # Expect: 0.0.0.0
dig +short @192.168.1.63 google.com        # Expect: valid IP
```

---

## 2. Weekly 15-Minute Maintenance (Every Sunday)

1. **Dry-Run & Apply Safe Patching (Ansible):**
   ```bash
   cd /home/arifflabs/homelab/ansible
   ansible-playbook playbooks/fleet-baseline.yml --check --diff -K
   ansible-playbook playbooks/fleet-baseline.yml -K
   ```
2. **Error Log Sweep (Both Nodes):**
   ```bash
   sudo journalctl -p 3 -xb --since "7 days ago"
   ```
3. **Observability Check:** Review the Sunday `09:00 MYT` Discord weekly health report (SSD wear, temps, disk usage).

---

## 3. Incident Escalation Quick-Reference (OSI L1 -> L7)
1. **L1/L2:** `ethtool eno1` | `sudo journalctl -k --since "today" | grep -iE "e1000e|usb"`
2. **L3:** `ip -4 addr show eno1` | `ip route` | `ping -c 3 192.168.1.254`
3. **L4:** `sudo ss -tulnp` | `sudo ufw status numbered`
4. **L7:** `docker logs <container> --tail 30` | `curl -I http://127.0.0.1:<port>`
