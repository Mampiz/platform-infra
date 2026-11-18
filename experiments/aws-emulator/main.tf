# The endpoint, credentials and CA come from the AWS_* variables in env.sh,
# so this file looks the same as it would against real AWS.
provider "aws" {
  region = var.region

  # The emulator only accepts the bucket name in the path, not the host.
  s3_use_path_style = true
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "platform-infra-spike" }
}

# Public by design: this is the subnet that gets a route to the internet gateway.
#trivy:ignore:AVD-AWS-0164
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1)
  map_public_ip_on_launch = true

  tags = { Name = "spike-public" }
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.main.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, 2)

  tags = { Name = "spike-private" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

# SSE-S3 is the default; a customer managed KMS key is not worth it in a spike.
#trivy:ignore:AVD-AWS-0132
resource "aws_s3_bucket" "state" {
  bucket = "platform-infra-spike-state"
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
