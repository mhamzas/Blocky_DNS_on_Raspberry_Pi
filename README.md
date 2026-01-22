# Blocky DNS Stack on Raspberry Pi

Network-wide ad/tracker blocking, DNS caching, and monitoring running on a Raspberry Pi 3B+ using Blocky, Docker, Prometheus, and Grafana.

## Overview

This project provides:

- **Blocky DNS** as the primary resolver for the home network
- **Regex-based blocking** for rotating spam domains (e.g. 1xbet variants)
- **Custom whitelist/blacklist** managed via simple text files and a helper script
- **Warmup script** to pre-fill the DNS cache after reboot
- **Prometheus + Grafana + Node Exporter** for DNS and Pi hardware metrics
- **Blocky-UI** for visual query logs

All of this runs in Docker on a Raspberry Pi (tested on Pi 3B+).

---

## Directory Structure

```
~/blocky-dns/
├── config.yml            # Blocky configuration
├── docker-compose.yml    # All services: Blocky, UI, Prometheus, Grafana, Node Exporter
├── regex-blocklist.txt   # Regex-based blocking rules
├── warmup.sh             # DNS cache warmup script
├── adddomain.sh          # CLI helper for whitelist/blacklist management
├── lists/
│   ├── whitelist.txt     # Custom allowlist domains (one per line)
│   └── blacklist.txt     # Custom blocklist domains (one per line)
├── logs/                 # Blocky query logs
├── prometheus.yml        # Prometheus scrape config
├── prometheus-data/      # Prometheus TSDB
└── grafana-data/         # Grafana data (dashboards, users, etc.)
```

---

## Services

All services are defined in `docker-compose.yml` and share a common Docker network.

| Service | Port (host) | Purpose |
|---------|-------------|---------|
| blocky | 53/udp,tcp | DNS resolver with blocking |
| Blocky API | 4000 | HTTP API & Prometheus `/metrics` endpoint |
| blocky-ui | 3000 | Web UI for queries & status |
| prometheus | 9090 | Metrics collection |
| grafana | 3001 | Dashboards |
| node-exporter | 9100 | Pi hardware metrics |

Start everything:

```bash
cd ~/blocky-dns
docker compose up -d
```

Check status:

```bash
docker compose ps
```

---

## Blocky Configuration (config.yml)

Key behaviors:

- **Upstreams:** Cloudflare `1.1.1.1` and Google `8.8.8.8` with `parallel_best` strategy
- **Caching** with prefetching to keep popular domains warm
- **Remote blocklists** and whitelists via URLs (auto-updated every 4 hours)
- **Local text files** for custom allow/block rules
- **Regex file** for pattern-based blocks

Example `blocking` section:

```yaml
blocking:
  loading:
    refreshPeriod: 4h
    downloads:
      timeout: 60s
      attempts: 5

  denylists:
    ads-remote:
      - https://adaway.org/hosts.txt
      - https://raw.githubusercontent.com/hagezi/dns-blocklists/main/hosts/pro.txt

    ads-custom:
      - /regex-blocklist.txt
      - /app/lists/blacklist.txt

  allowlists:
    google-services-remote:
      - https://raw.githubusercontent.com/anudeepND/whitelist/master/domains/whitelist.txt

    google-services-custom:
      - /app/lists/whitelist.txt

  clientGroupsBlock:
    default:
      - ads-remote
      - ads-custom
    "0.0.0.0/0":
      - ads-remote
      - ads-custom
    "::/0":
      - ads-remote
      - ads-custom
```

**Note:** Remote list URLs live in `config.yml` (rare changes, restart required). Day-to-day domain tweaks use `lists/*.txt` files (instant refresh via API).

---

## Custom Lists

### Whitelist – `lists/whitelist.txt`

Domains here bypass blocking. Example entries:

```
# Google Shopping & ad click tracking that must work
googleadservices.com
www.googleadservices.com
doubleclick.net
googlesyndication.com
googletagmanager.com
googletagservices.com
shopping.google.com
shopping.google.co.nz
```

### Blacklist – `lists/blacklist.txt`

Domains here are always blocked:

```
# Example custom blocks
annoying-ads.example
tracker.somedomain.com
```

### Regex Blocklist – `regex-blocklist.txt`

Pattern-based blocking for families of domains (e.g., rotating gambling spam):

