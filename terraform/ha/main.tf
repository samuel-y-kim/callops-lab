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
  #checkov:skip=CKV_AWS_394:R16 only names[0] and names[1] are used, new zones sort after them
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
  #checkov:skip=CKV_AWS_130:R5 public subnet by design for the lab, SGs restrict access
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
# Phase 4 hardening: no "all ports to anywhere" egress (Checkov CKV_AWS_382).
# The ALB group uses separate rule resources so ALB -> app and app <- ALB can reference each other
# without a dependency cycle.
resource "aws_security_group" "alb" {
  name        = "callops-alb"
  description = "HTTP to the load balancer from admin IP only"
  vpc_id      = data.aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from admin IP"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = var.my_ip_cidr
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To app instances on the app port only"
  ip_protocol                  = "tcp"
  from_port                    = 8000
  to_port                      = 8000
  referenced_security_group_id = aws_security_group.ha_app.id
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

  # Only web ports out: package installs, git clone, image build, SSM agent.
  # (Amazon DNS, NTP and instance metadata are not filtered by security groups.)
  egress {
    description = "HTTPS out"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "HTTP out (package mirrors)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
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

  user_data = var.blue_ref == "" ? base64encode(templatefile("${path.module}/../aws/user_data.sh.tpl", {
    repo_url = var.github_repo_url
    })) : base64encode(templatefile("${path.module}/user_data_ref.sh.tpl", {
    repo_url = var.github_repo_url, ref = var.blue_ref, color = "blue"
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "callops-ha-app", Project = "callops-lab", ManagedBy = "terraform" } # ASG launches skip default_tags
  }
}

# ---------- Load balancer ----------
resource "aws_lb" "app" {
  #checkov:skip=CKV2_AWS_20:R3 depends on R1
  #checkov:skip=CKV2_AWS_76:R17 KnownBadInputs rule group (Log4j) is attached, Checkov graph does not resolve it
  name                       = "callops-alb"
  load_balancer_type         = "application"
  internal                   = false
  security_groups            = [aws_security_group.alb.id]
  subnets                    = [data.aws_subnet.public_a.id, aws_subnet.public_b.id]
  drop_invalid_header_fields = true                    # CKV_AWS_131
  enable_deletion_protection = var.deletion_protection # CKV_AWS_150 (run.sh turns it off for lab teardown)

  access_logs { # CKV_AWS_91
    bucket  = aws_s3_bucket.alb_logs.id
    prefix  = "alb"
    enabled = true
  }

  depends_on = [aws_s3_bucket_policy.alb_logs]
}

resource "aws_lb_target_group" "app" {
  #checkov:skip=CKV_AWS_378:R4 ALB to instance hop stays inside the VPC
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
  #checkov:skip=CKV_AWS_2:R1 no domain so no public certificate
  #checkov:skip=CKV_AWS_103:R2 depends on R1
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.app.arn
        weight = 100
      }
      target_group {
        arn    = aws_lb_target_group.green.arn
        weight = 0
      }
    }
  }

  lifecycle {
    ignore_changes = [default_action] # M4: weights are shifted by scripts/bluegreen_cutover.sh during the window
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
    id = aws_launch_template.app.id
    # a concrete version (not "$Latest") so a launch template change also changes the ASG, which is
    # what makes Terraform start the instance refresh below
    version = aws_launch_template.app.latest_version
  }

  instance_refresh {
    strategy = "Rolling"
    # M2 hardware refresh: launch-before-terminate (capacity never drops below 2) and wait out the
    # ~5 min user_data build before an instance counts as healthy, so a refresh drops no requests
    preferences {
      min_healthy_percentage = 100
      max_healthy_percentage = 200
      instance_warmup        = 420
    }
  }

  tag {
    key                 = "Name"
    value               = "callops-ha-app"
    propagate_at_launch = true
  }
  tag {
    key                 = "Project"
    value               = "callops-lab"
    propagate_at_launch = true
  }
  tag {
    key                 = "ManagedBy"
    value               = "terraform"
    propagate_at_launch = true
  }
}

# ---------- Phase 4: ALB access logs ----------
data "aws_caller_identity" "me" {}
data "aws_elb_service_account" "main" {}

resource "aws_s3_bucket" "alb_logs" {
  #checkov:skip=CKV_AWS_18:R14 this is the log bucket, logging it needs another bucket
  #checkov:skip=CKV_AWS_144:R14 lab logs, 30-day lifecycle, no cross-region copy needed
  #checkov:skip=CKV_AWS_145:R14 ALB access logs only support SSE-S3, not KMS
  #checkov:skip=CKV2_AWS_62:R14 no consumer for object events
  bucket        = "callops-alb-logs-${data.aws_caller_identity.me.account_id}"
  force_destroy = true # lab teardown
}

resource "aws_s3_bucket_public_access_block" "alb_logs" {
  bucket                  = aws_s3_bucket.alb_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "alb_logs" {
  bucket = aws_s3_bucket.alb_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # ALB log delivery supports SSE-S3 only
    }
  }
}

resource "aws_s3_bucket_versioning" "alb_logs" {
  bucket = aws_s3_bucket.alb_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "alb_logs" {
  bucket = aws_s3_bucket.alb_logs.id
  rule {
    id     = "expire-30d"
    status = "Enabled"
    filter {}
    expiration {
      days = 30
    }
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

data "aws_iam_policy_document" "alb_logs" {
  statement {
    sid       = "ElbLogDelivery"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.alb_logs.arn}/alb/AWSLogs/${data.aws_caller_identity.me.account_id}/*"]
    principals {
      type        = "AWS"
      identifiers = [data.aws_elb_service_account.main.arn]
    }
  }
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.alb_logs.arn, "${aws_s3_bucket.alb_logs.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "alb_logs" {
  bucket     = aws_s3_bucket.alb_logs.id
  policy     = data.aws_iam_policy_document.alb_logs.json
  depends_on = [aws_s3_bucket_public_access_block.alb_logs]
}

# ---------- Phase 4: WAF in front of the ALB (CKV2_AWS_28) ----------
resource "aws_wafv2_web_acl" "alb" {
  name  = "callops-alb-waf"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  rule {
    name     = "aws-common"
    priority = 1
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesCommonRuleSet"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "aws-common"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-known-bad-inputs" # includes Log4j (CKV_AWS_192)
    priority = 2
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "aws-known-bad-inputs"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "callops-alb-waf"
    sampled_requests_enabled   = true
  }
}

resource "aws_wafv2_web_acl_association" "alb" {
  resource_arn = aws_lb.app.arn
  web_acl_arn  = aws_wafv2_web_acl.alb.arn
}

resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-callops" # WAF requires the aws-waf-logs- prefix
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logs.arn
}

resource "aws_wafv2_web_acl_logging_configuration" "alb" {
  resource_arn            = aws_wafv2_web_acl.alb.arn
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]
}

# CMK for CloudWatch Logs (CKV_AWS_158): the logs service may use it only for this account's log groups.
data "aws_caller_identity" "logs" {}

resource "aws_kms_key" "logs" {
  description             = "callops CloudWatch Logs CMK"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdmin"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.logs.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "CloudWatchLogs"
        Effect    = "Allow"
        Principal = { Service = "logs.${var.region}.amazonaws.com" }
        Action    = ["kms:Encrypt*", "kms:Decrypt*", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
        Resource  = "*"
        Condition = {
          ArnLike = { "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.region}:${data.aws_caller_identity.logs.account_id}:log-group:*" }
        }
      }
    ]
  })
}
