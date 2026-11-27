# Standard Operating Procedure (SOP): 24/7 Operation & Post-Power-Outage Recovery

**Document ID:** `SOP-OPS-001`  
**Target Host:** `homelab-svr` (`192.168.1.62` / Ubuntu Server 26.04.1 LTS)  
**Operating Mode:** 24/7 Unattended Headless Server

## 1. Post-Outage OSI Verification Checklist
After an unexpected electricity cut or hard reboot, run these checks from Layer 1 to Layer 7:

1. **L1-L3 (Storage, Memory & Network):**
```bash
df -h / && free -m && lsblk
ip -br -4 a show wlp2s0
systemctl status homelab-net-watchdog.timer --no-pager
ping -c 3 1.1.1.1
```

2. **L4 (Firewall & Loopback Ports):**
```bash
sudo ufw status numbered
sudo ss -tulnp | grep -E ':(22|53|80|3000|3001|8000|8002|8080|8081|8085|8086)\b'
```

3. **L5-L7 (Docker Stacks, Tunnel & Public Edge):**
```bash
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
docker logs --tail 20 homelab_tunnel
dig @127.0.0.1 google.com +short
curl -sI https://ariffzakaria.dev | head -n 5
```

## 2. Planned Maintenance Shutdown
If you must power down `homelab-svr` manually:
```bash
sudo shutdown -h now
```
