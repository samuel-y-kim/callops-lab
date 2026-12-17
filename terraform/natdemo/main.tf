# C5: private subnet + NAT design, proven with traffic. Built on the lab VPC from terraform/aws:
#   callops-private (10.20.2.0/24) gets its own route table, 0.0.0.0/0 -> NAT gateway in callops-public;
#   a test instance there has no public IP and no inbound rule, is reached through SSM only, and its
#   outbound HTTPS leaves through the NAT's Elastic IP. scripts/c5_nat_test.sh applies, tests, exports
#   the route tables and destroys this stack again (a NAT gateway costs ~$32/month if left running).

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
    tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "3-nat-demo" }
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

data "aws_vpc" "main" {
  tags = { Name = "callops-vpc" }
}

data "aws_subnet" "public" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "callops-public" }
}

data "aws_subnet" "private" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "callops-private" }
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_eip" "nat" {
  #checkov:skip=CKV2_AWS_19:R21 the EIP belongs to the NAT gateway, not to an instance
  domain = "vpc"
  tags   = { Name = "callops-nat-eip" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = data.aws_subnet.public.id
  tags          = { Name = "callops-nat" }
}

resource "aws_route_table" "private" {
  vpc_id = data.aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }
  tags = { Name = "callops-private-rt" }
}

resource "aws_route_table_association" "private" {
  subnet_id      = data.aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

resource "aws_security_group" "private" {
  name        = "callops-private-test"
  description = "Private test host: no inbound, HTTPS out only (SSM + egress check)"
  vpc_id      = data.aws_vpc.main.id

  egress {
    description = "HTTPS out through the NAT gateway"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "private" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t3.micro"
  subnet_id                   = data.aws_subnet.private.id
  associate_public_ip_address = false
  vpc_security_group_ids      = [aws_security_group.private.id]
  iam_instance_profile        = "callops-ec2-profile" # SSM role from terraform/aws
  monitoring                  = true
  ebs_optimized               = true

  root_block_device {
    encrypted = true
  }

  metadata_options {
    http_tokens = "required"
  }

  depends_on = [aws_route_table_association.private] # SSM agent must reach out on first boot
  tags       = { Name = "callops-private-test" }
}

output "nat_public_ip" {
  value = aws_eip.nat.public_ip
}

output "instance_id" {
  value = aws_instance.private.id
}

output "private_ip" {
  value = aws_instance.private.private_ip
}

output "private_rt_id" {
  value = aws_route_table.private.id
}
