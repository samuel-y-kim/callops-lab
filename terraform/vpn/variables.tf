variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "azure_location" {
  description = "Region the azure/ stack was deployed to (read from azure/chosen.auto.tfvars by run.sh)"
  type        = string
}
