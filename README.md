# Enterprise Linux Homelab Infrastructure (2-Node Bare-Metal Cluster)

Production-grade **2-node bare-metal Ubuntu Server 26.04.1 LTS** homelab cluster (`ariff.lab` + `storage-svr`) engineered for pure-AC UPS resilience, deterministic Gigabit Ethernet (`1000Mb/s Full`, `0.54 ms` East-West RTT), Zero-Trust Cloudflare Tunnel ingress, 3-2-1 disaster recovery, and strict LAN-only IPv4/IPv6 SecOps hardening.

## Cluster Hardware & L1/L2 Fabric

| Layer / Node | Hostname / IP | Hardware & Storage | Role & Core Services |
|---|---|---|---|
| **L1 Power Fabric** | — | CyberPower UT800EG UPS -> Starway 5-Gang Non-Surge PDU | Pure-AC power (laptop batteries removed, BIOS Wake-on-AC enabled) |
| **L2 Network Fabric** | `192.168.1.254` (GW) | ZTE ZXHN F620 ONT -> Maxis AR2140 -> TP-Link LS1005G Switch | Cat6 Gigabit Ethernet (`1000Mb/s Full`), `0.54 ms` East-West RTT |
| **Node 1 (Compute & Ingress)** | `ariff.lab` (`192.168.1.62`) | Dell Latitude E6330 + Maiwo 2-Bay USB 3.0 (`/mnt/storage_primary`, `/mnt/storage_backup`, MergerFS) | 22 Docker containers (Pi-hole v6, NGINX, `cloudflared`, Grafana, Prometheus, Uptime Kuma, Vaultwarden, Nextcloud, Portainer, Czkawka, OpenRVM, ChargeTrail) |
| **Node 2 (Dedicated Storage)** | `storage-svr` (`192.168.1.63`) | Dell Latitude + Kingston 500 GB SSD (LVM expanded to 438 GB root) | CasaOS (`:80`), Samba (`:445`), headless power-target masking |

## Architecture Overview

```mermaid
flowchart TD
    UPS["CyberPower UT800EG UPS -> Starway Non-Surge PDU"] -.->|"Pure AC + Wake-on-AC"| N1
    UPS -.->|"Pure AC + Wake-on-AC"| N2

    EXT["External Users / Admin"] -->|"HTTPS 443 + Cloudflare Access"| CF["Cloudflare Edge"]
    UR["UptimeRobot (External)"] -->|"HTTPS 5m Poll"| CF
    UR -->|"HTTP 530 Outage Alert"| DISC["Discord #homelab-svr"]
    CF <-->|"HTTP/2 Tunnel"| TUN["homelab_tunnel (ingress stack)"]

    ISP["ZTE F620 ONT -> Maxis AR2140 (192.168.1.254)"] --> SW["TP-Link LS1005G Gigabit Switch"]
    LAN["LAN Clients (192.168.1.0/24)"] --> SW

    subgraph N1["Node 1: ariff.lab (192.168.1.62 | eno1 1000Mb/s)"]
        UFW1["UFW + Fail2ban (LAN-Only 22/tcp, 53/tcp+udp; IPv6 SSH Dropped)"]
        TUN -->|"Docker Internal:80"| NGINX["NGINX Alpine (127.0.0.1:80)"]
        TUN -->|"Docker Internal:80"| PIHOLE["Pi-hole v6 (127.0.0.1:8080 / :53)"]
        TUN -->|"Docker Internal:3001"| KUMA["Uptime Kuma v2 (127.0.0.1:3001)"]
        TUN -->|"Docker Internal:3000"| GRAF["Grafana (127.0.0.1:3000)"]
        TUN -->|"Docker Internal"| APPS["Vaultwarden / Nextcloud / OpenRVM / ChargeTrail / Portainer / Czkawka"]
        PROM["Prometheus (:9090)"] -->|"Scrapes :9100"| NE["node-exporter"]
        GRAF -->|"PromQL"| PROM
        MAIWO["Maiwo 2-Bay USB 3.0 (UUID/nofail + MergerFS)"] --- APPS
    end

    subgraph N2["Node 2: storage-svr (192.168.1.63 | eno1 1000Mb/s)"]
        UFW2["UFW + Fail2ban (LAN-Only 22, 80, 445/tcp; IPv6 SSH Dropped)"]
        CASA["CasaOS (:80) & Samba (:445)"]
        LVM["Kingston 500 GB SSD (438 GB LVM Root)"] --- CASA
    end

    SW -->|"Cat6 1GbE"| UFW1
    SW -->|"Cat6 1GbE (0.54 ms RTT)"| UFW2
    BAK["scripts/backup.sh (cron 20:00 MYT)"] -->|"rclone sync (3-2-1 DR)"| GD["Google Drive"]
```

