# Solution 1: SPIFFE/SPIRE + cert-manager

## Overview

This solution uses **SPIFFE/SPIRE** (CNCF Graduated project) for mTLS authentication with:
- **Short-lived certificates** (1 hour TTL by default)
- **Automatic rotation** via Workload API
- **Zero Trust architecture** with identity attestation
- **No CRL/OCSP needed** - instant revocation via non-renewal

## Architecture

```
┌─────────────────────────────────────────────┐
│              SPIRE SERVER                    │
│  (Kubernetes - Signing Authority)            │
│  - Manages SPIFFE IDs                        │
│  - Signs SVIDs (certificates)                │
│  - Attestation policy                        │
└──────────────────┬──────────────────────────┘
                   │
        ┌──────────┴──────────┐
        │                     │
┌───────▼──────┐    ┌────────▼────────┐
│ SPIRE AGENT  │    │  SPIRE AGENT    │
│  (Node 1)    │    │   (Node 2)      │
│              │    │                 │
│ ┌──────────┐ │    │  ┌──────────┐  │
│ │ Device 1 │ │    │  │ Device N │  │
│ │  SVID    │ │    │  │   SVID   │  │
│ └──────────┘ │    │  └──────────┘  │
└──────────────┘    └─────────────────┘
         │                   │
         └─────────┬─────────┘
                   │ mTLS (1h TTL certificates)
         ┌─────────▼─────────┐
         │   Backend API     │
         │  (.NET Core 8)    │
         │ + SPIRE Workload  │
         └───────────────────┘
```

## Performance Characteristics

| Metric | Value |
|--------|-------|
| Certificate TTL | 1 hour (configurable) |
| Revocation Time | ≤ 1 hour (via non-renewal) |
| Latency Overhead | ~0ms (no CRL/OCSP checks) |
| Throughput | High (no external validation) |

## Deployment

### Prerequisites

- Kubernetes cluster running
- kubectl configured
- Helm 3 installed

### Quick Deploy

```bash
cd deployment
./deploy.sh
```

### Manual Deployment

```bash
# 1. Create namespace
kubectl apply -f ../../../infrastructure/kubernetes/common/namespaces.yaml

# 2. Deploy SPIRE Server
kubectl apply -f spire-server.yaml

# 3. Deploy SPIRE Agent (DaemonSet)
kubectl apply -f spire-agent.yaml

# 4. Wait for SPIRE to be ready
kubectl wait --for=condition=ready pod -l app=spire-server -n mtls-solution1 --timeout=300s

# 5. Deploy backend API
kubectl apply -f backend-deployment.yaml

# 6. Register workloads
./register-workloads.sh
```

## Device Registration

```bash
# Register a device with SPIRE
kubectl exec -n mtls-solution1 spire-server-0 -- \
  /opt/spire/bin/spire-server entry create \
  -spiffeID spiffe://mtls-demo.azure/device/device-001 \
  -parentID spiffe://mtls-demo.azure/agent/k8s-node \
  -selector k8s:ns:mtls-solution1 \
  -selector k8s:pod-label:device-id:device-001
```

## Revocation

```bash
# Revoke a device by deleting its SPIRE entry
kubectl exec -n mtls-solution1 spire-server-0 -- \
  /opt/spire/bin/spire-server entry delete \
  -spiffeID spiffe://mtls-demo.azure/device/device-001

# Device will be blocked within 1 hour (certificate TTL)
```

## Testing

```bash
# Test device connection
cd ../device-simulator
dotnet run --device-id device-001

# Load test
cd ../../../testing/load-tests/k6
k6 run --env SOLUTION=spire test-mtls-connection.js
```

## Monitoring

```bash
# View SPIRE Server metrics
kubectl port-forward -n mtls-solution1 spire-server-0 9988:9988

# Prometheus metrics at http://localhost:9988/metrics
```

## Security Features

- ✅ Automatic key rotation
- ✅ Short-lived credentials (1h)
- ✅ Node attestation
- ✅ Workload attestation
- ✅ No long-lived secrets on devices
- ✅ Zero Trust architecture

## Pros

- 🚀 **Best performance** (no CRL/OCSP checks)
- 🔒 **Fastest revocation** (≤1h via TTL)
- 🏗️ **Modern Zero Trust** architecture
- 💰 **Free and open source**

## Cons

- 📚 **Learning curve** for teams new to SPIFFE/SPIRE
- 🔧 **Requires SPIRE Agent** on all nodes
- ⚙️ **More complex** initial setup

## Cost

- **License**: Free (Apache 2.0)
- **Infrastructure**: AKS nodes only (~300€/month for 30k devices)
- **Training**: ~5-10 days for team

## Next Steps

1. Test with device simulator
2. Run load tests
3. Compare with Solution 2 (Vault) and Solution 3 (EJBCA)
4. Review metrics in Grafana
