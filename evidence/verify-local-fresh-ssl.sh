#!/usr/bin/env bash
set -euo pipefail

ADMIN_USER="${ADMIN_USER:-}"
ADMIN_PASS="${ADMIN_PASS:-}"
AUTH_DB="${AUTH_DB:-admin}"
CERT_DIR="${CERT_DIR:-/etc/mongodb/ssl}"
CLIENT_DIR="${CLIENT_DIR:-/tmp/fresh-ssl-client}"

if [[ -z "$ADMIN_USER" || -z "$ADMIN_PASS" ]]; then
  echo "Set ADMIN_USER and ADMIN_PASS before running local verification."
  exit 2
fi

printf '=== 1. Plain connection should fail ===\n'
set +e
mongosh --quiet --host 127.0.0.1 -u "$ADMIN_USER" -p "$ADMIN_PASS" --authenticationDatabase "$AUTH_DB" \
  --eval 'db.adminCommand({ ping: 1 })'
plain_status=$?
set -e
echo "plain connection exit code: $plain_status"

printf '\n=== 2. TLS client certificate connection should succeed ===\n'
mongosh --quiet --tls \
  --tlsCAFile "$CLIENT_DIR/mongodb-ca.crt" \
  --tlsCertificateKeyFile "$CLIENT_DIR/windows-client.pem" \
  --host 127.0.0.1 \
  -u "$ADMIN_USER" -p "$ADMIN_PASS" --authenticationDatabase "$AUTH_DB" \
  --eval 'printjson(db.adminCommand({ ping: 1 }))'

printf '\n=== 3. Certificate details ===\n'
openssl x509 -in "$CERT_DIR/mongodb-server.crt" -noout -subject -issuer -dates -ext subjectAltName
openssl x509 -in "$CERT_DIR/windows-client.crt" -noout -subject -issuer -dates

printf '\n=== 4. Recent TLS logs ===\n'
sudo grep -i "ssl\\|tls\\|certificate\\|connection" /var/log/mongodb/mongod.log | tail -n 50 || true

