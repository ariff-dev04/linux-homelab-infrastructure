# Standard Operating Procedure (SOP): 2-Node L2/L3 Wired Network Outage & SSH Recovery

**Document ID:** `SOP-NET-002` (v3.0)  
**Target Cluster:** Node 1 `ariff.lab` (`192.168.1.62`) & Node 2 `storage-svr` (`192.168.1.63`) — Ubuntu Server 26.04.1 LTS  
**L2 Fabric:** ZTE ZXHN F620 ONT -> Maxis AR2140 (`192.168.1.254`) -> TP-Link LS1005G Gigabit Switch -> Cat6 (`1000Mb/s Full`, `0.54 ms` East-West RTT)  
**Primary Interface:** `eno1` (Intel `e1000e` Gigabit Ethernet; `iwlwifi` blacklisted on both nodes)  
**Automated Mitigation:** `e1000e-offload-fix.service` (both nodes) + `homelab-net-watchdog.timer` on Node 1 (`eno1`, 60s interval)

## 1. Symptoms & Failure Indicators

| Layer | Symptom Observed | Root Cause |
|---|---|---|
| **L1/L2 (Physical / Link)** | `ethtool eno1` shows `Link detected: no` or `100Mb/s` fallback | Loose Cat6 patch cable, switch port fault, or TP-Link LS1005G power loss. |
| **L2 (NIC Driver)** | `dmesg -T` logs `e1000e ... Detected Hardware Unit Hang` | Intel `e1000e` TSO/GSO/GRO hardware offloading bug triggered under load. |
| **L3 (Client / Routing)** | `ssh: connect to host 192.168.1.62/63 port 22: Connection timed out` | Interface down, static route missing, or client outside LAN `192.168.1.0/24` (blocked by UFW LAN-only policy). |
| **L7 (Public Ingress)** | `HTTP 530` (Cloudflare Origin DNS Error) | Outbound tunnel container (`homelab_tunnel`) on Node 1 lost WAN routing. |

## 2. Permanent Prevention & Self-Healing Architecture

1. **Deterministic Wired Fabric:** Disabled wireless radios via `/etc/modprobe.d/blacklist-wifi.conf` (`blacklist iwlwifi`) on both nodes to eliminate Wi-Fi drops and attack surface.
2. **Intel `e1000e` TX Hang Prevention:** Deployed `/etc/systemd/system/e1000e-offload-fix.service` on both nodes to disable `tso`, `gso`, and `gro` on `eno1` at boot (`ethtool -K eno1 tso off gso off gro off`).
3. **Node 1 L3 Watchdog (`homelab-net-watchdog.timer`):** Pings `192.168.1.254` and `1.1.1.1` every 60s; on failure, bounces `eno1`, runs `networkctl reconfigure eno1` & `netplan apply`, and restarts `homelab_tunnel` and `openrvm_ngrok`.

## 3. Forensic OSI Triage & Manual Console Recovery

Walk up the OSI stack on the affected node before restarting services:

```bash
# L1/L2: Verify physical link speed (expect 1000Mb/s Full) & offload state
ethtool eno1 | grep -E "Speed:|Duplex:|Link detected:"
ethtool -k eno1 | grep -E "tcp-segmentation-offload|generic-segmentation-offload|generic-receive-offload"
dmesg -T | grep -i e1000e | tail -n 15

# L2/L3: Re-apply offload fix, interface state, and Netplan
sudo systemctl restart e1000e-offload-fix.service
sudo ip link set eno1 up
sudo netplan apply
ip -br -4 a show eno1

# L3: Verify Gateway & East-West cluster reachability
ping -c 3 192.168.1.254
ping -c 3 192.168.1.63   # From Node 1 to Node 2 (expect ~0.5 ms RTT)

# L7 (Node 1 only): Restore Cloudflare Tunnel if WAN flapped
docker restart homelab_tunnel
```
