variable "location" {
  type    = string
  default = "eastus"
}

# If apply says the model/version is unavailable, list what your region offers:
#   az cognitiveservices model list -l eastus --query "[?model.format=='OpenAI'].[model.name,model.version]" -o table
variable "model_name" {
  type    = string
  default = "gpt-4o-mini"
}

variable "model_version" {
  type    = string
  default = "2024-07-18"
}

variable "azure_location" {
  description = "Region the azure/ stack was deployed to (read from azure/chosen.auto.tfvars by run.sh)"
  type        = string
}
