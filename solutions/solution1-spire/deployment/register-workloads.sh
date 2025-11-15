#!/bin/bash

# Register workloads with SPIRE Server

set -e

NAMESPACE="mtls-solution1"
TRUST_DOMAIN="mtls-demo.azure"

echo "📝 Registering workloads with SPIRE..."

# Wait for SPIRE Server to be fully ready
sleep 10

# Register SPIRE Agent (node attestation)
echo "🔧 Registering SPIRE Agents..."
kubectl exec -n ${NAMESPACE} spire-server-0 -- \
  /opt/spire/bin/spire-server entry create \
  -spiffeID spiffe://${TRUST_DOMAIN}/agent/k8s-node \
  -selector k8s_psat:cluster:mtls-demo-cluster \
  -node || echo "⚠️  Agent entry may already exist"

# Register backend API workload
echo "🔧 Registering backend API workload..."
kubectl exec -n ${NAMESPACE} spire-server-0 -- \
  /opt/spire/bin/spire-server entry create \
  -spiffeID spiffe://${TRUST_DOMAIN}/backend/api \
  -parentID spiffe://${TRUST_DOMAIN}/agent/k8s-node \
  -selector k8s:ns:${NAMESPACE} \
  -selector k8s:pod-label:app:mtls-backend \
  -dns mtls-backend.${NAMESPACE}.svc.cluster.local || echo "⚠️  Backend entry may already exist"

# Create parent entry for devices
echo "🔧 Creating parent entry for devices..."
kubectl exec -n ${NAMESPACE} spire-server-0 -- \
  /opt/spire/bin/spire-server entry create \
  -spiffeID spiffe://${TRUST_DOMAIN}/devices \
  -parentID spiffe://${TRUST_DOMAIN}/agent/k8s-node \
  -selector k8s:ns:${NAMESPACE} || echo "⚠️  Devices parent entry may already exist"

# Register sample devices (for testing)
echo "🔧 Registering sample devices..."
for i in {1..5}; do
  DEVICE_ID=$(printf "device-%03d" $i)
  kubectl exec -n ${NAMESPACE} spire-server-0 -- \
    /opt/spire/bin/spire-server entry create \
    -spiffeID spiffe://${TRUST_DOMAIN}/device/${DEVICE_ID} \
    -parentID spiffe://${TRUST_DOMAIN}/agent/k8s-node \
    -selector k8s:ns:${NAMESPACE} \
    -selector k8s:pod-label:device-id:${DEVICE_ID} \
    -ttl 3600 || echo "⚠️  Device ${DEVICE_ID} entry may already exist"
done

echo ""
echo "✅ Workload registration complete!"
echo ""
echo "📋 List all registered entries:"
kubectl exec -n ${NAMESPACE} spire-server-0 -- \
  /opt/spire/bin/spire-server entry show
