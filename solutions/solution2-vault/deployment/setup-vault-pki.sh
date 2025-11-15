#!/bin/bash

# Setup HashiCorp Vault PKI Engine for mTLS POC
# This script configures Vault for device certificate management

set -e

VAULT_ADDR="${VAULT_ADDR:-http://vault.mtls-solution2.svc.cluster.local:8200}"
VAULT_TOKEN="${VAULT_TOKEN:-root}"  # Change in production!
TRUST_DOMAIN="mtls-demo.azure"

echo "🔐 Setting up Vault PKI Engine"
echo "==============================="
echo "Vault Address: ${VAULT_ADDR}"

export VAULT_ADDR
export VAULT_TOKEN

# 1. Enable PKI secrets engine for Root CA
echo ""
echo "📝 Step 1: Enabling PKI engine for Root CA..."
vault secrets enable -path=pki pki || echo "⚠️  PKI engine may already be enabled"

# Tune max TTL to 10 years
vault secrets tune -max-lease-ttl=87600h pki

# 2. Generate Root CA
echo ""
echo "📝 Step 2: Generating Root CA..."
vault write -field=certificate pki/root/generate/internal \
    common_name="${TRUST_DOMAIN} Root CA" \
    issuer_name="root-ca" \
    ttl=87600h > root_ca.crt || echo "⚠️  Root CA may already exist"

echo "✅ Root CA certificate saved to root_ca.crt"

# 3. Configure Root CA URLs
echo ""
echo "📝 Step 3: Configuring Root CA URLs..."
vault write pki/config/urls \
    issuing_certificates="${VAULT_ADDR}/v1/pki/ca" \
    crl_distribution_points="${VAULT_ADDR}/v1/pki/crl"

# 4. Enable PKI secrets engine for Intermediate CA (devices)
echo ""
echo "📝 Step 4: Enabling PKI engine for Device Intermediate CA..."
vault secrets enable -path=pki_devices pki || echo "⚠️  PKI devices engine may already be enabled"

# Tune max TTL to 1 year
vault secrets tune -max-lease-ttl=8760h pki_devices

# 5. Generate Intermediate CA CSR
echo ""
echo "📝 Step 5: Generating Intermediate CA CSR..."
vault write -format=json pki_devices/intermediate/generate/internal \
    common_name="Device Intermediate CA" \
    issuer_name="device-intermediate" \
    ttl=43800h | jq -r '.data.csr' > device_ca.csr

echo "✅ Device CA CSR saved to device_ca.csr"

# 6. Sign Intermediate CSR with Root CA
echo ""
echo "📝 Step 6: Signing Intermediate CA with Root CA..."
vault write -format=json pki/root/sign-intermediate \
    issuer_ref="root-ca" \
    csr=@device_ca.csr \
    format=pem_bundle \
    ttl=43800h | jq -r '.data.certificate' > device_ca_signed.crt

echo "✅ Signed Device CA certificate saved to device_ca_signed.crt"

# 7. Import signed certificate back to Intermediate CA
echo ""
echo "📝 Step 7: Importing signed certificate to Intermediate CA..."
vault write pki_devices/intermediate/set-signed \
    certificate=@device_ca_signed.crt

# 8. Configure Intermediate CA URLs
echo ""
echo "📝 Step 8: Configuring Intermediate CA URLs..."
vault write pki_devices/config/urls \
    issuing_certificates="${VAULT_ADDR}/v1/pki_devices/ca" \
    crl_distribution_points="${VAULT_ADDR}/v1/pki_devices/crl"

# 9. Create role for device certificates
echo ""
echo "📝 Step 9: Creating device certificate role..."
vault write pki_devices/roles/device-cert \
    allowed_domains="device.${TRUST_DOMAIN}" \
    allow_subdomains=true \
    allow_bare_domains=false \
    allow_localhost=false \
    max_ttl="24h" \
    key_type="rsa" \
    key_bits=2048 \
    require_cn=false \
    allow_any_name=false \
    enforce_hostnames=true \
    generate_lease=true

echo "✅ Device certificate role created"

# 10. Configure CRL
echo ""
echo "📝 Step 10: Configuring CRL..."
vault write pki_devices/config/crl \
    expiry="72h" \
    disable=false

# 11. Enable Kubernetes auth method
echo ""
echo "📝 Step 11: Configuring Kubernetes authentication..."
vault auth enable kubernetes || echo "⚠️  Kubernetes auth may already be enabled"

# Get Kubernetes details
K8S_HOST="https://${KUBERNETES_SERVICE_HOST}:${KUBERNETES_SERVICE_PORT}"

vault write auth/kubernetes/config \
    kubernetes_host="${K8S_HOST}" || echo "⚠️  Kubernetes config may need manual setup"

# 12. Create policy for cert-manager
echo ""
echo "📝 Step 12: Creating Vault policy for cert-manager..."
vault policy write pki-devices - <<EOF
# Allow cert-manager to sign certificates
path "pki_devices/sign/device-cert" {
  capabilities = ["create", "update"]
}

# Allow cert-manager to issue certificates
path "pki_devices/issue/device-cert" {
  capabilities = ["create", "update"]
}

# Allow reading CA chain
path "pki_devices/cert/ca" {
  capabilities = ["read"]
}

# Allow reading CRL
path "pki_devices/crl" {
  capabilities = ["read"]
}
EOF

echo "✅ Policy 'pki-devices' created"

# 13. Create Kubernetes role for cert-manager
echo ""
echo "📝 Step 13: Creating Kubernetes role for cert-manager..."
vault write auth/kubernetes/role/cert-manager \
    bound_service_account_names=cert-manager \
    bound_service_account_namespaces=cert-manager,mtls-solution2 \
    policies=pki-devices \
    ttl=20m

echo "✅ Kubernetes role 'cert-manager' created"

# 14. Test certificate issuance
echo ""
echo "📝 Step 14: Testing certificate issuance..."
vault write -format=json pki_devices/issue/device-cert \
    common_name="test-device-001.device.${TRUST_DOMAIN}" \
    ttl="24h" | jq -r '.data.certificate' > test_device_cert.pem

if [ -s test_device_cert.pem ]; then
    echo "✅ Test certificate issued successfully!"
    openssl x509 -in test_device_cert.pem -noout -text | grep -A2 "Subject:"
    rm test_device_cert.pem
else
    echo "❌ Failed to issue test certificate"
    exit 1
fi

# Summary
echo ""
echo "========================================="
echo "✅ Vault PKI Engine setup complete!"
echo "========================================="
echo ""
echo "📊 Configuration Summary:"
echo "  - Root CA: pki/"
echo "  - Device Intermediate CA: pki_devices/"
echo "  - Certificate TTL: 24h (configurable)"
echo "  - Role: device-cert"
echo "  - CRL expiry: 72h"
echo ""
echo "🔗 Important URLs:"
echo "  - Root CA: ${VAULT_ADDR}/v1/pki/ca"
echo "  - Device CA: ${VAULT_ADDR}/v1/pki_devices/ca"
echo "  - CRL: ${VAULT_ADDR}/v1/pki_devices/crl"
echo ""
echo "📝 Next steps:"
echo "  1. Deploy cert-manager: ./deploy-cert-manager.sh"
echo "  2. Deploy backend API: kubectl apply -f backend-deployment.yaml"
echo "  3. Test device registration: ./register-device.sh <device-id>"
echo ""
echo "🔍 To manually issue a device certificate:"
echo "  vault write pki_devices/issue/device-cert \\"
echo "    common_name=device-001.device.${TRUST_DOMAIN} ttl=24h"
echo ""
