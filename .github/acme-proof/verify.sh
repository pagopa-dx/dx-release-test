#!/bin/bash
# usage: verify.sh success|skip|failure
set -euo pipefail
mode=$1
fail() { echo "::error::$*"; exit 1; }
ok() { echo "✅ $*"; }

left=$(compgen -G "$RUNNER_TEMP/renew-tls-certificate.*" || true)
[ -z "$left" ] || fail "temporary directory left behind: $left"
grep -q "renew-tls-certificate\." /tmp/proof/perm.log || fail "temporary directory never observed"
ok "private temporary directory existed during the run and was removed"
echo "Observed permissions (distinct):"
sort -u /tmp/proof/perm.log | sed "s|$RUNNER_TEMP|\$RUNNER_TEMP|"

if [ "$mode" = skip ]; then
  [ "$RENEW" = false ] || fail "renew_certificate=$RENEW, expected false"
  ok "valid certificate found, renewal skipped"
  exit 0
fi

dir_modes=$(grep -E " $RUNNER_TEMP/renew-tls-certificate\.[^/]+$" /tmp/proof/perm.log | cut -d' ' -f1 | sort -u)
[ "$dir_modes" = 700 ] || fail "directory modes: $dir_modes"
for f in private_key.json registration.json csr.key pfx-password certificate_chain.pfx; do
  modes=$(grep -E "/$f$" /tmp/proof/perm.log | cut -d' ' -f1 | sort -u)
  [ "$modes" = 600 ] || fail "$f modes: '${modes}'"
done
ok "directory 700, keys/password/PFX 600"

pw=$(cat /tmp/proof/password)
[[ $pw =~ ^[0-9a-f]{64}$ ]] || fail "unexpected password format"
ok "ephemeral password: 64 hex chars, no newline (sha256 prefix $(printf %s "$pw" | sha256sum | cut -c1-12))"
if grep -qF "$pw" /tmp/proof/argv.log /tmp/proof/ps.log; then fail "password found in process arguments"; fi
grep -q -- "-passout file:$RUNNER_TEMP/renew-tls-certificate." /tmp/proof/argv.log || fail "openssl did not use -passout file:"
grep -q -- "--password @$RUNNER_TEMP/renew-tls-certificate." /tmp/proof/argv.log || fail "az did not use --password @file"
ok "password never in argv ($(wc -l < /tmp/proof/argv.log) openssl/az keyvault calls, $(wc -l < /tmp/proof/ps.log) process snapshots)"
sed "s|$RUNNER_TEMP|\$RUNNER_TEMP|g" /tmp/proof/argv.log

name=${CSR_COMMON_NAME//./-}
if [ "$mode" = failure ]; then
  [ "$OUTCOME" = failure ] || fail "action outcome $OUTCOME, expected failure"
  ok "upload failed as expected, cleanup still removed keys and PFX"
  exit 0
fi

# Pebble leaves the subject empty and puts the name in the SAN only
q() { az keyvault certificate show --vault-name "$KEY_VAULT_NAME" -n "$name" --query "$1" -o tsv; }
san=$(q "policy.x509CertificateProperties.subjectAlternativeNames.dnsNames[0]")
enabled=$(q attributes.enabled)
content_type=$(q policy.secretProperties.contentType)
[ "$san" = "$CSR_COMMON_NAME" ] && [ "$enabled" = true ] && [ "$content_type" = application/x-pkcs12 ] \
  || fail "san=$san enabled=$enabled contentType=$content_type"
az keyvault certificate download --vault-name "$KEY_VAULT_NAME" -n "$name" -f /tmp/proof/imported.pem
openssl x509 -in /tmp/proof/imported.pem -noout -ext subjectAltName -issuer -enddate
ok "certificate imported, enabled and readable"
