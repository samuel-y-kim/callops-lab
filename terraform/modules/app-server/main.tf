# Toolkit module: the CallOps API on one EC2 instance, hardened the way the lab's terraform/aws stack is:
# no SSH (SSM role only), IMDSv2, encrypted root disk, app port open to the admin CIDRs only.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "admin_cidrs" {
  description = "Who may reach the app port (admin /32s or the customer's office ranges)"
  type        = list(string)
}

variable "app_port" {
  type    = number
  default = 8000
}

variable "repo_url" {
  type = string
}

variable "app_ref" {
  description = "Git ref (tag or commit) of the app to deploy; pin a release tag in staging and prod"
  type        = string
  default     = "main"
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "app" {
  name        = "${var.name}-app"
  description = "App port from admin CIDRs only; HTTPS/HTTP out"
  vpc_id      = var.vpc_id

  ingress {
    description = "App from admin CIDRs"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = var.admin_cidrs
  }

  egress {
    description = "HTTPS out: git, image pulls, SSM"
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

resource "aws_iam_role" "ec2" {
  name = "${var.name}-ec2"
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
  name = "${var.name}-ec2"
  role = aws_iam_role.ec2.name
}

resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.app.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  monitoring             = true
  ebs_optimized          = true

  user_data                   = <<-EOT
    #!/bin/bash
    set -euo pipefail
    dnf install -y git docker
    systemctl enable --now docker
    git clone ${var.repo_url} /opt/callops
    cd /opt/callops && git checkout ${var.app_ref}
    docker build -t callops-api --build-arg APP_VERSION=${var.app_ref} app
    docker run -d --restart unless-stopped --name callops -p ${var.app_port}:8000 callops-api
  EOT
  user_data_replace_on_change = true

  root_block_device {
    encrypted = true
  }

  metadata_options {
    http_tokens = "required"
  }

  lifecycle {
    ignore_changes = [ami] # AMI updates go through a MOP, not a surprise replace
  }

  tags = { Name = "${var.name}-app" }
}

output "instance_id" {
  value = aws_instance.app.id
}

output "public_ip" {
  value = aws_instance.app.public_ip
}

output "app_url" {
  value = "http://${aws_instance.app.public_ip}:${var.app_port}/health"
}
