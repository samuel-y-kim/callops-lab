variable "location" {
  type    = string
  default = "eastus"
}

variable "vnet_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "vm_size" {
  description = "Standard_B1s is free for 12 months on a new Azure account"
  type        = string
  default     = "Standard_B1s"
}

variable "my_ip_cidr" {
  type = string
}

variable "github_repo_url" {
  type = string
}

variable "ssh_public_key" {
  description = "Contents of your ~/.ssh/id_ed25519.pub (Azure Linux VMs require a key)"
  type        = string
}
