output "alb_url" {
  description = "Load balancer health URL (ready ~4 minutes after apply)"
  value       = "http://${aws_lb.app.dns_name}/health"
}

output "alb_dns" {
  value = aws_lb.app.dns_name
}

output "asg_name" {
  value = aws_autoscaling_group.app.name
}

output "azs" {
  value = [data.aws_subnet.public_a.availability_zone, local.az_b]
}
