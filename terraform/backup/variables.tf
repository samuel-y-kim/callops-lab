variable "region" {
  type    = string
  default = "us-east-1"
}

variable "location" {
  type    = string
  default = "eastus"
}

# Declared so the shared tfvars files load without "undeclared variable" warnings.
variable "my_ip_cidr" {
  type    = string
  default = ""
}

variable "github_repo_url" {
  type    = string
  default = ""
}

variable "instance_type" {
  type    = string
  default = ""
}

variable "vm_size" {
  type    = string
  default = ""
}

variable "ssh_public_key" {
  type    = string
  default = ""
}
