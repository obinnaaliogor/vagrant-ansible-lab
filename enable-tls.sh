#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 you@example.com" >&2
  exit 1
fi

email="$1"
vagrant ssh web -c "sudo mkdir -p /var/www/certbot && sudo certbot --nginx -d germanypaperwork.de -d www.germanypaperwork.de --non-interactive --agree-tos --email '$email' --redirect"