```
# Block all 1xbet variants (rotating domains)
/1x[a-z-]+\.(com|world|live|xyz|site|online|top|net)/

# Common ad/tracking patterns
/^(.+[_.-])?ad[sxv]?[0-9]*[_.-]/
/^(.+[_.-])?adse?rv(er?|ice)?s?[0-9]*[_.-]/
/^(.+[_.-])?telemetry[_.-]/
```

---

## Warmup Script (warmup.sh)

Pre-populates the Blocky cache with commonly-used NZ, work, and CDN domains on boot.

**Features:**
- Queries both `A` and `AAAA` records (IPv4 + IPv6)
- Waits until Blocky responds before running
- Completes in ~15-20 seconds on Pi 3B+
- Warms ~80 domains (160 total records)

Run manually:

```bash
cd ~/blocky-dns
./warmup.sh
```

Auto-run at boot via crontab:

```bash
crontab -e
```

Add:

```
@reboot sleep 30 && /home/hamza/blocky-dns/warmup.sh
```

**Why needed:** Blocky doesn't persist cache across restarts. This script plus prefetching keeps DNS fast after reboots.

---

## Domain Management Helper (adddomain.sh)

CLI utility to add/remove/list domains in `whitelist.txt` and `blacklist.txt` with instant API refresh.

### Setup

Make executable and add alias:

```bash
chmod +x ~/blocky-dns/adddomain.sh

# Add to ~/.bashrc
echo "alias blocky-add='~/blocky-dns/adddomain.sh'" >> ~/.bashrc
source ~/.bashrc
```

### Usage

```bash
blocky-add -a <add|remove|list> -t <white|block> -d <domain> [-c <comment>]
```

**Actions:**
- `add` (default) – Add domain to list
- `remove` / `rm` – Remove domain from list
- `list` / `ls` – View list contents

**Types:**
- `whitelist` / `white` – Allow domain
- `block` / `black` – Block domain

**Options:**
- `-d domain` – Domain name (e.g., google.com)
- `-c comment` – Optional note (stored inline in file)

### Examples

**Add to whitelist:**

```bash
blocky-add -t white -d googleadservices.com -c "Google Shopping redirect"
```

**Block a domain:**

```bash
blocky-add -t block -d annoying-ads.com -c "Popup spam"
```

**Remove from whitelist:**

```bash
blocky-add -a rm -t white -d old-domain.com
```

**List entries:**

```bash
blocky-add -a list              # both lists
blocky-add -a list -t white     # whitelist only
blocky-add -a list -t block     # blocklist only
```

**How it works:** The script edits the text file and calls `POST http://localhost:4000/api/blocking/refresh` so changes apply instantly without restarting Blocky.

---

## Monitoring Stack

### Blocky-UI

**URL:** `http://PI_IP:3000`

Features:
- Real-time query log
- Basic statistics (blocked %, cache hits)
- Upstream DNS performance

### Prometheus

**URL:** `http://PI_IP:9090`

Scrapes metrics from:
- Blocky at `http://blocky:4000/metrics`
- Node Exporter at `localhost:9100`

Configuration: `prometheus.yml`

```yaml
scrape_configs:
  - job_name: 'blocky'
    static_configs:
      - targets: ['blocky:4000']

  - job_name: 'raspberry-pi'
    static_configs:
      - targets: ['localhost:9100']
```

### Grafana

**URL:** `http://PI_IP:3001`  
**Login:** admin / admin (change on first login)

**Dashboards available:**

**Blocky DNS Monitoring:**
- Query rate (queries/second)
- Block ratio (percentage blocked)
- Cache hit rate
- Upstream response time
- Query types breakdown (A, AAAA, TXT, etc.)

**Raspberry Pi System:**
- CPU usage and temperature
- RAM usage
- Disk space
- Network I/O
- System load

**Setup:** Import community dashboard #1860 (Node Exporter Full) for comprehensive Pi monitoring.

---

## Common Operations

### Test DNS Resolution

```bash
# Normal domain
dig @localhost google.com

# Should be fast (0-10ms) if cached
```

### Test Blocking

```bash
# Query a blocked domain
dig @localhost 1x-chickenroad.com

# Should return: 0.0.0.0 (blocked)
```

### Restart Blocky

```bash
cd ~/blocky-dns
docker compose restart blocky
```

### View Logs

```bash
# Live logs
docker compose logs blocky -f

# Last 50 lines
docker compose logs blocky --tail=50

# All services
docker compose logs -f
```

