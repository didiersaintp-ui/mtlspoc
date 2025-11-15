#!/bin/bash

# Deploy All mTLS Solutions
# Main deployment script for the entire POC

set -e

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${PROJECT_ROOT}"

echo "🚀 mTLS POC - Complete Deployment"
echo "=================================="
echo ""
echo "This script will deploy all 3 mTLS solutions:"
echo "  1. SPIFFE/SPIRE"
echo "  2. Vault + cert-manager"
echo "  3. EJBCA (optional)"
echo ""

# Check if kubectl is configured
if ! kubectl cluster-info &>/dev/null; then
    echo "❌ kubectl is not configured or cluster is not accessible"
    echo "Please configure kubectl first:"
    echo "  az aks get-credentials --resource-group <rg-name> --name <aks-name>"
    exit 1
fi

echo "✅ Kubernetes cluster accessible"
echo ""

# Deploy monitoring stack
echo "📊 Step 1: Deploying Monitoring Stack (Prometheus + Grafana)"
echo "============================================================"
cd infrastructure/kubernetes/monitoring
chmod +x deploy-monitoring.sh
./deploy-monitoring.sh
cd "${PROJECT_ROOT}"
echo ""

# Deploy Solution 1 (SPIRE)
echo "🔐 Step 2: Deploying Solution 1 (SPIFFE/SPIRE)"
echo "==============================================="
read -p "Deploy Solution 1? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    cd solutions/solution1-spire/deployment
    chmod +x deploy.sh register-workloads.sh
    ./deploy.sh
    cd "${PROJECT_ROOT}"
else
    echo "⏭️  Skipping Solution 1"
fi
echo ""

# Deploy Solution 2 (Vault)
echo "🔐 Step 3: Deploying Solution 2 (Vault + cert-manager)"
echo "======================================================"
read -p "Deploy Solution 2? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    cd solutions/solution2-vault/deployment
    chmod +x deploy.sh setup-vault-pki.sh init-vault.sh
    ./deploy.sh
    cd "${PROJECT_ROOT}"
else
    echo "⏭️  Skipping Solution 2"
fi
echo ""

# Deploy Solution 3 (EJBCA) - Optional
echo "🔐 Step 4: Deploying Solution 3 (EJBCA)"
echo "======================================="
echo "⚠️  Solution 3 (EJBCA) is provided for reference but not fully implemented."
read -p "Deploy Solution 3? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "❌ Solution 3 deployment script not yet implemented"
    echo "For this POC, focus on Solutions 1 and 2"
else
    echo "⏭️  Skipping Solution 3"
fi
echo ""

# Summary
echo ""
echo "=================================="
echo "✅ Deployment Complete!"
echo "=================================="
echo ""
echo "📊 Deployment Summary:"
echo ""
kubectl get namespaces | grep mtls
echo ""
echo "📈 Access Grafana:"
echo "   kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80"
echo "   URL: http://localhost:3000"
echo "   Username: admin"
echo "   Password: admin123"
echo ""
echo "📝 Next Steps:"
echo "   1. Verify all pods are running:"
echo "      kubectl get pods --all-namespaces | grep mtls"
echo ""
echo "   2. Run comparison tests:"
echo "      ./scripts/run-comparison.sh"
echo ""
echo "   3. Generate comparison report:"
echo "      cd testing/comparison-scripts"
echo "      python3 generate-report.py"
echo ""
