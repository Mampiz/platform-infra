# See infra/envs/dev/backend.tf for where the bucket comes from.
terraform {
  backend "s3" {
    key          = "dev-argocd/terraform.tfstate"
    use_lockfile = true
    encrypt      = true
  }
}
