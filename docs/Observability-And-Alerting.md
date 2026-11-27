# Observability & Out-of-Band Alerting Architecture

## 1. Two-Tier Monitoring Design
| Tier | Tool | Location | What It Detects |
|:---|:---|:---|:---|
| **Internal** | Uptime Kuma v2 (`127.0.0.1:3001`) + Prometheus/Grafana | `homelab-svr` (Docker) | Container crashes, high CPU/RAM, local DNS/HTTP failures. |
| **Out-of-Band** | UptimeRobot (5-min HTTP/S poll) | External Cloud | Host power loss, ISP outage, or `homelab_tunnel` failure (`HTTP 530`). |

## 2. Why Out-of-Band Monitoring Is Required
Because Uptime Kuma runs on `homelab-svr` itself, a sudden power cut terminates Kuma before it can dispatch a Discord webhook. UptimeRobot polls `https://ariffzakaria.dev` from outside the LAN and sends **DOWN** / **UP** alerts directly to `#homelab-svr` on Discord.
