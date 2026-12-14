output "app_url" {
  description = "Open this in your browser about 3 minutes after apply"
  value       = "http://${aws_instance.app.public_ip}:8000/health"
}

output "instance_id" {
  description = "Use with: aws ssm start-session --target <id>"
  value       = aws_instance.app.id
}

output "vpc_id" {
  value = aws_vpc.main.id
}
