variable "region" {
  type    = string
  default = "us-east-1"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

# Both come from ../aws/terraform.tfvars (run.sh passes it with -var-file)
variable "my_ip_cidr" {
  type = string
}

variable "github_repo_url" {
  type = string
}

# Phase 4: on by default (production setting). run.sh passes false for lab build/teardown.
variable "deletion_protection" {
  type    = bool
  default = true
}
