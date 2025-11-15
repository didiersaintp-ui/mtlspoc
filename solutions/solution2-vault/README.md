# Solution 2: HashiCorp Vault OSS + cert-manager

## Overview

This solution uses **HashiCorp Vault OSS** (already deployed in infrastructure) with **cert-manager** for mTLS authentication:

- **Leverages existing Vault infrastructure** (0€ additional cost)
- **PKI Engine** for certificate issuance
- **Kubernetes auth** for cert-manager integration
- **Flexible TTL** (1h-24h certificates)
- **CRL or short-lived certs** for revocation

## Architecture

```
┌──────────────────────────────────────┐
│      HashiCorp Vault (HA)            │
│    PKI Secrets Engine                │
│  - Root CA (Vault internal)          │
│  - Intermediate CA (devices)         │
│  - Role-based cert generation        │
│  - CRL endpoint                      │
│  - TTL: 1h-24h configurable          │
└────────────┬─────────────────────────┘
             │
    ┌────────┴──────────┐
    │   cert-manager    │
    │  + vault-issuer   │
    │  (K8s Cluster)    │
    │  - K8s SA auth    │
    └────────┬──────────┘
             │
    ┌────────┴─────────┐
    │                  │
┌───▼────┐       ┌─────▼────┐
│Device 1│       │ Device N │
│ Cert   │       │  Cert    │
│(Vault) │       │ (Vault)  │
│TTL 24h │       │ TTL 24h  │
└───┬────┘       └─────┬────┘
    │                  │
    └────────┬─────────┘
             │ mTLS + CRL Check
    ┌────────▼──────────┐
    │   Backend API     │
    │ (.NET Core 8)     │
    │ + Vault client    │
    │ + CRL verify      │
    └───────────────────┘
```

## Performance Characteristics

| Metric | Value |
|--------|-------|
| Certificate TTL | 1h-24h (configurable) |
| Revocation Time (CRL) | 1-24h (cache interval) |
| Revocation Time (Short TTL) | ≤ 1h (if 1h TTL) |
| Latency Overhead | ~0ms (CRL cached) |
| Throughput | High (local CRL cache) |

## Why This Solution?

✅ **RECOMMENDED** for this project because:
1. **Vault OSS already deployed** - no additional infrastructure cost
2. **Team already trained** on Vault - no learning curve
3. **Fastest time-to-market** - familiar tools
4. **Flexible revocation** - CRL with cache OR short-lived certs
5. **Secrets management bonus** - can store other secrets

## Deployment

### Prerequisites

- Kubernetes cluster running
- HashiCorp Vault OSS deployed and accessible
- kubectl configured
- Helm 3 installed
- Vault CLI installed

### Quick Deploy

```bash
cd deployment
./deploy.sh
```

### Manual Deployment

```bash
# 1. Setup Vault PKI Engine
./setup-vault-pki.sh

# 2. Install cert-manager
helm install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --set installCRDs=true

# 3. Configure Vault Issuer
kubectl apply -f vault-issuer.yaml

# 4. Deploy backend API
kubectl apply -f backend-deployment.yaml
```

## Vault PKI Configuration

### Root CA (Internal)

```bash
# Enable PKI engine
vault secrets enable pki
vault secrets tune -max-lease-ttl=87600h pki

# Generate root CA
vault write pki/root/generate/internal \
  common_name="mTLS POC Root CA" \
  ttl=87600h
```

### Intermediate CA (Devices)

```bash
# Enable intermediate PKI
vault secrets enable -path=pki_devices pki
vault secrets tune -max-lease-ttl=8760h pki_devices

# Generate CSR
vault write -format=json pki_devices/intermediate/generate/internal \
  common_name="Device Intermediate CA" \
  ttl=43800h | jq -r '.data.csr' > device_ca.csr

# Sign with root CA
vault write pki/root/sign-intermediate csr=@device_ca.csr ttl=43800h

# Set signed certificate
vault write pki_devices/intermediate/set-signed certificate=@device_ca_signed.crt
```

### Device Role

```bash
# Create role for device certificates
vault write pki_devices/roles/device-cert \
  allowed_domains="device.mtls-demo.azure" \
  allow_subdomains=true \
  max_ttl=24h \
  key_type=rsa \
  key_bits=2048 \
  require_cn=false
```

## Device Registration

```bash
# Issue certificate for a device
vault write pki_devices/issue/device-cert \
  common_name=device-001.device.mtls-demo.azure \
  ttl=24h

# Returns:
# - certificate
# - private_key
# - serial_number
```

## Certificate Revocation

```bash
# Revoke a certificate
vault write pki_devices/revoke serial_number=<serial>

# CRL is automatically updated
# Download CRL
curl http://vault:8200/v1/pki_devices/crl -o devices.crl

# View revoked certificates
openssl crl -in devices.crl -noout -text
```

### Revocation Strategies

**Option 1: CRL with Cache (Default)**
- Cache CRL locally (refresh every 1-4h)
- Revocation effective within cache interval
- Low latency (~0ms after cache)
- Good for 30k devices

**Option 2: Short-lived Certificates**
- Issue 1h TTL certificates (like SPIRE)
- Auto-renewal via cert-manager
- Revocation within 1h (non-renewal)
- Higher cert operation volume

**Option 3: OCSP (Optional)**
- Real-time revocation check
- Additional latency (~50-200ms)
- More complex setup

## Testing

```bash
# Test device connection
cd ../device-simulator
dotnet run --device-id device-001 --vault-addr http://vault:8200

# Load test
cd ../../../testing/load-tests/k6
k6 run --env SOLUTION=vault test-mtls-connection.js
```

## Monitoring

```bash
# View Vault metrics
kubectl port-forward -n mtls-solution2 svc/vault 8200:8200

# Prometheus metrics at http://localhost:8200/v1/sys/metrics
```

## Security Features

- ✅ PKI Engine with Root + Intermediate CA
- ✅ Dynamic secrets (on-demand certificate generation)
- ✅ Audit logging (all operations logged)
- ✅ Kubernetes auth (service account integration)
- ✅ Auto-unseal with Azure Key Vault
- ✅ CRL/OCSP support

## Pros

- 💰 **Zero additional cost** (Vault already deployed)
- 🚀 **Fast implementation** (team knows Vault)
- 🔧 **Flexible TTL** (1h-24h configurable)
- 🔐 **Secrets management** bonus features
- 📊 **Mature tooling** (UI, CLI, API)

## Cons

- ⚠️ **CRL refresh delay** (1-24h unless short TTL)
- ⚠️ **OCSP latency** (~50-200ms if enabled)
- ⚠️ **CRL size** (grows with revocations, needs cleanup)

## Cost

- **License**: Free (MPL 2.0 - Vault OSS)
- **Infrastructure**: 0€ additional (Vault already deployed)
- **Training**: 0 days (team already trained)

## Performance Comparison

| Metric | Vault (CRL 1h) | Vault (TTL 1h) | SPIRE |
|--------|----------------|----------------|-------|
| Revocation Time | ≤ 1h | ≤ 1h | ≤ 1h |
| Connection Latency | ~0ms | ~0ms | ~0ms |
| Cert Operations/Day | Low | High | High |
| Infrastructure | Existing | Existing | New |
| Team Training | None | None | 5-10 days |

## Next Steps

1. Configure Vault PKI Engine
2. Deploy cert-manager with Vault issuer
3. Test device provisioning
4. Run load tests
5. Compare with Solution 1 (SPIRE) and Solution 3 (EJBCA)
