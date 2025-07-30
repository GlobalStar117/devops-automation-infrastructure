# ⚠️ DEPRECATED: N8n Terraform Deployment

## Status: NOT RECOMMENDED - USE OFFICIAL YAML MANIFESTS INSTEAD

This Terraform configuration is **outdated and non-functional** for the following reasons:

### Issues:
1. **No Official Helm Chart**: n8n does not provide an official Helm chart
2. **Broken Repository URL**: `https://n8nio.github.io/n8n` returns 404
3. **Outdated Chart Version**: `0.22.0` is no longer available
4. **Wrong Approach**: n8n officially recommends direct YAML manifests

### ✅ Correct Deployment Method:
Use the **official n8n Kubernetes manifests** as documented in:
- [n8n AWS Documentation](https://docs.n8n.io/hosting/installation/server-setups/aws/)
- [n8n Azure Documentation](https://docs.n8n.io/hosting/installation/server-setups/azure/)
- [n8n Google Cloud Documentation](https://docs.n8n.io/hosting/installation/server-setups/google-cloud/)

### Current Working Deployment:
N8n is successfully deployed using:
```bash
cd ../../n8n-kubernetes-hosting/
kubectl apply -f .
```

**Access URL**: `http://a4a10a68ad1f74381852d0b78481a1b6-573303169.us-east-2.elb.amazonaws.com:5678`

---

*This directory is kept for reference only. Do not use for new deployments.* 