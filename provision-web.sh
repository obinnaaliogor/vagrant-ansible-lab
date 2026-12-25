#!/usr/bin/env bash
set -euo pipefail

APP_DIR=/opt/germany-paperwork-assistant
ENV_FILE=/etc/germany-paperwork-assistant.env
DEPLOY_DIR=/vagrant/deploy

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl gnupg nginx openssl certbot python3-certbot-nginx

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
. /etc/os-release
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" > /etc/apt/sources.list.d/docker.list
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

systemctl enable --now docker
systemctl enable --now nginx

mkdir -p "$APP_DIR" /var/www/certbot

if [ ! -f "$ENV_FILE" ]; then
  db_password="$(openssl rand -hex 32)"
  rate_limit_salt="$(openssl rand -hex 32)"
  cat > "$ENV_FILE" <<EOF
POSTGRES_USER=paperwork
POSTGRES_PASSWORD=$db_password
POSTGRES_DB=paperwork
TRUSTED_PROXY=true
RATE_LIMIT_SALT=$rate_limit_salt
EOF
  chmod 600 "$ENV_FILE"
fi

cp "$DEPLOY_DIR/docker-compose.production.yml" "$APP_DIR/docker-compose.production.yml"
install -m 0644 "$DEPLOY_DIR/nginx/germanypaperwork.de.conf" /etc/nginx/sites-available/germanypaperwork.de
ln -sfn /etc/nginx/sites-available/germanypaperwork.de /etc/nginx/sites-enabled/germanypaperwork.de
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl reload nginx

cd "$APP_DIR"
docker compose --env-file "$ENV_FILE" -f docker-compose.production.yml up -d --build

echo "Web VM is ready on HTTP. Set DNS and router forwarding, then run /vagrant/enable-tls.sh with a certificate email."
