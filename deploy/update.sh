#!/usr/bin/env bash
# Pull the latest main onto the droplet and restart the server.
#   ssh root@<droplet-ip> 'bash -s' < deploy/update.sh
set -euo pipefail
cd /opt/vault-run
sudo -u vaultrun -H git pull --ff-only
# pnpm comes from corepack (setup-droplet.sh runs `corepack enable pnpm`; DEPLOY.md has the one-time step).
command -v pnpm >/dev/null || { echo "no pnpm: run 'corepack enable pnpm' once as root (DEPLOY.md)" >&2; exit 1; }
# An npm-era node_modules (no .modules.yaml) goes first: pnpm installs from scratch.
[ ! -d node_modules ] || [ -f node_modules/.modules.yaml ] || sudo -u vaultrun -H rm -rf node_modules
sudo -u vaultrun -H env COREPACK_ENABLE_DOWNLOAD_PROMPT=0 pnpm install --frozen-lockfile --prod
systemctl restart vault-run
systemctl --no-pager status vault-run | head -5
