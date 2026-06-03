#!/bin/bash
# Deploy DevSecOps stack - Author: Vignesh V
set -e

CLUSTER=${1:-"gitops-eks-prod"}
echo "==> Targeting cluster: $CLUSTER"
aws eks update-kubeconfig --name "$CLUSTER" --region ap-south-1

echo "==> Installing Vault"
helm repo add hashicorp https://helm.releases.hashicorp.com || true
helm repo update
helm upgrade --install vault hashicorp/vault \
  --namespace vault --create-namespace \
  --values vault/vault-values.yaml \
  --wait

echo "==> Installing OPA Gatekeeper"
helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts || true
helm repo update
helm upgrade --install gatekeeper gatekeeper/gatekeeper \
  --namespace gatekeeper-system --create-namespace \
  --wait

echo "==> Applying OPA constraint templates"
kubectl apply -f opa/policies/constraint-templates.yaml

echo "==> Applying secure app manifests"
kubectl apply -f k8s/vault-agent-inject.yaml
kubectl apply -f k8s/rbac-audit-logging.yaml

echo "==> Done! Run vault/aws-secret-engine.sh to configure dynamic secrets."
