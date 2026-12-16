variable "region" {
  type    = string
  default = "us-east-1"
}

variable "location" {
  type    = string
  default = "eastus"
}

# IPv4 ranges of the AzureTrafficManager service tag (written by scripts/tm_probe_cidrs.sh).
variable "tm_probe_cidrs" {
  type = list(string)
  validation {
    condition     = length(var.tm_probe_cidrs) > 0 && length(var.tm_probe_cidrs) <= 212
    error_message = "Need 1-212 IPv4 CIDRs: 4 security groups x 53 rules (one interface takes 5 SGs incl. the app SG)."
  }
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

variable "ssh_public_key" {
  type    = string
  default = ""
}

variable "vm_size" {
  type    = string
  default = ""
}

variable "instance_type" {
  type    = string
  default = ""
}
