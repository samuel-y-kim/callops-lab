# Phase 5: AWS infrastructure.
# VPC -> public subnet -> internet gateway -> route table -> security group -> EC2.
# The EC2 instance clones your GitHub repo, builds the Docker image and runs it.
# Access for admins is through SSM Session Manager (IAM role), so no SSH port is opened.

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
    tags = {
      Project   = "callops-lab"
      ManagedBy = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  #checkov:skip=CKV_AWS_394:R16 only names[0] and names[1] are used, new zones sort after them
  state = "available"
}

# Latest Amazon Linux 2023 image, looked up from AWS's public SSM parameter.
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ---------- Networking ----------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "callops-vpc" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "callops-igw" }
}

resource "aws_subnet" "public" {
  #checkov:skip=CKV_AWS_130:R5 public subnet by design for the lab, SGs restrict access
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1) # e.g. 10.20.1.0/24
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "callops-public" }
}

# Private subnet: nothing runs here yet. It's where a database or internal
# services would go. (No NAT gateway, because NAT costs ~$32/month.)
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 2) # e.g. 10.20.2.0/24
  availability_zone = data.aws_availability_zones.available.names[0]
  tags              = { Name = "callops-private" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "callops-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ---------- Security ----------
resource "aws_security_group" "app" {
  name        = "callops-app"
  description = "Allow the app port only from my IP"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "App from my IP"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  egress {
    description = "HTTPS out: git clone, image pulls, SSM, Azure OpenAI"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP out: OS package mirrors"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- IAM: let the instance use SSM Session Manager (no SSH keys) ----------
resource "aws_iam_role" "ec2" {
  name = "callops-ec2-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2" {
  name = "callops-ec2-profile"
  role = aws_iam_role.ec2.name
}

# ---------- Compute ----------
resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.app.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  monitoring             = true # detailed (1-minute) CloudWatch metrics
  ebs_optimized          = true

  user_data = templatefile("${path.module}/user_data.sh.tpl", {
    repo_url = var.github_repo_url
  })
  user_data_replace_on_change = true

  root_block_device {
    encrypted = true # EBS encryption at rest (AWS-managed key)
  }

  metadata_options {
    http_tokens = "required" # IMDSv2 only - a common security best practice
  }

  # A new AL2023 release must not silently replace the server; AMI updates go through a MOP.
  lifecycle {
    ignore_changes = [ami]
  }

  tags = { Name = "callops-app" }
}
