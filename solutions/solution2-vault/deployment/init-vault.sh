#!/bin/bash

# Initialize and unseal Vault

set -e

NAMESPACE="mtls-solution2"
VAULT_POD=$(kubectl get pod -n ${NAMESPACE} -l app=vault -o jsonpath="{.items[0].metadata.name}")

echo "🔐 Initializing Vault..."

# Check if Vault is already initialized
INIT_STATUS=$(kubectl exec -n ${NAMESPACE} ${VAULT_POD} -- vault status -format=json 2>/dev/null | jq -r '.initialized' || echo "false")

if [ "$INIT_STATUS" == "true" ]; then
    echo "✅ Vault is already initialized"
else
    echo "📝 Initializing Vault with 1 key share (POC only!)..."
    kubectl exec -n ${NAMESPACE} ${VAULT_POD} -- vault operator init \
      -key-shares=1 \
      -key-threshold=1 \
      -format=json > vault-keys.json

    echo "✅ Vault initialized"
    echo "⚠️  IMPORTANT: vault-keys.json contains the unseal key and root token"
    echo "⚠️  In production, use 5 key shares and store them securely!"
fi

# Unseal Vault
echo "🔓 Unsealing Vault..."
if [ -f vault-keys.json ]; then
    UNSEAL_KEY=$(jq -r '.unseal_keys_b64[0]' vault-keys.json)
    kubectl exec -n ${NAMESPACE} ${VAULT_POD} -- vault operator unseal ${UNSEAL_KEY}
    echo "✅ Vault unsealed"

    # Export root token for setup scripts
    export VAULT_TOKEN=$(jq -r '.root_token' vault-keys.json)
    echo "export VAULT_TOKEN=${VAULT_TOKEN}" > vault-token.sh
    chmod +x vault-token.sh

    echo "✅ Root token saved to vault-token.sh"
    echo "⚠️  Source this file to set VAULT_TOKEN: source vault-token.sh"
else
    echo "❌ vault-keys.json not found. Cannot unseal Vault."
    echo "If Vault was previously initialized, you need the unseal key."
    exit 1
fi

echo ""
echo "🔐 Vault Status:"
kubectl exec -n ${NAMESPACE} ${VAULT_POD} -- vault status

echo ""
echo "✅ Vault is ready for PKI setup"
