variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "instance_type" {
  description = "EC2 size (t3.micro is free-tier eligible)"
  type        = string
  default     = "t3.micro"
}

variable "my_ip_cidr" {
  description = "Your public IP as a /32, e.g. 203.0.113.10/32 (find it with: curl ifconfig.me)"
  type        = string
}

variable "github_repo_url" {
  description = "Public HTTPS URL of your callops-lab GitHub repo"
  type        = string
}
