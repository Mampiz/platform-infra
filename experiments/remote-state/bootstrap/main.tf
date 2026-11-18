# Creates the bucket that will hold the Terraform state of everything else.
# This config itself uses local state: a bucket cannot store the state that creates it.
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region            = "us-east-1"
  s3_use_path_style = true
}

resource "aws_s3_bucket" "state" {
  bucket = "platform-infra-tfstate-spike"

  # Losing this bucket loses the record of everything Terraform manages.
  lifecycle {
    prevent_destroy = true
  }
}

# Versioning keeps every previous state, so a bad write can be rolled back.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}
