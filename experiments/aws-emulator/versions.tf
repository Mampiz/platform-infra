terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # 6.x hangs creating S3 buckets against the emulator; stay on 5.x here.
      version = "~> 5.0"
    }
  }
}
