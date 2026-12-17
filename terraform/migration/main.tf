# Phase 8 (M3): cloud migration landing zone for the DC VM (m1-app, Debian 13, on Proxmox).
# AWS VM Import needs an S3 bucket for the disk image and the "vmimport" service role; the imported
# instance gets a security group that opens only the app port to the admin IP. The Azure half
# (managed-disk upload) needs nothing new beyond the existing RG and subnet. scripts/m3_migrate.sh
# drives both and tears the test machines down; destroy this stack afterwards.

terraform {
  required_version = ">= 1.5"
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
    tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "8-migration" }
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "my_ip_cidr" {
  type = string
}

data "aws_caller_identity" "me" {}

data "aws_vpc" "main" {
  tags = { Name = "callops-vpc" }
}

data "aws_subnet" "public_a" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "callops-public" }
}

# ---------- staging bucket for the disk image ----------
resource "aws_s3_bucket" "import" {
  #checkov:skip=CKV_AWS_18:R20 short-lived import staging, images expire after 7 days
  #checkov:skip=CKV_AWS_144:R20 short-lived import staging, no cross-region copy needed
  #checkov:skip=CKV_AWS_145:R20 SSE-S3 with TLS-only policy; VM Import would also need the KMS key grant
  #checkov:skip=CKV2_AWS_62:R20 no consumer for object events
  bucket        = "callops-vmimport-${data.aws_caller_identity.me.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "import" {
  bucket                  = aws_s3_bucket.import.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "import" {
  bucket = aws_s3_bucket.import.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "import" {
  bucket = aws_s3_bucket.import.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "import" {
  bucket = aws_s3_bucket.import.id
  rule {
    id     = "expire-7d"
    status = "Enabled"
    filter {}
    expiration {
      days = 7
    }
    noncurrent_version_expiration {
      noncurrent_days = 1
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

resource "aws_s3_bucket_policy" "import" {
  bucket = aws_s3_bucket.import.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.import.arn, "${aws_s3_bucket.import.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}

# ---------- VM Import service role (name "vmimport" is required by the service) ----------
resource "aws_iam_role" "vmimport" {
  name = "vmimport"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "vmie.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = { StringEquals = { "sts:Externalid" = "vmimport" } }
    }]
  })
}

resource "aws_iam_role_policy" "vmimport" {
  #checkov:skip=CKV_AWS_290:R20 AWS-documented vmimport policy: snapshot/image actions take no resource scoping at import time
  #checkov:skip=CKV_AWS_355:R20 AWS-documented vmimport policy: ec2:Describe* has no resource-level permissions
  #checkov:skip=CKV_AWS_289:R20 AWS-documented vmimport policy: ModifySnapshotAttribute on the snapshots it creates
  name = "vmimport"
  role = aws_iam_role.vmimport.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetBucketLocation", "s3:GetObject", "s3:ListBucket"]
        Resource = [aws_s3_bucket.import.arn, "${aws_s3_bucket.import.arn}/*"]
      },
      {
        Effect   = "Allow"
        Action   = ["ec2:ModifySnapshotAttribute", "ec2:CopySnapshot", "ec2:RegisterImage", "ec2:Describe*"]
        Resource = "*"
      }
    ]
  })
}

# ---------- landing security group: app port from the admin IP only ----------
resource "aws_security_group" "migrated" {
  #checkov:skip=CKV2_AWS_5:R20 attached by scripts/m3_migrate.sh to the instance launched from the imported AMI
  name        = "callops-migrated"
  description = "Migrated DC VM: app port 8080 from admin IP only"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    description = "App check from admin IP"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  egress {
    description = "HTTPS out (package mirrors)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

output "bucket" {
  value = aws_s3_bucket.import.bucket
}

output "sg_id" {
  value = aws_security_group.migrated.id
}

output "subnet_id" {
  value = data.aws_subnet.public_a.id
}
