# Phase 8: Azure OpenAI for AI call summaries.
# New subscriptions may get "quota" or "not available" errors - that is an account limit, not a code bug.
# The app keeps working without it (rule-based fallback + AIFallbackActive alert).

terraform {
  required_version = ">= 1.5"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.azure_location}"
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_cognitive_account" "openai" {
  name                  = "callops-openai-${random_string.suffix.result}"
  location              = var.location
  resource_group_name   = data.azurerm_resource_group.main.name
  kind                  = "OpenAI"
  sku_name              = "S0"
  custom_subdomain_name = "callops-openai-${random_string.suffix.result}"

  tags = {
    Project   = "callops-lab"
    ManagedBy = "terraform"
  }
}

resource "azurerm_cognitive_deployment" "chat" {
  name                 = "callops-chat"
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = var.model_name
    version = var.model_version
  }

  sku {
    name     = var.sku_name
    capacity = 10 # 10K tokens/minute; billing is per token, capacity itself is free
  }
}
