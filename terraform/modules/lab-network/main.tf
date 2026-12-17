# Shared module (A1): looks up the lab VPC and its subnets built by terraform/aws, by their Name tags,
# so add-on stacks (migration, natdemo, ...) attach to the same network without copying data blocks.
# Read-only: it creates nothing.

variable "vpc_name" {
  description = "Name tag of the lab VPC"
  type        = string
  default     = "callops-vpc"
}

variable "public_subnet_name" {
  type    = string
  default = "callops-public"
}

variable "private_subnet_name" {
  type    = string
  default = "callops-private"
}

data "aws_vpc" "this" {
  tags = { Name = var.vpc_name }
}

data "aws_subnet" "public" {
  vpc_id = data.aws_vpc.this.id
  tags   = { Name = var.public_subnet_name }
}

data "aws_subnet" "private" {
  vpc_id = data.aws_vpc.this.id
  tags   = { Name = var.private_subnet_name }
}

output "vpc_id" {
  value = data.aws_vpc.this.id
}

output "vpc_cidr" {
  value = data.aws_vpc.this.cidr_block
}

output "public_subnet_id" {
  value = data.aws_subnet.public.id
}

output "private_subnet_id" {
  value = data.aws_subnet.private.id
}
