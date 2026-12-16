variable "region" {
  type    = string
  default = "us-east-1"
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "create_config_slr" {
  description = "Create the AWS Config service-linked role (set false if it already exists in the account)."
  type        = bool
  default     = true
}

variable "config_resource_types" {
  type = list(string)
  default = [
    "AWS::EC2::Instance", "AWS::EC2::Volume", "AWS::EC2::SecurityGroup", "AWS::EC2::VPC",
    "AWS::S3::Bucket", "AWS::IAM::Role", "AWS::Backup::BackupPlan", "AWS::Backup::BackupVault",
  ]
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

variable "openai_account" {
  description = "Azure OpenAI account name from the ai stack"
  type        = string
  default     = "callops-openai-g23w3u"
}
