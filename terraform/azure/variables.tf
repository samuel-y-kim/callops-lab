variable "location" {
  type    = string
  default = "eastus2"
}

variable "vnet_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

variable "vm_size" {
  description = "Standard_B2ats_v2: low-cost burstable size (B1s hit capacity limits in eastus and eastus2)"
  type        = string
  default     = "Standard_B2ats_v2"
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
