# ---------- Phase 8 (M4): blue/green cutover behind the ALB ----------
# Blue = the existing ASG/target group. Green = a second ASG on its own target group, built from green_ref.
# The listener forwards by weight; scripts/bluegreen_cutover.sh shifts weight with modify-listener
# (MOP-002), so Terraform ignores later weight changes on the listener.

variable "blue_ref" {
  description = "Git ref the blue ASG builds (empty = default branch HEAD)"
  type        = string
  default     = ""
}

variable "green_ref" {
  description = "Git ref the green ASG builds. Empty = no green ASG (normal HA mode)"
  type        = string
  default     = ""
}

locals {
  green_on = var.green_ref != ""
}

resource "aws_launch_template" "green" {
  count                  = local.green_on ? 1 : 0
  name_prefix            = "callops-green-"
  image_id               = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.ha_app.id]

  iam_instance_profile {
    name = "callops-ec2-profile"
  }

  metadata_options {
    http_tokens = "required"
  }

  user_data = base64encode(templatefile("${path.module}/user_data_ref.sh.tpl", {
    repo_url = var.github_repo_url, ref = var.green_ref, color = "green"
  }))

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "callops-green-app", Color = "green", Project = "callops-lab", ManagedBy = "terraform" }
  }
}

resource "aws_lb_target_group" "green" {
  #checkov:skip=CKV_AWS_378:R4 ALB to instance hop stays inside the VPC
  name                 = "callops-tg-green"
  port                 = 8000
  protocol             = "HTTP"
  vpc_id               = data.aws_vpc.main.id
  deregistration_delay = 30

  health_check {
    path                = "/health"
    interval            = 5
    timeout             = 2
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

resource "aws_autoscaling_group" "green" {
  count                     = local.green_on ? 1 : 0
  name                      = "callops-asg-green"
  min_size                  = 2
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = [data.aws_subnet.public_a.id, aws_subnet.public_b.id]
  target_group_arns         = [aws_lb_target_group.green.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.green[0].id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "callops-green-app"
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

output "tg_blue_arn" {
  value = aws_lb_target_group.app.arn
}
output "tg_green_arn" {
  value = aws_lb_target_group.green.arn
}
output "listener_arn" {
  value = aws_lb_listener.http.arn
}
output "asg_green_name" {
  value = local.green_on ? aws_autoscaling_group.green[0].name : ""
}
