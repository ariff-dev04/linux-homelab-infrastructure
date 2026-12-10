# CIS-Aligned 2-Node Host, Network & SSH Security Hardening

## 1. Uncomplicated Firewall (UFW) Least-Privilege Policy (2-Node Cluster)

- **Default Policy (Both Nodes):** `deny (incoming)`, `allow (outgoing)`, `deny (routed)`
- **IPv6 Exposure Mitigation:** Public IPv6 SSH (`22/tcp`) is explicitly dropped on both nodes to eliminate dual-stack residential Fiber WAN exposure; all administrative and storage ingress is strictly scoped to **LAN-only IPv4 (`192.168.1.0/24`)**.

| Node | IPv4 Address | Permitted Ingress Rules | IPv6 SSH | Loopback / Zero-Trust Isolation |
|---|---|---|---|---|
| **Node 1 (`ariff.lab`)** | `192.168.1.62` | `22/tcp` from `192.168.1.0/24`; `53/tcp` & `53/udp` (Pi-hole v6 DNS) | Dropped | `127.0.0.1` binding for NGINX (`:80`), Grafana (`:3000`), Uptime Kuma (`:3001`), Pi-hole Admin (`:8080`), and all app stacks via `homelab_tunnel` + Cloudflare Access |
| **Node 2 (`storage-svr`)** | `192.168.1.63` | `22/tcp` (SSH), `80/tcp` (CasaOS), `445/tcp` (Samba) strictly from `192.168.1.0/24` | Dropped | LAN-only dedicated storage plane (zero public WAN ingress) |

## 2. OpenSSH Daemon Hardening (`/etc/ssh/sshd_config.d/01-homelab-hardening.conf`)

- **Cryptographic Auth:** Enforced `ed25519` public-key authentication (`PubkeyAuthentication yes`).
- **Brute-Force Mitigation:** Disabled cleartext password authentication (`PasswordAuthentication no`, `KbdInteractiveAuthentication no`) and restricted `MaxAuthTries 3`.
- **Privilege Escalation Control:** Disabled direct root login (`PermitRootLogin no`).
- **Precedence Troubleshooting:** Named drop-in file `01-homelab-hardening.conf` to precede Ubuntu `50-cloud-init.conf` under OpenSSH first-match-wins parsing rules; verified runtime config via `sudo sshd -T` and tested with `ssh -o PubkeyAuthentication=no`.

## 3. Intrusion Prevention & Hardware Attack-Surface Reduction (Phase 5.2 Parity)

- **Fail2ban (`sshd` Jail):** Installed and active on **both** `ariff.lab` and `storage-svr` using the `systemd` journal backend to automatically ban repeated SSH authentication failures.
- **Wireless Radio Removal:** Blacklisted `iwlwifi` (`/etc/modprobe.d/blacklist-wifi.conf`) on both bare-metal nodes to eliminate unused Wi-Fi attack surfaces and enforce deterministic Cat6 Gigabit Ethernet (`eno1`).
- **NIC Reliability Guardrail:** Deployed `e1000e-offload-fix.service` (`ethtool -K eno1 tso off gso off gro off`) on both nodes to prevent Intel `e1000e` TX hangs under load.
- **Automated Patching:** Enabled `unattended-upgrades` for timely security patching.