### Update Remote Blocklist URLs

Edit `config.yml`, modify URLs under `denylists: ads-remote:`, then:

```bash
docker compose restart blocky
```

### Force Blocklist Refresh

```bash
curl -X POST http://localhost:4000/api/blocking/refresh
```

---

## Performance Benchmarks

**Typical performance on Pi 3B+ (January 2026):**

| Metric | Value |
|--------|-------|
| Average DNS response time | 6-10ms |
| Cache hit ratio | 70-80% |
| Prefetch hit ratio | 50-60% |
| Blocky memory usage | 50-60 MB |
| Total system RAM (all containers) | 400-600 MB |
| CPU usage (idle) | 5-10% |
| CPU usage (warmup) | 30-50% |
| Domains blocked | 340,000+ |
| Blocking percentage | 10-30% (varies by site) |

**NZ Network Context:**
- Cloudflare Auckland latency: ~5-15ms
- Google Sydney latency: ~20-30ms
- Pi overhead: ~1-2ms
- **Total typical query:** 6-17ms (excellent!)

---

## Backup & Restore

### Full Backup

```bash
cd ~
tar -czf blocky-backup-$(date +%Y%m%d).tar.gz blocky-dns/
```

Backup file: `~/blocky-backup-20260122.tar.gz`

### Configuration Only Backup

```bash
cd ~/blocky-dns
tar -czf config-backup-$(date +%Y%m%d).tar.gz \
  config.yml \
  docker-compose.yml \
  regex-blocklist.txt \
  lists/ \
  prometheus.yml \
  adddomain.sh \
  warmup.sh
```

### Restore

```bash
# Stop services
cd ~/blocky-dns
docker compose down

# Extract backup
cd ~
tar -xzf blocky-backup-YYYYMMDD.tar.gz

# Start services
cd ~/blocky-dns
docker compose up -d
```

---

## Troubleshooting

### DNS Not Resolving

```bash
# Check if Blocky is running
docker compose ps

# View logs
docker compose logs blocky --tail=50

# Restart Blocky
docker compose restart blocky
```

### Slow DNS Queries

```bash
# Check cache hit ratio in Grafana (should be >70%)
# Manually run warmup
cd ~/blocky-dns
./warmup.sh
```

### Legitimate Site Blocked

```bash
# Add to whitelist
blocky-add -t white -d legitimate-site.com -c "False positive"

# Or check query logs in Blocky-UI
# http://PI_IP:3000 → Query Logs
```

### Google Shopping Links Broken

```bash
# Add Google ad services to whitelist
blocky-add -t white -d googleadservices.com
blocky-add -t white -d doubleclick.net
blocky-add -t white -d googlesyndication.com
```

### Pi Overheating

Check Grafana Node Exporter dashboard. If temperature consistently >75°C:
- Add heatsink or small fan
- Improve case ventilation
- Pi 3B+ throttles at 80°C

---

## Design Philosophy

This setup prioritizes **simplicity and maintainability** for a single-Pi home network:

✅ **Remote URLs in config.yml** – Changed rarely (maybe 1-2x/year), restart acceptable  
✅ **Custom domains in lists/*.txt** – Changed often (weekly), instant API refresh  
✅ **No extra containers for list management** – Keeps RAM low (~500MB total)  
✅ **All state under ~/blocky-dns/** – Easy backup and restore  
✅ **Native Docker** – No shell scripts overwriting configs

This avoids over-engineering while providing enterprise-grade ad blocking and monitoring.

---

## Credits & Resources

**Blocky DNS:**
- GitHub: https://github.com/0xERR0R/blocky
- Documentation: https://0xerr0r.github.io/blocky/

**Blocklist Sources:**
- AdAway: https://adaway.org
- Hagezi DNS Blocklists: https://github.com/hagezi/dns-blocklists
- AnudeepND Whitelist: https://github.com/anudeepND/whitelist

**Monitoring:**
- Prometheus: https://prometheus.io
- Grafana: https://grafana.com
- Node Exporter: https://github.com/prometheus/node_exporter

---

## License

MIT License – Feel free to fork and adapt for your network.

---

## Author

Hamza - Auckland, New Zealand  
Running on Raspberry Pi 3B+ with Netgear Orbi RBR760 mesh

**Setup Date:** January 2026  
**Status:** Production-ready for home network
