#!/bin/bash

# Deploy Monitoring Stack (Prometheus + Grafana)
# for mTLS POC comparison

set -e

echo "🔍 Deploying Monitoring Stack..."

# Add Prometheus Helm repository
echo "📦 Adding Prometheus community Helm repository..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Create monitoring namespace
echo "📁 Creating monitoring namespace..."
kubectl apply -f ../common/namespaces.yaml

# Install Prometheus + Grafana
echo "📊 Installing Prometheus Operator with Grafana..."
helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --values prometheus-values.yaml \
  --wait

# Wait for all pods to be ready
echo "⏳ Waiting for monitoring stack to be ready..."
kubectl wait --for=condition=ready pod \
  --all \
  --namespace=monitoring \
  --timeout=300s

# Get Grafana password
echo ""
echo "✅ Monitoring stack deployed successfully!"
echo ""
echo "📊 Grafana URL: http://localhost:3000"
echo "   Username: admin"
echo "   Password: admin123"
echo ""
echo "To access Grafana, run:"
echo "   kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80"
echo ""
echo "📈 Prometheus URL: http://localhost:9090"
echo "To access Prometheus, run:"
echo "   kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090"
echo ""
