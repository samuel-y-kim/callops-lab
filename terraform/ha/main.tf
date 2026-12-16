# Phase 3a: high availability on AWS.
# Application Load Balancer across 2 availability zones -> Auto Scaling Group (min 2).
# Reuses the VPC, route table and SSM instance profile from ../aws (looked up by name/tag),
# so this stack can be built and destroyed on its own.
# Covers requirements H1 (HA) and N6 (load balancing) in docs/requirements-matrix.md.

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
      Phase     = "3-ha"
    }
  }
}

# ---------- Existing network from ../aws ----------
data "aws_vpc" "main" {
  tags = { Name = "callops-vpc" }
}

data "aws_subnet" "public_a" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "callops-public" }
}

data "aws_route_table" "public" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "callops-public-rt" }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  # Second AZ = the first available AZ that is not the one public_a is in
  az_b = [for az in data.aws_availability_zones.available.names : az if az != data.aws_subnet.public_a.availability_zone][0]
}

# ---------- Second public subnet in another AZ ----------
resource "aws_subnet" "public_b" {
  vpc_id                  = data.aws_vpc.main.id
  cidr_block              = cidrsubnet(data.aws_vpc.main.cidr_block, 8, 3) # 10.20.3.0/24
  availability_zone       = local.az_b
  map_public_ip_on_launch = true
  tags                    = { Name = "callops-public-b" }
}

resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = data.aws_route_table.public.id
}

# ---------- Security groups ----------
# Internet -> ALB: HTTP only from the admin IP
resource "aws_security_group" "alb" {
  name        = "callops-alb"
  description = "HTTP to the load balancer from admin IP only"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    description = "HTTP from admin IP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.my_ip_cidr]
  }

  egress {
    description = "To app instances"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ALB -> instances: app port only from the ALB's security group (no direct internet access)
resource "aws_security_group" "ha_app" {
  name        = "callops-ha-app"
  description = "App port only from the load balancer"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    description     = "App from ALB"
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Outbound for package installs and git clone"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- Launch template (same hardening as the single instance) ----------
resource "aws_launch_template" "app" {
  name_prefix            = "callops-ha-"
  image_id               = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.ha_app.id]

  iam_instance_profile {
    name = "callops-ec2-profile" # SSM access, created by ../aws
  }

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  user_data = base64encode(templatefile("${path.module}/../aws/user_data.sh.tpl", {
    repo_url = var.github_repo_url
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "callops-ha-app" }
  }
}

# ---------- Load balancer ----------
resource "aws_lb" "app" {
  name               = "callops-alb"
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.alb.id]
  subnets            = [data.aws_subnet.public_a.id, aws_subnet.public_b.id]
}

resource "aws_lb_target_group" "app" {
  name                 = "callops-tg"
  port                 = 8000
  protocol             = "HTTP"
  vpc_id               = data.aws_vpc.main.id
  deregistration_delay = 30

  health_check {
    path                = "/health"
    interval            = 5 # fast failure detection: ~10s to mark a dead instance unhealthy
    timeout             = 2
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

# ---------- Auto Scaling Group: 2 instances spread over 2 AZs ----------
resource "aws_autoscaling_group" "app" {
  name                      = "callops-asg"
  min_size                  = 2
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = [data.aws_subnet.public_a.id, aws_subnet.public_b.id]
  target_group_arns         = [aws_lb_target_group.app.arn]
  health_check_type         = "ELB" # replace instances the load balancer marks unhealthy
  health_check_grace_period = 300   # time for user_data to build the container

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "callops-ha-app"
    propagate_at_launch = true
  }
}
