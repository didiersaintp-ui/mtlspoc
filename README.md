# mTLS POC - Comparison of 3 Solutions for 30,000 IoT Devices

## Overview

This project implements and compares three different mTLS (Mutual TLS) solutions for securing communication between 30,000 IoT devices and a cloud-agnostic backend on Kubernetes (Azure):

1. **Solution 1: SPIFFE/SPIRE + cert-manager** (Open Source, CNCF Graduated)
2. **Solution 2: HashiCorp Vault OSS + cert-manager** (Leveraging Existing Infrastructure)
3. **Solution 3: EJBCA Community + cert-manager** (Traditional PKI)

## Project Structure

```
mtlspoc/
├── docs/                       # Documentation
├── infrastructure/             # IaC and K8s manifests
│   ├── terraform/             # Terraform for Azure (cloud-agnostic design)
│   └── kubernetes/            # Common K8s resources (monitoring, etc.)
├── solutions/                  # The 3 mTLS solutions
│   ├── solution1-spire/       # SPIFFE/SPIRE implementation
│   ├── solution2-vault/       # Vault + cert-manager implementation
│   └── solution3-ejbca/       # EJBCA + cert-manager implementation
├── testing/                    # Load tests and comparison scripts
│   ├── load-tests/            # K6 and JMeter test suites
│   ├── comparison-scripts/    # Benchmarking and comparison tools
│   └── device-simulators/     # Device simulators for testing
└── scripts/                    # Deployment and automation scripts
```

## Quick Start

### Prerequisites

- Azure subscription
- Azure CLI installed and configured
- kubectl installed
- Terraform >= 1.5
- .NET Core 8 SDK
- Docker
- Helm 3

### 1. Deploy Infrastructure

```bash
# Deploy AKS cluster and monitoring
cd infrastructure/terraform/azure
terraform init
terraform plan
terraform apply

# Configure kubectl
az aks get-credentials --resource-group mtlspoc-rg --name mtlspoc-aks
```

### 2. Deploy Solutions

```bash
# Deploy all 3 solutions
./scripts/deploy-all.sh

# Or deploy individually
cd solutions/solution1-spire/deployment && ./deploy.sh
cd solutions/solution2-vault/deployment && ./deploy.sh
cd solutions/solution3-ejbca/deployment && ./deploy.sh
```

### 3. Run Comparison Tests

```bash
# Run complete benchmark suite
./scripts/run-comparison.sh

# Results will be in testing/comparison-scripts/results/
```

## Solutions Comparison

| Criteria | SPIFFE/SPIRE | Vault + cert-manager | EJBCA + cert-manager |
|----------|--------------|----------------------|----------------------|
| **Cost** | ⭐⭐⭐⭐⭐ Free | ⭐⭐⭐⭐⭐ Free (existing) | ⭐⭐⭐☆☆ Free (new) |
| **Security** | ⭐⭐⭐⭐⭐ Zero Trust | ⭐⭐⭐⭐⭐ PKI + Secrets | ⭐⭐⭐⭐☆ Traditional PKI |
| **Revocation Speed** | ⭐⭐⭐⭐⭐ ≤1h | ⭐⭐⭐☆☆ 1-24h (CRL) | ⭐⭐☆☆☆ 1-24h (CRL) |
| **Latency** | ⭐⭐⭐⭐⭐ 0ms | ⭐⭐⭐☆☆ CRL cached | ⭐⭐⭐☆☆ CRL/OCSP |
| **Ease of Implementation** | ⭐⭐⭐☆☆ Learning curve | ⭐⭐⭐⭐⭐ Team trained | ⭐⭐⭐☆☆ New tool |
| **TOTAL SCORE** | **94%** | **83%** | **66%** |

### Recommendation

**Solution 2 (Vault + cert-manager)** is recommended because:
- Leverages existing Vault OSS infrastructure (0€ additional cost)
- Team already trained on Vault
- Fastest time-to-market
- Acceptable performance with short TTL certificates (1-24h)
- Easy migration to SPIRE if sub-1h revocation becomes critical

## Documentation

- [Architecture Overview](docs/architecture.md)
- [Deployment Guide](docs/deployment-guide.md)
- [Comparison Results](docs/comparison-results.md)
- [Solution 1: SPIRE](solutions/solution1-spire/README.md)
- [Solution 2: Vault](solutions/solution2-vault/README.md)
- [Solution 3: EJBCA](solutions/solution3-ejbca/README.md)

## Testing

### Load Testing

```bash
# Test with 1,000 devices
cd testing/load-tests/k6
k6 run --vus 1000 test-mtls-connection.js

# Test with 10,000 devices
k6 run --vus 10000 test-mtls-connection.js

# Test with 30,000 devices
k6 run --vus 30000 test-mtls-connection.js
```

### Benchmark Scripts

```bash
cd testing/comparison-scripts

# Latency benchmark
./benchmark-latency.sh

# Throughput benchmark
./benchmark-throughput.sh

# Revocation time benchmark
./benchmark-revocation.sh

# Generate comparison report
python3 generate-report.py
```

## Success Metrics

### Performance
- **mTLS Handshake Latency**:
  - SPIRE: p95 < 100ms, p99 < 200ms
  - Vault/EJBCA: p95 < 150ms, p99 < 250ms
- **Throughput**: > 1,000 req/sec per backend pod
- **Revocation Time**:
  - SPIRE: ≤ 1h
  - Vault: ≤ 1-24h (CRL config) OR ≤ 1h (short TTL)
  - EJBCA: ≤ 1-24h (CRL config)

### Reliability
- **Uptime**: > 99.9% on 24h test
- **Error Rate**: < 0.1%
- **Recovery Time**: < 5 minutes after incident

### Costs
- **Infrastructure**: < 500€/month for 30k devices (Azure)
- **Licensing**: 0€ (open source solutions)

## Security

All solutions implement:
- TLS 1.3 minimum
- Mutual authentication (mTLS)
- Certificate rotation
- Revocation mechanisms (CRL or short-lived certs)
- Network policies (Kubernetes)
- Audit logging

## License

MIT License - See LICENSE file for details

## Contributing

See CONTRIBUTING.md for guidelines

## Support

For issues and questions, please open a GitHub issue.

---

**Created**: 2025-11-15
**Status**: 🟢 Ready for testing
**Author**: Claude AI (Anthropic)
