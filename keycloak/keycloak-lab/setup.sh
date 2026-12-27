#!/usr/bin/env bash
# Makes the lab CA, the server certificate and the .env file. You can run it again safely.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p pki keys data/keycloak data/keycloak-certs
CERTS=data/keycloak-certs

if [ -f $CERTS/server.crt ] && [ ! -f pki/ca.crt ]; then
  echo "You have your own server certificate. Do these two steps, then run setup.sh again:"
  echo "1. Copy its CA certificate to pki/ca.crt."
  echo "2. Make sure that the user ID 1000 can read $CERTS/server.key."
  exit 1
fi

if [ ! -f $CERTS/server.crt ]; then
  openssl req -x509 -newkey rsa:3072 -nodes -days 365 -sha256 \
    -subj "/CN=Keycloak Lab CA" -keyout pki/ca.key -out pki/ca.crt
  openssl req -newkey rsa:3072 -nodes -subj "/CN=localhost" \
    -keyout $CERTS/server.key -out pki/server.csr
  printf 'subjectAltName=DNS:localhost,DNS:keycloak,IP:127.0.0.1\nextendedKeyUsage=serverAuth\n' > pki/server.ext
  openssl x509 -req -in pki/server.csr -CA pki/ca.crt -CAkey pki/ca.key -CAcreateserial \
    -days 365 -sha256 -extfile pki/server.ext -out $CERTS/server.crt
  # The container user has the user ID 1000. It must be able to read this lab key.
  chmod 644 $CERTS/server.key
fi

touch .env
[ -z "$(tail -c1 .env)" ] || echo >> .env     # add a missing line break
grep -q '^COMPOSE_FILE=' .env || echo 'COMPOSE_FILE=compose.yaml:compose.apps.yaml' >> .env
grep -q '^BFF_COOKIE_SECRET=' .env || echo "BFF_COOKIE_SECRET=$(openssl rand -hex 16)" >> .env
echo "Setup is completed. Next command: docker compose up -d --build --wait"
