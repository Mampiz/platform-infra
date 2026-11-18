terraform {
  backend "s3" {
    bucket         = "platform-infra-tfstate-spike"
    key            = "spike/terraform.tfstate"
    region         = "us-east-1"
    use_lockfile   = true
    use_path_style = true

    # Emulator only: it has no real STS or account ID to validate against.
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
  }
}
