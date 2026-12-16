# Phase 3c: backups for both clouds.
# AWS:   Backup vault + daily plan (7-day retention) covering the phase-1 EC2 instance.
# Azure: Recovery Services vault + daily VM policy (7-day retention) protecting callops-vm.
# Teardown: AWS vault force_destroy; Azure stops protection on destroy, but soft delete
# (mandatory) keeps deleted backup data 14 days, so the vault is removed after that window.

terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project   = "callops-lab"
      ManagedBy = "terraform"
      Phase     = "3c-backup"
    }
  }
}

provider "azurerm" {
  features {
    recovery_service {
      purge_protected_items_from_vault_on_destroy = true
      vm_backup_stop_protection_and_retain_data_on_destroy = false
    }
  }
}

locals {
  az_tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "3c-backup" }
}

# ================= AWS =================
data "aws_instance" "app" {
  filter {
    name   = "tag:Name"
    values = ["callops-app"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running", "stopped"]
  }
}

resource "aws_backup_vault" "main" {
  name          = "callops-vault"
  force_destroy = true # lab only: lets terraform destroy remove recovery points
}

resource "aws_backup_plan" "daily" {
  name = "callops-daily"

  rule {
    rule_name         = "daily-0500utc"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(0 5 * * ? *)" # midnight ET
    start_window      = 60
    completion_window = 180

    lifecycle {
      delete_after = 7
    }
  }
}

data "aws_iam_policy_document" "backup_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup" {
  name               = "callops-backup-role"
  assume_role_policy = data.aws_iam_policy_document.backup_assume.json
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

resource "aws_backup_selection" "app" {
  name         = "callops-app"
  plan_id      = aws_backup_plan.daily.id
  iam_role_arn = aws_iam_role.backup.arn
  resources    = [data.aws_instance.app.arn]
}

# ================= Azure =================
data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.location}"
}

data "azurerm_virtual_machine" "app" {
  name                = "callops-vm"
  resource_group_name = data.azurerm_resource_group.main.name
}

resource "azurerm_recovery_services_vault" "main" {
  name                = "callops-rsv"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  sku                 = "Standard"
  storage_mode_type   = "LocallyRedundant" # cheapest; production would use GeoRedundant
  # Soft delete is mandatory on new vaults (Azure secure-by-default), so deleted
  # backup data is kept 14 days before the vault itself can be removed.
  tags                = local.az_tags
}

resource "azurerm_backup_policy_vm" "daily" {
  name                = "callops-daily"
  resource_group_name = data.azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  timezone            = "Eastern Standard Time"

  backup {
    frequency = "Daily"
    time      = "00:00"
  }

  retention_daily {
    count = 7
  }
}

resource "azurerm_backup_protected_vm" "app" {
  resource_group_name = data.azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name
  source_vm_id        = data.azurerm_virtual_machine.app.id
  backup_policy_id    = azurerm_backup_policy_vm.daily.id
}

# Staging storage for Azure VM restores (Azure Backup copies the disks here during a restore).
resource "random_string" "sa" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_storage_account" "restore_staging" {
  name                            = "callopsrst${random_string.sa.result}"
  resource_group_name             = data.azurerm_resource_group.main.name
  location                        = data.azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.az_tags
}
