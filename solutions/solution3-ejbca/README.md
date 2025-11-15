# Solution 3: EJBCA Community + cert-manager

## Overview

This solution uses **EJBCA Community Edition** (traditional PKI) with **cert-manager**:

- **Traditional X.509 PKI** architecture
- **Web UI** for CA management
- **CRL and OCSP** support
- **External issuer** for cert-manager

## Architecture

```
┌──────────────────────────────────────┐
│         EJBCA Community              │
│    (Private CA - Root & Sub CA)      │
│  - Issues device certificates        │
│  - Manages CRL/OCSP                  │
│  - Web UI administration             │
└────────────┬─────────────────────────┘
             │
    ┌────────┴──────────┐
    │   cert-manager    │
    │ + EJBCA external  │
    │      issuer       │
    └────────┬──────────┘
             │
    ┌────────┴─────────┐
    │                  │
┌───▼────┐       ┌─────▼────┐
│Device 1│       │ Device N │
│ Cert   │       │  Cert    │
└───┬────┘       └─────┬────┘
    │                  │
    └────────┬─────────┘
             │ mTLS + CRL/OCSP Check
    ┌────────▼──────────┐
    │   Backend API     │
    │ (.NET Core 8)     │
    │ + CRL/OCSP verify │
    └───────────────────┘
```

## Status

⚠️ **Not fully implemented** - This solution is provided for comparison purposes.

EJBCA setup is more complex and requires:
- WildFly application server
- Database (MariaDB/PostgreSQL)
- Manual CA configuration

For this POC, we recommend **Solution 2 (Vault)** which provides similar functionality with easier setup.

## Why Solution 2 (Vault) is better

| Feature | EJBCA | Vault OSS |
|---------|-------|-----------|
| Setup Complexity | High | Medium |
| Infrastructure | New deployment | Already exists |
| Team Training | Required | None (already trained) |
| Secrets Management | No | Yes |
| API | REST | Rich REST API |
| Performance | Similar (CRL) | Similar (CRL) |

## Quick Reference

For organizations that specifically need traditional PKI separation from secrets management, EJBCA is a good choice. However, for this project, **Vault OSS (Solution 2)** is strongly recommended.

## Deployment (Placeholder)

```bash
# This would deploy EJBCA via Helm
# helm install ejbca-community ...

# For this POC, focus on Solution 1 (SPIRE) and Solution 2 (Vault)
```

## Conclusion

Solution 3 is documented for completeness, but **Solution 2 (Vault)** provides all the PKI features needed while leveraging existing infrastructure.
