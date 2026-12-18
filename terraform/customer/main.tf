# Toolkit stack: deploy one customer environment from a tfvars file.
#   A new customer = a new folder toolkit/customers/<name>/ with dev/staging/prod tfvars + backend files.
#   State: one S3 key per customer + environment (customers/<name>/<env>.tfstate), locked with use_lockfile.
#   Runbook: docs/toolkit/new-customer.md · scaffold: scripts/new_customer.sh · CI: .github/workflows/deploy.yml

terraform {
  required_version = ">= 1.10"
  # Partial backend: bucket/key come from toolkit/customers/<name>/backend-<env>.hcl at init time.
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "customer" {
  description = "Short customer id, lowercase letters/digits/dashes"
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,20}$", var.customer))
    error_message = "customer must be 2-21 chars: lowercase letters, digits, dashes."
  }
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging or prod."
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "vpc_cidr" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "admin_cidrs" {
  type = list(string)
}

variable "repo_url" {
  type    = string
  default = "https://github.com/samuel-y-kim/callops-lab.git"
}

variable "app_ref" {
  type    = string
  default = "main"
}

locals {
  name = "${var.customer}-${var.environment}"
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = "callops-toolkit"
      Customer    = var.customer
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

module "network" {
  source = "../modules/customer-vpc"
  name   = local.name
  cidr   = var.vpc_cidr
  region = var.region
}

module "app" {
  source        = "../modules/app-server"
  name          = local.name
  vpc_id        = module.network.vpc_id
  subnet_id     = module.network.public_subnet_ids[0]
  instance_type = var.instance_type
  admin_cidrs   = var.admin_cidrs
  repo_url      = var.repo_url
  app_ref       = var.app_ref
}

output "app_url" {
  value = module.app.app_url
}

output "instance_id" {
  value = module.app.instance_id
}

output "vpc_id" {
  value = module.network.vpc_id
}
