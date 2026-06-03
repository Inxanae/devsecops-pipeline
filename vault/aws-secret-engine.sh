#!/bin/bash
# Configure Vault AWS Secret Engine for dynamic IAM credentials
# Author: Vignesh V
set -e

VAULT_ADDR=${VAULT_ADDR:-"http://127.0.0.1:8200"}
: "${VAULT_AWS_ACCESS_KEY:?VAULT_AWS_ACCESS_KEY is required}"
: "${VAULT_AWS_SECRET_KEY:?VAULT_AWS_SECRET_KEY is required}"

echo "==> Enabling AWS secrets engine"
vault secrets enable -path=aws aws || true

echo "==> Configuring AWS credentials for Vault"
vault write aws/config/root \
  access_key="$VAULT_AWS_ACCESS_KEY" \
  secret_key="$VAULT_AWS_SECRET_KEY" \
  region=ap-south-1

echo "==> Creating role with 24h TTL (auto-rotates every 24 hours)"
vault write aws/roles/eks-deployment \
  credential_type=iam_user \
  policy_arns=arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser \
  default_ttl=24h \
  max_ttl=24h

echo "==> Testing dynamic credential generation"
vault read aws/creds/eks-deployment

echo "==> Creating policy for app team"
vault policy write eks-deployment - << 'POLICY'
path "aws/creds/eks-deployment" {
  capabilities = ["read"]
}
path "secret/data/app/*" {
  capabilities = ["read"]
}
POLICY

echo "==> Done. Apps can now request short-lived AWS credentials from Vault."
