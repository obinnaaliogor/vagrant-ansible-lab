#!/usr/bin/env bash
# Installs cloudflared in the web VM and connects it to a remotely managed
# Cloudflare Tunnel. The token comes from $CF_TUNNEL_TOKEN or ~/.cloudflared-tunnel-token.
set -euo pipefail

CF_TUNNEL_TOKEN="${CF_TUNNEL_TOKEN:-$(cat "$HOME/.cloudflared-tunnel-token" 2>/dev/null || true)}"
: "${CF_TUNNEL_TOKEN:?Set CF_TUNNEL_TOKEN or create ~/.cloudflared-tunnel-token}"

cfg="$(mktemp)"
trap 'rm -f "$cfg"' EXIT
vagrant ssh-config web > "$cfg"

# The token travels over the encrypted SSH stdin, not in process arguments.
{
  printf 'TOKEN=%q\n' "$CF_TUNNEL_TOKEN"
  cat <<'REMOTE'
set -euo pipefail
if ! command -v cloudflared >/dev/null; then
  sudo mkdir -p --mode=0755 /usr/share/keyrings
  curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
  echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main" | sudo tee /etc/apt/sources.list.d/cloudflared.list >/dev/null
  sudo apt-get update -y
  sudo apt-get install -y cloudflared
fi
sudo cloudflared service uninstall >/dev/null 2>&1 || true
sudo cloudflared service install "$TOKEN" || true
sudo install -d -m 0755 /etc/cloudflared
printf '%s' "$TOKEN" | sudo install -m 0600 /dev/stdin /etc/cloudflared/token
sudo systemctl daemon-reload
sudo systemctl restart cloudflared
sudo systemctl enable --now cloudflared
sleep 5
systemctl is-active cloudflared
REMOTE
} | ssh -F "$cfg" web 'bash -s'
