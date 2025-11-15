# mTLS POC - Quick Start Guide

Get up and running in **30 minutes**! 🚀

---

## Prerequisites

You need:
- Azure subscription
- Basic knowledge of Kubernetes
- Command line access (Linux/WSL/macOS)

---

## Step 1: Setup Environment (5 min)

```bash
# Clone the repository (if not already done)
cd mtlspoc

# Run environment setup
./scripts/setup-environment.sh

# This installs: Azure CLI, kubectl, Terraform, Helm, Vault CLI, k6, .NET 8
```

---

## Step 2: Login to Azure (2 min)

```bash
# Login
az login

# Set your subscription
az account set --subscription "<your-subscription-id>"

# Verify
az account show
```

---

## Step 3: Deploy Infrastructure (10 min)

```bash
cd infrastructure/terraform/azure

# Initialize Terraform
terraform init

# Deploy (will take ~8-10 minutes)
terraform apply -auto-approve

# Configure kubectl
az aks get-credentials \
  --resource-group mtlspoc-dev-rg \
  --name mtlspoc-dev-aks

# Verify
kubectl get nodes
```

---

## Step 4: Deploy Solutions (10 min)

```bash
cd ../../../

# Deploy all solutions (interactive)
./scripts/deploy-all.sh

# Answer 'y' to deploy:
# - Monitoring stack
# - Solution 1 (SPIRE)
# - Solution 2 (Vault) ⭐ Recommended
# Answer 'n' for Solution 3 (EJBCA) - not needed for POC
```

**What happens:**
- Prometheus + Grafana deployed
- SPIRE Server + Agents deployed
- Vault + cert-manager deployed
- Backend APIs deployed for each solution

---

## Step 5: Verify Deployment (2 min)

```bash
# Check all pods are running
kubectl get pods --all-namespaces | grep mtls

# Should show pods in:
# - mtls-solution1 (SPIRE)
# - mtls-solution2 (Vault)
# - monitoring (Prometheus/Grafana)
```

---

## Step 6: Run Comparison Tests (5 min)

```bash
# Run all benchmarks
./scripts/run-comparison.sh

# This runs:
# 1. Latency benchmark
# 2. Throughput benchmark
# 3. Revocation time comparison
# 4. Generates comparison report
```

---

## Step 7: View Results (2 min)

```bash
# View the comparison report
cat testing/comparison-scripts/results/comparison_report_*.md

# Access Grafana dashboards
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

# Open http://localhost:3000
# Username: admin
# Password: admin123
```

---

## 🎉 You're Done!

You now have:
- ✅ Full infrastructure deployed on Azure
- ✅ 2 mTLS solutions running (SPIRE + Vault)
- ✅ Complete comparison benchmarks
- ✅ Detailed comparison report

---

## What's Next?

### Review the Report

```bash
cd testing/comparison-scripts/results
cat comparison_report_*.md
```

The report shows:
- Latency comparison
- Throughput comparison
- Revocation time comparison
- Cost analysis
- **Recommendation**: Solution 2 (Vault) ⭐

### Deep Dive

- **Architecture**: See `docs/architecture.md`
- **Deployment Guide**: See `docs/deployment-guide.md`
- **Solution 1 (SPIRE)**: See `solutions/solution1-spire/README.md`
- **Solution 2 (Vault)**: See `solutions/solution2-vault/README.md`

### Test Individual Solutions

**Test SPIRE:**
```bash
kubectl port-forward -n mtls-solution1 svc/mtls-backend 8443:8443

# View SPIRE entries
kubectl exec -n mtls-solution1 spire-server-0 -- \
  /opt/spire/bin/spire-server entry show
```

**Test Vault:**
```bash
kubectl port-forward -n mtls-solution2 svc/vault 8200:8200

# Access Vault UI at http://localhost:8200
# Token is in: solutions/solution2-vault/deployment/vault-keys.json
```

---

## Cleanup (Optional)

When you're done testing:

```bash
# Delete Kubernetes resources
kubectl delete namespace mtls-solution1
kubectl delete namespace mtls-solution2
kubectl delete namespace monitoring
kubectl delete namespace cert-manager

# Destroy Azure infrastructure
cd infrastructure/terraform/azure
terraform destroy -auto-approve
```

---

## Troubleshooting

### Pods not starting?

```bash
kubectl describe pod <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace>
```

### Vault sealed?

```bash
cd solutions/solution2-vault/deployment
./init-vault.sh
```

### Need help?

- Check `docs/deployment-guide.md` for detailed instructions
- Review solution-specific READMEs
- Check pod logs for errors

---

## Key Files

| File | Description |
|------|-------------|
| `README.md` | Main project documentation |
| `QUICKSTART.md` | This file - fast setup guide |
| `docs/architecture.md` | Architecture documentation |
| `docs/deployment-guide.md` | Complete deployment guide |
| `scripts/setup-environment.sh` | Install all prerequisites |
| `scripts/deploy-all.sh` | Deploy all solutions |
| `scripts/run-comparison.sh` | Run all benchmarks |

---

## Expected Timeline

| Step | Time | Status |
|------|------|--------|
| Setup environment | 5 min | ⚙️ |
| Azure login | 2 min | 🔐 |
| Deploy infrastructure | 10 min | ☁️ |
| Deploy solutions | 10 min | 🚀 |
| Verify deployment | 2 min | ✅ |
| Run tests | 5 min | 🧪 |
| View results | 2 min | 📊 |
| **TOTAL** | **~30 min** | 🎉 |

---

## Success Criteria

You should have:

- [x] AKS cluster running with 3+ nodes
- [x] SPIRE Server + Agents deployed
- [x] Vault + cert-manager deployed
- [x] Backend APIs responding to health checks
- [x] Prometheus + Grafana monitoring active
- [x] Comparison benchmarks completed
- [x] Report generated with recommendation

---

## Final Recommendation

Based on the comparison:

**🏆 Use Solution 2 (Vault + cert-manager)**

Why?
- ✅ Leverages existing Vault OSS infrastructure
- ✅ No team training required
- ✅ Fastest time-to-market
- ✅ Acceptable performance (1h-24h revocation)
- ✅ Easy migration to SPIRE if needed

Alternative: Use SPIRE if sub-1h revocation is critical.

---

**Questions?** Check the full documentation in `/docs/`

**Happy testing!** 🚀
