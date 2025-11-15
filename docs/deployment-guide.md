# mTLS POC - Deployment Guide

## Complete Step-by-Step Deployment

This guide walks you through deploying all infrastructure and solutions for the mTLS POC.

---

## Prerequisites

### Required Tools
- Azure CLI
- kubectl
- Terraform >= 1.5
- Helm 3
- .NET Core 8 SDK
- jq
- Python 3
- Vault CLI
- k6 (for load testing)

### Quick Setup

Run the environment setup script:

```bash
./scripts/setup-environment.sh
```

This will install all required tools automatically.

---

## Step 1: Azure Login and Configuration

```bash
# Login to Azure
az login

# List subscriptions
az account list --output table

# Set active subscription
az account set --subscription "<your-subscription-id>"

# Verify
az account show
```

---

## Step 2: Deploy Azure Infrastructure

```bash
cd infrastructure/terraform/azure

# Initialize Terraform
terraform init

# Review the plan
terraform plan

# Apply configuration
terraform apply

# Note the outputs (AKS cluster name, resource group, etc.)
```

**Expected outputs:**
- AKS cluster created
- Azure Container Registry created
- Key Vault created (for Vault auto-unseal)
- Virtual Network configured

---

## Step 3: Configure kubectl

```bash
# Get AKS credentials
az aks get-credentials \
  --resource-group mtlspoc-dev-rg \
  --name mtlspoc-dev-aks

# Verify connection
kubectl cluster-info
kubectl get nodes
```

---

## Step 4: Deploy Monitoring Stack

```bash
cd infrastructure/kubernetes/monitoring

# Deploy Prometheus + Grafana
./deploy-monitoring.sh

# Wait for pods to be ready
kubectl get pods -n monitoring

# Access Grafana
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

# Open http://localhost:3000
# Username: admin
# Password: admin123
```

---

## Step 5: Deploy mTLS Solutions

### Option A: Deploy All Solutions

```bash
# From project root
./scripts/deploy-all.sh
```

This interactive script will guide you through deploying:
1. Solution 1: SPIFFE/SPIRE
2. Solution 2: Vault + cert-manager
3. Solution 3: EJBCA (optional, not fully implemented)

### Option B: Deploy Solutions Individually

#### Solution 1: SPIFFE/SPIRE

```bash
cd solutions/solution1-spire/deployment

# Deploy SPIRE
./deploy.sh

# Verify deployment
kubectl get pods -n mtls-solution1
kubectl get svc -n mtls-solution1

# View SPIRE entries
kubectl exec -n mtls-solution1 spire-server-0 -- \
  /opt/spire/bin/spire-server entry show
```

#### Solution 2: Vault + cert-manager (Recommended)

```bash
cd solutions/solution2-vault/deployment

# Deploy Vault and cert-manager
./deploy.sh

# This script will:
# 1. Deploy Vault
# 2. Initialize and unseal Vault
# 3. Setup PKI Engine
# 4. Install cert-manager
# 5. Configure Vault Issuer
# 6. Deploy backend API

# Verify deployment
kubectl get pods -n mtls-solution2

# Access Vault UI
kubectl port-forward -n mtls-solution2 svc/vault 8200:8200
# Open http://localhost:8200
# Token is in: solutions/solution2-vault/deployment/vault-keys.json
```

---

## Step 6: Verify Deployments

### Check All Pods

```bash
# View all mTLS solution pods
kubectl get pods --all-namespaces | grep mtls

# Should show pods in:
# - mtls-solution1 (SPIRE)
# - mtls-solution2 (Vault)
```

### Check Services

```bash
kubectl get svc -n mtls-solution1
kubectl get svc -n mtls-solution2
```

### View Logs

```bash
# SPIRE Server logs
kubectl logs -n mtls-solution1 spire-server-0

# Vault logs
kubectl logs -n mtls-solution2 vault-0

# Backend API logs
kubectl logs -n mtls-solution1 -l app=mtls-backend
kubectl logs -n mtls-solution2 -l app=mtls-backend
```

---

## Step 7: Run Comparison Tests

```bash
# Run all comparison benchmarks
./scripts/run-comparison.sh

# This will:
# 1. Benchmark latency for all solutions
# 2. Benchmark throughput (req/s)
# 3. Benchmark revocation time
# 4. Generate comparison report
```

