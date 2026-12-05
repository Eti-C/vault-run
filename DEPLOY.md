# Vault Run — Deployment Guide

| URL | What | Hosted on |
|-----|------|-----------|
| `https://vault-run.onlineplaymoneybank.com` | The game (HTML/CSS/JS) | GitHub Pages, from this repo's `main` branch |
| `https://vault-run-realtime.onlineplaymoneybank.com` | Multiplayer server (Socket.io over `wss://`) | DigitalOcean droplet: nginx → Node `server.js` |

`js/config.js` picks the server automatically: pages served from
`*.onlineplaymoneybank.com` or `*.github.io` connect to
`https://vault-run-realtime.onlineplaymoneybank.com`; anything else (localhost, a LAN IP)
connects to the server that served the page, as before. An address typed into
the Multiplayer screen overrides both.

The droplet also serves a full copy of the game at its own URL, which is handy
for testing the server on its own.

---

## DNS (Namecheap → Domain List → onlineplaymoneybank.com → Advanced DNS)

| Type | Host | Value | TTL |
|------|------|-------|-----|
| CNAME Record | `vault-run` | `eti-c.github.io.` | 5 min |
| A Record | `vault-run-realtime` | the droplet's IPv4 (`104.248.71.180`) | 5 min |

Leave the existing records for the root domain (the other GitHub Pages site) alone.

---

## GitHub Pages (one time, needs admin on the repo)

Repo → **Settings → Pages**:
1. **Source:** Deploy from a branch → `main` / `/ (root)` → Save.
2. **Custom domain:** `vault-run.onlineplaymoneybank.com` (the `CNAME` file in the repo sets this too).
3. Once the certificate is issued (a few minutes after DNS resolves), tick **Enforce HTTPS**.

Every push to `main` redeploys the game. The whole repo is published, so never
commit secrets — there are none today; the server needs no keys.

---

## Droplet (one time)

Ubuntu droplet with your SSH key. After the `vault-run-realtime` A record resolves:

```bash
ssh root@<droplet-ip> 'bash -s' < deploy/setup-droplet.sh
```

That script (safe to re-run) installs Node 22, nginx, and certbot; enables pnpm through corepack; clones this
repo to `/opt/vault-run`; runs it as the unprivileged `vaultrun` user under
systemd (`deploy/vault-run.service`, listening on 127.0.0.1:3000 only); puts
nginx in front (`deploy/nginx-vault-run.conf`, with websocket upgrade headers);
gets a Let's Encrypt certificate with HTTP→HTTPS redirect; and enables the
firewall (SSH + 80/443 only). Certificates auto-renew via certbot's timer.

---

## Updating

**Once, since the switch to pnpm (2026-12-05):** the droplet has Node 22.23 with corepack 0.36 but no pnpm yet, so
before the first update after that, as root:
```bash
ssh root@<droplet-ip> 'corepack enable pnpm'
```
`deploy/update.sh` then removes npm's `node_modules` once and installs with `pnpm install --frozen-lockfile --prod`
(corepack fetches the pnpm version in `package.json`'s `packageManager`, pnpm 12, into the `vaultrun` user's cache;
pnpm 12 needs Node 22 or newer, which the droplet's 22.23 is).

- **Game files** (`index.html`, `css/`, `js/`): push to `main`. Pages redeploys in a minute or two.
- **Server** (`server.js`, dependencies): push to `main`, then
  ```bash
  ssh root@<droplet-ip> 'bash -s' < deploy/update.sh
  ```

---

## Verify

1. `https://vault-run-realtime.onlineplaymoneybank.com/socket.io/socket.io.js` returns JavaScript.
2. Open `https://vault-run.onlineplaymoneybank.com` → 🌐 Multiplayer → "Connected to server ✅".
3. Host a room, join it from a second browser with the code, start a round.

## Troubleshooting

| Problem | Check |
|---------|-------|
| "Could not reach server" | `ssh root@<ip> journalctl -u vault-run -n 50` |
| 502 Bad Gateway | `systemctl status vault-run` — the Node process is down |
| Websocket drops | `tail -f /var/log/nginx/error.log` |
| Certificate problems | `certbot certificates`, `certbot renew --dry-run` |
| Pages shows old files | Hard-refresh (Cmd/Ctrl+Shift+R); check the repo's Actions tab for the Pages build |

Balances and rooms are kept in memory, so restarting the server resets them.
