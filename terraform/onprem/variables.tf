variable "location" {
  type    = string
  default = "eastus"
}

variable "host_size" {
  description = "Must support nested virtualization (Dv4/Dv5/Ev4/Ev5)."
  type        = string
  default     = "Standard_D8_v4"
}

variable "my_ip_cidr" {
  description = "Admin IP allowed to RDP"
  type        = string
}

# Declared so the shared tfvars file can be passed without warnings.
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
