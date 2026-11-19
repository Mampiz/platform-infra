# Bucket, region and any emulator-only flags are not written here. They come from
# a partial configuration file passed at init time:
#   terraform init -backend-config=../../emulator/backend.hcl
# so this file stays correct for a real AWS account.
terraform {
  backend "s3" {
    key          = "dev/terraform.tfstate"
    use_lockfile = true
    encrypt      = true
  }
}
