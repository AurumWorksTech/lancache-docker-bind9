# Docker LANCache + BIND9 + Netdata

A Docker Compose wrapper for [AurumWorksTech/nginx_lancache](https://github.com/AurumWorksTech/nginx_lancache) (`debian` branch). Nginx caches supported **HTTP** downloads for Microsoft, Google and Adobe, while HTTPS traffic is **SNI passthrough only**. BIND9 overrides the configured cache-related DNS zones. Netdata monitors the host and containers.

## Quick deploy (Debian/Ubuntu with Docker Engine + Compose plugin)

```bash
git clone https://github.com/AurumWorksTech/lancache-docker-bind9.git
cd lancache-docker-bind9
cp .env.example .env
nano .env                      # Set CACHE_IP to this server's LAN IP
./deploy.sh
```

`deploy.sh` clones the original Nginx configuration into ignored `upstream/`, builds both service images and starts all three containers. On first run without `.env` it creates one and stops so you can edit it. For upgrades of the upstream config: `git -C upstream pull --ff-only && docker compose up -d --build lancache`.

Required host ports: 53/udp, 53/tcp, 80/tcp, 443/tcp; Netdata uses 19999/tcp on the **host network**. Restrict these to trusted VLANs. No host DNS service can already be listening on port 53 (check `ss -lntup | grep ':53 '`).

## Tests

```bash
docker compose ps
dig @YOUR_CACHE_IP dl.google.com +short  # Must return CACHE_IP
dig @YOUR_CACHE_IP example.com +short    # Must return a normal public result
curl -v --resolve dl.google.com:80:127.0.0.1 http://dl.google.com/ -o /dev/null
tail -f logs/access.log
# Watch for cs=MISS then cs=HIT on a cacheable HTTP URL requested twice.
```

A simple test URL can redirect to HTTPS, return 403, or not be cacheable; don't count that as a cache failure. Nginx logs are buffered and may take a little while to flush. You can inspect configuration with `docker compose exec lancache nginx -T` and logs with `docker compose logs -f lancache bind9`.

## Config

- Set `.env` `CACHE_IP` to the **host LAN IP**, not the container IP.
- Set `.env` `DNS_FORWARDERS=1.1.1.1; 1.0.0.1;` for non-intercepted client lookups through BIND9.
- Nginx's **own upstream DNS** is controlled independently by `resolver` directives in `upstream/etc/nginx/nginx.conf` (the source defaults to public DNS). Keep these resolving real CDN IPs, not the cache IP, to avoid forwarding loops.
- Cache is stored in the Docker volume `cache-data` (source configuration has approximately 80 GB max). Logs are bind-mounted to `./logs`.
- Netdata dashboard: `http://CACHE_IP:19999`; restrict this port to trusted management devices or a VPN.
- The BIND9 container intentionally limits recursion to RFC1918 clients. Enforce access again at your router/firewall: Docker published ports can bypass some host-firewall rules.
- If using Active Directory domain DNS, keep clients on AD DNS and configure the relevant cache-zone records there, rather than using this generic BIND resolver as their sole DNS server. Intercepted DNS zones have wildcard records; assess impacts before any broad rollout.

## Existing installation

If you already have the Compose stack running, back up the existing `compose.yaml` and `.env`, copy the updated files, and run `docker compose up -d --build`. **Do not run `docker compose down -v`** unless you intentionally want to erase the download cache and Netdata persistent data.
