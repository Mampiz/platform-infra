bucket         = "platform-infra-tfstate-local"
region         = "us-east-1"
use_path_style = true

# The emulator has no real STS or account ID to validate against.
skip_credentials_validation = true
skip_requesting_account_id  = true
skip_metadata_api_check     = true
