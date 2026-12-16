variable "location" {
  type    = string
  default = "eastus"
}

variable "pve_size" {
  description = "Needs nested virtualization (Ev5/Ebdsv5/Dv5). E8bds_v5 = 8 vCPU, 64 GB, fits the EBDSv5 quota of 10."
  type        = string
  default     = "Standard_E8bds_v5"
}

variable "debian_offer" {
  type    = string
  default = "debian-13"
}

variable "debian_sku" {
  type    = string
  default = "13-gen2"
}

variable "ssh_public_key" {
  type = string
}

# Declared so the shared tfvars file can be passed without warnings.
variable "my_ip_cidr" {
  type    = string
  default = ""
}
variable "github_repo_url" {
  type    = string
  default = ""
}
variable "vm_size" {
  type    = string
  default = ""
}
