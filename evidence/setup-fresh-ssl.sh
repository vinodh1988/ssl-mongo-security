#!/usr/bin/env bash
set -euo pipefail

PUBLIC_IP="${PUBLIC_IP:-18.61.157.150}"
PRIVATE_IP="${PRIVATE_IP:-$(hostname -I | awk '{print $1}')}"
DNS_NAME="${DNS_NAME:-$(hostname -f 2>/dev/null || hostname)}"
CERT_DIR="${CERT_DIR:-/etc/mongodb/ssl}"
ALLOW_WITHOUT_CERTS="${ALLOW_WITHOUT_CERTS:-false}"

printf '=== 1. Create certificate directory ===\n'
sudo install -d -m 0750 -o mongodb -g mongodb "$CERT_DIR"

printf '\n=== 2. Create private CA ===\n'
sudo openssl genrsa -out "$CERT_DIR/mongodb-ca.key" 4096
sudo openssl req -x509 -new -nodes \
  -key "$CERT_DIR/mongodb-ca.key" \
  -sha256 -days 3650 \
  -subj "/C=IN/ST=Training/L=Lab/O=MongoDB Course/OU=Fresh SSL/CN=Fresh MongoDB Training CA" \
  -out "$CERT_DIR/mongodb-ca.crt"

printf '\n=== 3. Create server SAN config ===\n'
cat >/tmp/fresh-mongodb-server.cnf <<EOF
[ req ]
default_bits = 4096
prompt = no
default_md = sha256
distinguished_name = dn
req_extensions = req_ext

[ dn ]
C = IN
ST = Training
L = Lab
O = MongoDB Course
OU = Fresh SSL Server
CN = ${DNS_NAME}

[ req_ext ]
subjectAltName = @alt_names

[ alt_names ]
DNS.1 = ${DNS_NAME}
DNS.2 = localhost
IP.1 = ${PUBLIC_IP}
IP.2 = ${PRIVATE_IP}
IP.3 = 127.0.0.1
EOF

printf '\n=== 4. Create and sign server certificate ===\n'
sudo openssl genrsa -out "$CERT_DIR/mongodb-server.key" 4096
sudo openssl req -new \
  -key "$CERT_DIR/mongodb-server.key" \
  -out "$CERT_DIR/mongodb-server.csr" \
  -config /tmp/fresh-mongodb-server.cnf
sudo openssl x509 -req \
  -in "$CERT_DIR/mongodb-server.csr" \
  -CA "$CERT_DIR/mongodb-ca.crt" \
  -CAkey "$CERT_DIR/mongodb-ca.key" \
  -CAcreateserial \
  -out "$CERT_DIR/mongodb-server.crt" \
  -days 825 -sha256 \
  -extensions req_ext \
  -extfile /tmp/fresh-mongodb-server.cnf
sudo sh -c "cat '$CERT_DIR/mongodb-server.crt' '$CERT_DIR/mongodb-server.key' > '$CERT_DIR/mongodb-server.pem'"

printf '\n=== 5. Create client certificate ===\n'
sudo openssl genrsa -out "$CERT_DIR/windows-client.key" 4096
sudo openssl req -new \
  -key "$CERT_DIR/windows-client.key" \
  -out "$CERT_DIR/windows-client.csr" \
  -subj "/C=IN/ST=Training/L=Lab/O=MongoDB Course/OU=Client/CN=windows-client"
sudo openssl x509 -req \
  -in "$CERT_DIR/windows-client.csr" \
  -CA "$CERT_DIR/mongodb-ca.crt" \
  -CAkey "$CERT_DIR/mongodb-ca.key" \
  -CAcreateserial \
  -out "$CERT_DIR/windows-client.crt" \
  -days 825 -sha256
sudo sh -c "cat '$CERT_DIR/windows-client.crt' '$CERT_DIR/windows-client.key' > '$CERT_DIR/windows-client.pem'"

printf '\n=== 6. Permissions ===\n'
sudo chown -R mongodb:mongodb "$CERT_DIR"
sudo chmod 0750 "$CERT_DIR"
sudo chmod 0644 "$CERT_DIR/mongodb-ca.crt" "$CERT_DIR/mongodb-server.crt" "$CERT_DIR/windows-client.crt"
sudo chmod 0600 "$CERT_DIR/mongodb-ca.key" "$CERT_DIR/mongodb-server.key" "$CERT_DIR/mongodb-server.pem" "$CERT_DIR/windows-client.key" "$CERT_DIR/windows-client.pem"
sudo ls -l "$CERT_DIR"

printf '\n=== 7. Prepare client copy directory ===\n'
sudo install -d -m 0755 /tmp/fresh-ssl-client
sudo cp "$CERT_DIR/mongodb-ca.crt" "$CERT_DIR/windows-client.pem" /tmp/fresh-ssl-client/
sudo chmod 0644 /tmp/fresh-ssl-client/mongodb-ca.crt
sudo chmod 0600 /tmp/fresh-ssl-client/windows-client.pem
if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != "root" ]]; then
  sudo chown "$SUDO_USER:$SUDO_USER" /tmp/fresh-ssl-client/mongodb-ca.crt /tmp/fresh-ssl-client/windows-client.pem
fi

printf '\n=== 8. Update mongod.conf ===\n'
sudo cp /etc/mongod.conf /etc/mongod.conf.before-fresh-ssl
sudo python3 - <<PY
from pathlib import Path

path = Path("/etc/mongod.conf")
text = path.read_text()
private_ip = "${PRIVATE_IP}"
allow_without = "${ALLOW_WITHOUT_CERTS}"

if "  tls:" in text and "mode: requireTLS" in text:
    print("TLS already configured")
else:
    if "  bindIp: 127.0.0.1" in text:
        text = text.replace("  bindIp: 127.0.0.1", f"  bindIp: 127.0.0.1,{private_ip}", 1)
    tls = (
        "  tls:\\n"
        "    mode: requireTLS\\n"
        "    certificateKeyFile: /etc/mongodb/ssl/mongodb-server.pem\\n"
        "    CAFile: /etc/mongodb/ssl/mongodb-ca.crt\\n"
        f"    allowConnectionsWithoutCertificates: {allow_without}\\n"
    )
    marker = "net:\\n"
    if marker in text:
        text = text.replace(marker, marker + tls, 1)
    else:
        text += "\\nnet:\\n" + tls
    path.write_text(text)
    print("TLS configuration inserted")
PY

printf '\n=== 9. Validate and restart ===\n'
sudo systemctl restart mongod
sleep 2
sudo systemctl status mongod --no-pager

printf '\n=== 10. Verify certificates ===\n'
sudo openssl x509 -in "$CERT_DIR/mongodb-server.crt" -noout -subject -issuer -dates -ext subjectAltName
sudo openssl verify -CAfile "$CERT_DIR/mongodb-ca.crt" "$CERT_DIR/mongodb-server.crt"
sudo openssl verify -CAfile "$CERT_DIR/mongodb-ca.crt" "$CERT_DIR/windows-client.crt"

