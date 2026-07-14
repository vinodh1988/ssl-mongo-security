#!/usr/bin/env bash
set -euo pipefail

ADMIN_USER="${ADMIN_USER:-}"
ADMIN_PASS="${ADMIN_PASS:-}"
AUTH_DB="${AUTH_DB:-admin}"

printf '=== HOST ===\n'
hostname -f || hostname
hostname -I || true

printf '\n=== VERSIONS ===\n'
mongod --version | head -n 1 || true
mongosh --version || true
openssl version

printf '\n=== SERVICE ===\n'
sudo systemctl status mongod --no-pager || true
sudo ss -lntp | grep 27017 || true

printf '\n=== CONFIG ===\n'
sudo grep -n -A16 '^net:' /etc/mongod.conf || true
sudo grep -n -A10 '^security:' /etc/mongod.conf || true

printf '\n=== CONFIG BACKUP ===\n'
sudo cp /etc/mongod.conf /etc/mongod.conf.before-fresh-ssl
ls -l /etc/mongod.conf.before-fresh-ssl

if [[ -n "$ADMIN_USER" && -n "$ADMIN_PASS" ]]; then
  printf '\n=== MONGODB AUTH CHECK ===\n'
  mongosh --quiet -u "$ADMIN_USER" -p "$ADMIN_PASS" --authenticationDatabase "$AUTH_DB" \
    --eval 'printjson(db.adminCommand({ ping: 1 }))'
else
  printf '\n=== MONGODB AUTH CHECK SKIPPED ===\n'
  printf 'Set ADMIN_USER, ADMIN_PASS, and AUTH_DB to run authenticated ping.\n'
fi