### View Results

```bash
cd testing/comparison-scripts/results

# View the latest report
cat comparison_report_*.md

# View individual benchmark results
cat latency_comparison_*.txt
cat throughput_comparison_*.txt
cat revocation_comparison_*.txt
```

---

## Step 8: Test Device Connectivity

### SPIRE Solution

```bash
cd solutions/solution1-spire/device-simulator

# Run device simulator (when implemented)
dotnet run --device-id device-001
```

### Vault Solution

```bash
cd solutions/solution2-vault/deployment

# Issue a test certificate
source vault-token.sh  # Load Vault token

vault write pki_devices/issue/device-cert \
  common_name=test-device.device.mtls-demo.azure \
  ttl=24h

# Test connection with certificate
# (Use the certificate and key from above)
```

---

## Step 9: Monitor Performance

### Grafana Dashboards

```bash
# Access Grafana
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

# Open http://localhost:3000
# Navigate to "mTLS Solutions Comparison" dashboard
```

### Prometheus Metrics

```bash
# Access Prometheus
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090

# Open http://localhost:9090
# Query examples:
# - mtls_certificate_validations_total
# - mtls_request_duration_seconds
# - http_requests_total
```

### SPIRE Metrics

```bash
kubectl port-forward -n mtls-solution1 spire-server-0 9988:9988
# Open http://localhost:9988/metrics
```

### Vault Metrics

```bash
kubectl port-forward -n mtls-solution2 svc/vault 8200:8200
# Open http://localhost:8200/v1/sys/metrics?format=prometheus
```

---

## Step 10: Load Testing (Optional)

### Test with K6

```bash
cd testing/load-tests/k6

# Test Solution 1 (SPIRE) with 1,000 virtual users
k6 run --vus 1000 --duration 60s \
  --env SOLUTION=spire \
  --env API_HOST=mtls-backend.mtls-solution1.svc.cluster.local \
  --env API_PORT=8443 \
  test-mtls-connection.js

# Test Solution 2 (Vault) with 1,000 virtual users
k6 run --vus 1000 --duration 60s \
  --env SOLUTION=vault \
  --env API_HOST=mtls-backend.mtls-solution2.svc.cluster.local \
  --env API_PORT=8443 \
  test-mtls-connection.js

# Test with 10,000 virtual users (scale up AKS first!)
k6 run --vus 10000 --duration 300s \
  --env SOLUTION=vault \
  --env API_HOST=mtls-backend.mtls-solution2.svc.cluster.local \
  --env API_PORT=8443 \
  test-mtls-connection.js
```

---

## Troubleshooting

### Pods Not Starting

```bash
# Describe pod to see errors
kubectl describe pod <pod-name> -n <namespace>

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

### Vault Not Unsealed

```bash
cd solutions/solution2-vault/deployment

# Re-run unseal script
./init-vault.sh
```

### SPIRE Agent Not Connecting

```bash
# Check SPIRE Server is ready
kubectl get pods -n mtls-solution1

# Check agent logs
kubectl logs -n mtls-solution1 -l app=spire-agent
```

### cert-manager Issues

```bash
# Check cert-manager logs
kubectl logs -n cert-manager -l app.kubernetes.io/name=cert-manager

# Check certificate status
kubectl get certificates -A
kubectl describe certificate <cert-name> -n <namespace>
```

---

## Cleanup

### Delete Solutions

```bash
# Delete all mTLS namespaces
kubectl delete namespace mtls-solution1
kubectl delete namespace mtls-solution2
kubectl delete namespace mtls-solution3
kubectl delete namespace monitoring
kubectl delete namespace cert-manager
```

### Destroy Infrastructure

```bash
cd infrastructure/terraform/azure

# Destroy all Azure resources
terraform destroy
```

---

## Next Steps

1. ✅ Review the comparison report in `testing/comparison-scripts/results/`
2. ✅ Make a decision on which solution to use
3. ✅ Prepare for production deployment
4. ✅ Implement device provisioning automation
5. ✅ Setup CI/CD pipelines
6. ✅ Configure backups and disaster recovery

---

## Support

For issues or questions:
- Check the main README.md
- Review solution-specific READMEs
- Check GitHub issues

---

**Document Version**: 1.0
**Last Updated**: 2025-11-15
**Status**: Ready for deployment