### Phase 2.1: Local DNS & Network Sinkhole (Pi-hole v6)
- **Service:** Pi-hole DNS Sinkhole (`pihole/pihole:latest`)
- **Ports:** `53/tcp`, `53/udp` (LAN DNS), `127.0.0.1:8080/tcp` (Loopback Web UI via Cloudflare Access)
- **Key Engineering Steps:** Resolved port 53 binding conflict (`systemd-resolved` stub listener) via `/etc/systemd/resolved.conf.d/pihole.conf`, configured `FTLCONF_dns_listeningMode=all`, and isolated secrets in `.env` (`chmod 600`).

### Phase 2.2: Zero-Trust Ingress & Web Portals (`nginx:alpine` + `cloudflared`)
- **Service:** Dedicated `~/homelab/ingress` stack (`homelab_tunnel`) routing to loopback-only NGINX (`127.0.0.1:80`) with `:ro` volume mounts.
- **Portals:** Public portfolio (`ariffzakaria.dev`), Public NOC (`lab.ariffzakaria.dev`), Zero-Trust Admin Console (`admin.ariffzakaria.dev`), plus isolated app routes (`openrvm`, `chargetrail`, `vault`, `cloud`, `kuma`, `grafana`, `pihole`, `portainer`).

### Phase 2.3: Full-Stack & Out-of-Band Observability
- **Internal Availability:** Uptime Kuma v2 (`127.0.0.1:3001`) monitoring HTTP, DNS, ICMP, and Docker states (`/var/run/docker.sock:ro`) with Discord webhook alerts.
- **External Synthetic Monitoring:** UptimeRobot polling `https://ariffzakaria.dev` every 5 minutes to detect host power/ISP outages (`HTTP 530`) and dispatch Discord alerts independently of `ariff.lab`.
- **Metrics & Dashboards:** `node_exporter` (`:9100`) -> Prometheus (`:9090`, 15d TSDB retention) -> Grafana (`127.0.0.1:3000`, Dashboard 1860).

### Phase 3.1: Host Security Hardening (UFW, OpenSSH, Fail2ban, Unattended Upgrades)
- **Firewall (`ufw`):** Default-deny ingress on both nodes with strict LAN-only IPv4 scoping (`192.168.1.0/24`) and public IPv6 SSH explicitly dropped. All Node 1 web UIs remain bound to `127.0.0.1` behind Cloudflare Tunnel + Access.
- **SSH & Intrusion Prevention:** `ed25519` key-only SSH (`/etc/ssh/sshd_config.d/01-homelab-hardening.conf`), `fail2ban` (`sshd` jail with `systemd` backend on both nodes), and `unattended-upgrades`.

### Phase 3.2: 3-2-1 Disaster Recovery & Self-Healing
- **Automation:** Daily `cron` Bash script (`set -euo pipefail`) creating `chmod 600 .tar.gz` archives with 7-day rolling retention and off-site `rclone` sync to Google Drive (`drive:homelab-backups`).
- **Self-Healing:** Wired `eno1` L3 network watchdog (`homelab-net-watchdog.service/.timer`) and TLP power tuning (`configs/tlp/01-headless-server.conf`).

### Phase 4.1: Application Hosting, Storage Pools & CI/CD
- **Stacks:** `openrvm-cloud` (Vue 3, FastAPI, PostgreSQL 16, Redis 7), `chargetrail-v2` (Flutter/Web, FastAPI) with a self-hosted GitHub Actions runner, `vaultwarden`, `nextcloud` (backed by Maiwo 2-Bay USB 3.0 UUID/`nofail` mounts + MergerFS), `portainer`, and `czkawka`.

### Phase 5.1 & 5.2: 2-Node Expansion, Wired Gigabit Fabric & Cluster SecOps Parity
- **L1/L2 Upgrade:** Eliminated Wi-Fi instability by blacklisting `iwlwifi` (`configs/modprobe.d/blacklist-wifi.conf`), deploying `e1000e-offload-fix.service` (`ethtool -K eno1 tso off gso off gro off`) on both nodes to prevent Intel NIC TX hangs, and migrating to Cat6 Gigabit switching (`0.54 ms` East-West RTT) on pure-AC UPS power.
- **Node 2 (`storage-svr` / `192.168.1.63`):** Provisioned Ubuntu Server 26.04.1 LTS, expanded Kingston 500 GB SSD LVM root to 438 GB, masked `systemd` sleep/suspend/hibernate targets, deployed CasaOS (`:80`) & Samba (`:445`), and enforced identical UFW LAN-only + Fail2ban SecOps parity.
