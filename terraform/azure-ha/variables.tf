# location and vm_size come from ../azure/chosen.auto.tfvars;
# github_repo_url and ssh_public_key from ../azure/terraform.tfvars (run.sh passes both with -var-file)
variable "location" {
  type = string
}

variable "vm_size" {
  type = string
}

variable "github_repo_url" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

# Present in ../azure/terraform.tfvars; declared so the shared var file loads cleanly
variable "my_ip_cidr" {
  type = string
}
