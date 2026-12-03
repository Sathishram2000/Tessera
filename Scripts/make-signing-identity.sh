#!/bin/sh
# One-time: creates a self-signed "Tessera Local Signing" code-signing identity in your login keychain.
# bundle.sh then signs every build with it, so macOS sees the same app after each rebuild and the
# Keychain stops asking for your login password (only Touch ID remains). Ad-hoc signatures change on
# every build, which is why the Keychain kept asking.
set -e
NAME="Tessera Local Signing"
if security find-certificate -c "$NAME" >/dev/null 2>&1; then echo "Already set up: $NAME"; exit 0; fi
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/cfg" <<CFG
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CFG
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/cfg" 2>/dev/null
PASS=$(openssl rand -hex 12)
# macOS can only read the older PKCS#12 encryption; OpenSSL 3 needs -legacy for it, LibreSSL uses it by default
openssl pkcs12 -legacy -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/id.p12" -passout "pass:$PASS" -name "$NAME" 2>/dev/null \
  || openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/id.p12" -passout "pass:$PASS" -name "$NAME"
security import "$TMP/id.p12" -k "$HOME/Library/Keychains/login.keychain-db" -P "$PASS" -T /usr/bin/codesign
# macOS asks for your login password once here, to trust the certificate for code signing.
security add-trusted-cert -p codeSign -k "$HOME/Library/Keychains/login.keychain-db" "$TMP/cert.pem"
echo "Created $NAME. Run ./bundle.sh, open Tessera, and choose “Always Allow” one last time."
