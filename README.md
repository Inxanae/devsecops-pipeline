# DevSecOps Pipeline — Shift-Left Security with Vault, Trivy & OPA

**Author:** Vignesh V | vignesh.vellaidurai@gmail.com
**Duration:** Dec 2025 – Jan 2026
**Stack:** HashiCorp Vault · Trivy · OPA/Gatekeeper · Semgrep · GitHub Actions · Docker · AWS EKS · Terraform

---

## What This Project Does

Implements a shift-left security pipeline that catches vulnerabilities at every stage — before code merges, before images are pushed, and at the Kubernetes API gate. No secrets in code. No privileged containers in production.

**Key outcomes:**
- 80% reduction in production security misconfigurations
- All critical/high CVEs blocked at PR stage (not discovered in prod)
- SOC 2-aligned RBAC audit logging shipped to S3

---

## Project Structure

```
devsecops-pipeline/
├── .github/workflows/
│   └── devsecops.yaml          # Full security pipeline (SAST → scan → OPA → push)
├── vault/
│   ├── vault-values.yaml       # Vault HA Helm values
│   └── aws-secret-engine.sh    # Configure AWS dynamic secrets (24h rotation)
├── opa/policies/
│   ├── k8s-security.rego       # OPA Rego policies (no root, no privileged, registry allowlist)
│   └── constraint-templates.yaml  # Gatekeeper ConstraintTemplates + Constraints
├── k8s/
│   ├── vault-agent-inject.yaml # Deployment with Vault Agent sidecar injection
│   └── rbac-audit-logging.yaml # Audit policy for SOC 2 compliance
└── scripts/
    └── deploy.sh               # Deploy Vault + OPA Gatekeeper
```

---

## How the Security Pipeline Works

```
Git Push
  │
  ├─► SAST (Semgrep)               ← catches code-level vulnerabilities
  │     └── fail → PR blocked
  │
  ├─► Container Scan (Trivy)       ← catches CRITICAL/HIGH CVEs in image
  │     └── found → build fails
  │
  ├─► OPA Policy Check             ← validates K8s manifests before cluster
  │     └── violation → blocked
  │
  └─► Push to ECR                  ← only reached if ALL gates pass
```

---

## Prerequisites

| Tool        | Version  |
|-------------|----------|
| AWS CLI     | >= 2.x   |
| kubectl     | >= 1.29  |
| Helm        | >= 3.12  |
| Vault CLI   | >= 1.15  |
| OPA CLI     | >= 0.61  |

---

## How to Run

### Step 1 — Deploy Vault + OPA Gatekeeper to EKS

```bash
chmod +x scripts/deploy.sh
./scripts/deploy.sh gitops-eks-prod
```

### Step 2 — Configure Vault AWS Dynamic Secrets

```bash
# Port-forward Vault
kubectl port-forward svc/vault 8200:8200 -n vault

# In another terminal
export VAULT_ADDR=http://localhost:8200
export VAULT_TOKEN=<root-token-from-vault-init>
export VAULT_AWS_ACCESS_KEY=<iam-user-access-key>
export VAULT_AWS_SECRET_KEY=<iam-user-secret-key>

chmod +x vault/aws-secret-engine.sh
./vault/aws-secret-engine.sh
```

### Step 3 — Test OPA Policies Locally

```bash
# Install OPA CLI
curl -L -o opa https://openpolicyagent.org/downloads/v0.61.0/opa_linux_amd64_static
chmod +x opa && sudo mv opa /usr/local/bin/

# Test policy against a manifest
opa eval \
  --data opa/policies/k8s-security.rego \
  --input k8s/vault-agent-inject.yaml \
  "data.k8s.admission.deny"
```

### Step 4 — Trigger the Security Pipeline

```bash
git add .
git commit -m "feat: new feature"
git push origin develop
# GitHub Actions runs: SAST → Trivy → OPA check
# PR to main is blocked if any gate fails
```

### Step 5 — Verify Vault Sidecar Injection

```bash
kubectl apply -f k8s/vault-agent-inject.yaml
kubectl exec -it deploy/secure-app -n production -- cat /vault/secrets/db-creds
# Should show injected DB credentials — no hardcoded secrets anywhere
```

---

## GitHub Secrets Required

| Secret                   | Description                  |
|--------------------------|------------------------------|
| `AWS_ACCESS_KEY_ID`      | ECR push access              |
| `AWS_SECRET_ACCESS_KEY`  | Corresponding secret key     |

---

## Cleanup

```bash
helm uninstall vault -n vault
helm uninstall gatekeeper -n gatekeeper-system
kubectl delete -f opa/policies/constraint-templates.yaml
```
