# A1: remote Terraform state. One S3 bucket holds the state of stacks that opt in with a
# backend "s3" block (key = <stack>/terraform.tfstate, use_lockfile = true for locking).
# This stack itself keeps local state (it creates the bucket the others use).
# First user: terraform/natdemo. The long-lived stacks move over in the M5 rebuild window
# (`terraform init -migrate-state`), so no live state is moved outside a change window.

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "9-state" }
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

data "aws_caller_identity" "me" {}

resource "aws_s3_bucket" "state" {
  #checkov:skip=CKV_AWS_18:R22 access logging for a single-admin state bucket adds a second bucket and no reader
  #checkov:skip=CKV_AWS_144:R22 cross-region replication not needed for a lab; versioning keeps every state revision
  #checkov:skip=CKV_AWS_145:R22 SSE-S3 + TLS-only + no public access; KMS adds key cost and grants for no lab benefit
  #checkov:skip=CKV2_AWS_62:R22 no consumer for object events
  bucket = "callops-tfstate-${data.aws_caller_identity.me.account_id}"

  lifecycle {
    prevent_destroy = true # losing state orphans every resource it tracks
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    id     = "old-state-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}

output "bucket" {
  value = aws_s3_bucket.state.bucket
}
