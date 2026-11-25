# Source this file to point Terraform at a local AWS Emulator on port 9297.
# It also unsets real credentials so nothing can reach a real AWS account.
#   EMULATOR_TELEMETRY=off aws-emulator      (in another terminal)
#   source infra/emulator/env.sh
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_PROFILE
export AWS_ENDPOINT_URL=https://127.0.0.1:9297
export AWS_SHARED_CREDENTIALS_FILE=~/.aws/emulator/9297/emulator_credentials
export AWS_CONFIG_FILE=~/.aws/emulator/9297/config
export AWS_CA_BUNDLE=~/.aws/emulator/9297/ca.pem
export AWS_EC2_METADATA_DISABLED=true
export AWS_REGION=us-east-1

# Terraform variables for the emulator.
export TF_VAR_region=us-east-1
export TF_VAR_s3_use_path_style=true
export TF_VAR_state_bucket_name=platform-infra-tfstate-local
# The emulator has no budgets service, and the address is a placeholder.
export TF_VAR_enable_budget=false
export TF_VAR_alert_email=nobody@example.com
# A documentation range (RFC 5737), not a real address.
export TF_VAR_eks_public_access_cidrs='["203.0.113.0/24"]'
