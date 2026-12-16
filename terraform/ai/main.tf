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
  #checkov:skip=CKV_AZURE_247:R8 outbound restricted with an empty FQDN list and API keys disabled
  #checkov:skip=CKV_AZURE_134:R8 app calls the endpoint from the internet-facing VM, private endpoint in phase 7
  #checkov:skip=CKV2_AZURE_22:R12 platform-managed encryption, no stored customer data
  name                  = "callops-openai-${random_string.suffix.result}"
  location              = var.location
  resource_group_name   = data.azurerm_resource_group.main.name
  kind                  = "OpenAI"
  sku_name              = "S0"
  custom_subdomain_name = "callops-openai-${random_string.suffix.result}"

  # Phase 4 hardening
  local_auth_enabled                 = false # no API keys: Entra ID (RBAC) only (CKV_AZURE_236)
  outbound_network_access_restricted = true  # data-loss prevention: no outbound calls (CKV_AZURE_247)
  fqdns                              = []

  identity { # CKV_AZURE_238
    type = "SystemAssigned"
  }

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

# ---------- Phase 4: who may call the model (RBAC instead of keys) ----------
data "azurerm_client_config" "current" {}

# The operator running Terraform (for run.sh aitest with an Entra ID token)
resource "azurerm_role_assignment" "operator" {
  scope                = azurerm_cognitive_account.openai.id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = data.azurerm_client_config.current.object_id
}

# The app VM's managed identity (created in ../azure)
data "azurerm_virtual_machine" "app" {
  name                = "callops-vm"
  resource_group_name = data.azurerm_resource_group.main.name
}

resource "azurerm_role_assignment" "app_vm" {
  count                = try(data.azurerm_virtual_machine.app.identity[0].principal_id, "") == "" ? 0 : 1
  scope                = azurerm_cognitive_account.openai.id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = data.azurerm_virtual_machine.app.identity[0].principal_id
}
