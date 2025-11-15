#!/bin/bash

# Deploy SPIFFE/SPIRE Solution (Solution 1)

set -e

NAMESPACE="mtls-solution1"
SOLUTION_NAME="spiffe-spire"

echo "🚀 Deploying Solution 1: SPIFFE/SPIRE"
echo "========================================="

# Create namespace
echo "📁 Creating namespace ${NAMESPACE}..."
kubectl apply -f ../../../infrastructure/kubernetes/common/namespaces.yaml

# Deploy SPIRE Server
echo "🔧 Deploying SPIRE Server..."
kubectl apply -f spire-server.yaml

# Wait for SPIRE Server to be ready
echo "⏳ Waiting for SPIRE Server to be ready..."
kubectl wait --for=condition=ready pod \
  -l app=spire-server \
  -n ${NAMESPACE} \
  --timeout=300s

echo "✅ SPIRE Server is ready"

# Deploy SPIRE Agent (DaemonSet)
echo "🔧 Deploying SPIRE Agent..."
kubectl apply -f spire-agent.yaml

# Wait for SPIRE Agents to be ready
echo "⏳ Waiting for SPIRE Agents to be ready..."
sleep 30
kubectl wait --for=condition=ready pod \
  -l app=spire-agent \
  -n ${NAMESPACE} \
  --timeout=300s

echo "✅ SPIRE Agents are ready"

# Deploy backend API
echo "🔧 Deploying backend API..."
kubectl apply -f backend-deployment.yaml

# Wait for backend to be ready
echo "⏳ Waiting for backend API to be ready..."
kubectl wait --for=condition=ready pod \
  -l app=mtls-backend \
  -n ${NAMESPACE} \
  --timeout=300s

echo "✅ Backend API is ready"

# Register backend workload with SPIRE
echo "📝 Registering backend workload with SPIRE..."
./register-workloads.sh

# Display status
echo ""
echo "========================================="
echo "✅ Solution 1 (SPIFFE/SPIRE) deployed successfully!"
echo "========================================="
echo ""
echo "📊 Deployment Status:"
kubectl get pods -n ${NAMESPACE}
echo ""
echo "🔗 Services:"
kubectl get svc -n ${NAMESPACE}
echo ""
echo "📈 To view SPIRE Server metrics:"
echo "   kubectl port-forward -n ${NAMESPACE} spire-server-0 9988:9988"
echo "   Open: http://localhost:9988/metrics"
echo ""
echo "🔍 To test the backend API:"
echo "   kubectl port-forward -n ${NAMESPACE} svc/mtls-backend 8443:8443"
echo "   curl --cacert ca.crt --cert device.crt --key device.key https://localhost:8443/health"
echo ""
echo "📝 To register a device:"
echo "   ./register-device.sh <device-id>"
echo ""
