#!/bin/bash

# Deploy Vault + cert-manager Solution (Solution 2)

set -e

NAMESPACE="mtls-solution2"
SOLUTION_NAME="vault-certmanager"

echo "🚀 Deploying Solution 2: Vault + cert-manager"
echo "=============================================="

# Create namespace
echo "📁 Creating namespace ${NAMESPACE}..."
kubectl apply -f ../../../infrastructure/kubernetes/common/namespaces.yaml

# Deploy Vault
echo "🔧 Deploying HashiCorp Vault..."
kubectl apply -f vault-deployment.yaml

# Wait for Vault to be ready
echo "⏳ Waiting for Vault to be ready..."
kubectl wait --for=condition=ready pod \
  -l app=vault \
  -n ${NAMESPACE} \
  --timeout=300s

echo "✅ Vault is running"

# Initialize and unseal Vault (if not already done)
echo "🔐 Initializing and unsealing Vault..."
./init-vault.sh || echo "⚠️  Vault may already be initialized"

# Setup Vault PKI Engine
echo "📝 Setting up Vault PKI Engine..."
./setup-vault-pki.sh

# Install cert-manager
echo "🔧 Installing cert-manager..."
helm repo add jetstack https://charts.jetstack.io || true
helm repo update

helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --set installCRDs=true \
  --wait

echo "✅ cert-manager installed"

# Wait for cert-manager to be ready
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/instance=cert-manager \
  -n cert-manager \
  --timeout=300s

# Create Vault Issuer
echo "🔧 Creating Vault Issuer for cert-manager..."
kubectl apply -f vault-issuer.yaml

# Wait a bit for issuer to be ready
sleep 10

# Deploy backend API
echo "🔧 Deploying backend API..."
kubectl apply -f backend-deployment.yaml

# Wait for backend to be ready
echo "⏳ Waiting for backend API to be ready..."
kubectl wait --for=condition=ready pod \
  -l app=mtls-backend \
  -n ${NAMESPACE} \
  --timeout=300s || echo "⚠️  Backend may still be starting..."

echo "✅ Backend API deployed"

# Display status
echo ""
echo "=============================================="
echo "✅ Solution 2 (Vault + cert-manager) deployed!"
echo "=============================================="
echo ""
echo "📊 Deployment Status:"
kubectl get pods -n ${NAMESPACE}
echo ""
echo "🔗 Services:"
kubectl get svc -n ${NAMESPACE}
echo ""
echo "📋 cert-manager status:"
kubectl get pods -n cert-manager
echo ""
echo "🔐 Vault UI:"
echo "   kubectl port-forward -n ${NAMESPACE} svc/vault 8200:8200"
echo "   Open: http://localhost:8200"
echo ""
echo "📈 Vault metrics:"
echo "   curl http://localhost:8200/v1/sys/metrics?format=prometheus"
echo ""
echo "🔍 To test the backend API:"
echo "   kubectl port-forward -n ${NAMESPACE} svc/mtls-backend 8443:8443"
echo ""
echo "📝 To issue a device certificate:"
echo "   ./register-device.sh <device-id>"
echo ""
echo "📊 View CRL:"
echo "   curl http://localhost:8200/v1/pki_devices/crl"
echo ""
