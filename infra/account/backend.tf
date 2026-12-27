# Same bucket as the environments, another key. See infra/envs/dev/backend.tf.
terraform {
  backend "s3" {
    key          = "account/terraform.tfstate"
    use_lockfile = true
    encrypt      = true
  }
}
