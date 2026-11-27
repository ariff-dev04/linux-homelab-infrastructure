# CIS-Aligned Host & SSH Security Hardening

## 1. Uncomplicated Firewall (UFW) Least-Privilege Policy
- **Default Policy:** `deny (incoming)`, `allow (outgoing)`, `deny (routed)`
- **Permitted Ingress Ports (IPv4 & IPv6):**
  - `22/tcp` — OpenSSH Server (Key-Auth Only)
  - `53/tcp` & `53/udp` — Pi-hole v6 DNS Sinkhole
- **Loopback-Only Services (Zero LAN/WAN Exposure):**
  - `127.0.0.1:80/tcp` (NGINX), `127.0.0.1:3000/tcp` (Grafana), `127.0.0.1:3001/tcp` (Uptime Kuma), `127.0.0.1:8080/tcp` (Pi-hole Admin), and all application UIs/APIs are reachable only via `homelab_tunnel` + Cloudflare Access.

## 2. OpenSSH Daemon Hardening (`/etc/ssh/sshd_config.d/01-homelab-hardening.conf`)
- **Cryptographic Auth:** Enforced `ed25519` public-key authentication (`PubkeyAuthentication yes`).
- **Brute-Force Mitigation:** Disabled cleartext password authentication (`PasswordAuthentication no`, `KbdInteractiveAuthentication no`) and restricted `MaxAuthTries 3`.
- **Privilege Escalation Control:** Disabled direct root login (`PermitRootLogin no`).
- **Precedence Troubleshooting:** Named drop-in file `01-homelab-hardening.conf` to precede Ubuntu `50-cloud-init.conf` under OpenSSH first-match-wins parsing rules; verified runtime config via `sudo sshd -T` and tested with `ssh -o PubkeyAuthentication=no`.
