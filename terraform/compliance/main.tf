# Phase 4 (K3 NIST, K4 ISO 27001, K2 security validation): continuous compliance monitoring.
# Azure: built-in NIST SP 800-53 Rev. 5 and ISO 27001:2013 initiatives assigned (audit) to the lab RG.
# AWS:   Config recorder (lab resource types only, to keep cost low) + managed rules tagged with
#        the NIST 800-53 control each one evidences.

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
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "4-compliance" }
  }
}

provider "azurerm" {
  features {}
}

# ================= Azure Policy =================
data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.location}"
}

data "azurerm_policy_set_definition" "nist" {
  display_name = "NIST SP 800-53 Rev. 5"
}

data "azurerm_policy_set_definition" "iso" {
  display_name = "ISO 27001:2013"
}

resource "azurerm_resource_group_policy_assignment" "nist" {
  name                 = "callops-nist-800-53-r5"
  display_name         = "CallOps - NIST SP 800-53 Rev. 5"
  resource_group_id    = data.azurerm_resource_group.main.id
  policy_definition_id = data.azurerm_policy_set_definition.nist.id
  location             = data.azurerm_resource_group.main.location
  enforce              = false # audit only: report, never block the lab
  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_resource_group_policy_assignment" "iso" {
  name                 = "callops-iso-27001"
  display_name         = "CallOps - ISO 27001:2013"
  resource_group_id    = data.azurerm_resource_group.main.id
  policy_definition_id = data.azurerm_policy_set_definition.iso.id
  location             = data.azurerm_resource_group.main.location
  enforce              = false
  identity {
    type = "SystemAssigned"
  }
}

# ================= AWS Config =================
data "aws_caller_identity" "me" {}

resource "aws_s3_bucket" "config" {
  #checkov:skip=CKV_AWS_18:R18 this bucket only receives Config snapshots, logging it needs another bucket
  #checkov:skip=CKV_AWS_144:R18 lab evidence, 90-day expiry, no cross-region copy needed
  #checkov:skip=CKV_AWS_145:R18 SSE-S3 with TLS-only policy, KMS adds a key policy for Config with no lab benefit
  #checkov:skip=CKV2_AWS_62:R18 no consumer for object events
  bucket        = "callops-config-${data.aws_caller_identity.me.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "config" {
  bucket                  = aws_s3_bucket.config.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "config" {
  bucket = aws_s3_bucket.config.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "config" {
  bucket = aws_s3_bucket.config.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "config" {
  bucket = aws_s3_bucket.config.id
  rule {
    id     = "expire-90d"
    status = "Enabled"
    filter {}
    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_policy" "config" {
  bucket = aws_s3_bucket.config.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "ConfigAclCheck"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = ["s3:GetBucketAcl", "s3:ListBucket"]
        Resource  = aws_s3_bucket.config.arn
      },
      {
        Sid       = "ConfigWrite"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.config.arn}/AWSLogs/${data.aws_caller_identity.me.account_id}/Config/*"
        Condition = { StringEquals = { "s3:x-amz-acl" = "bucket-owner-full-control" } }
      },
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [aws_s3_bucket.config.arn, "${aws_s3_bucket.config.arn}/*"]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      }
    ]
  })
}

resource "aws_iam_service_linked_role" "config" {
  aws_service_name = "config.amazonaws.com"
  count            = var.create_config_slr ? 1 : 0
}

resource "aws_config_configuration_recorder" "main" {
  #checkov:skip=CKV2_AWS_48:R18 records only the lab resource types to keep Config cost low
  name     = "callops-recorder"
  role_arn = "arn:aws:iam::${data.aws_caller_identity.me.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"
  recording_group {
    all_supported  = false
    resource_types = var.config_resource_types
  }
  recording_mode {
    recording_frequency = "CONTINUOUS" # rules evaluate on each change (small lab, low item count)
  }
  depends_on = [aws_iam_service_linked_role.config]
}

resource "aws_config_delivery_channel" "main" {
  name           = "callops-delivery"
  s3_bucket_name = aws_s3_bucket.config.bucket
  depends_on     = [aws_config_configuration_recorder.main, aws_s3_bucket_policy.config]
}

resource "aws_config_configuration_recorder_status" "main" {
  #checkov:skip=CKV2_AWS_45:R18 records only the lab resource types to keep Config cost low
  name       = aws_config_configuration_recorder.main.name
  is_enabled = true
  depends_on = [aws_config_delivery_channel.main]
}

# Managed rules -> NIST 800-53 Rev. 5 control evidenced (shown in the rule description).
locals {
  config_rules = {
    "ec2-imdsv2-check"                    = { id = "EC2_IMDSV2_CHECK", nist = "AC-6, SC-7" }
    "encrypted-volumes"                   = { id = "ENCRYPTED_VOLUMES", nist = "SC-28" }
    "ec2-instance-no-public-ip"           = { id = "EC2_INSTANCE_NO_PUBLIC_IP", nist = "AC-4, SC-7" }
    "restricted-ssh"                      = { id = "INCOMING_SSH_DISABLED", nist = "AC-17, SC-7" }
    "vpc-flow-logs-enabled"               = { id = "VPC_FLOW_LOGS_ENABLED", nist = "AU-2, AU-12, SI-4" }
    "vpc-default-sg-closed"               = { id = "VPC_DEFAULT_SECURITY_GROUP_CLOSED", nist = "AC-4, SC-7" }
    "ec2-managed-by-ssm"                  = { id = "EC2_INSTANCE_MANAGED_BY_SSM", nist = "CM-2, CM-8" }
    "ec2-detailed-monitoring"             = { id = "EC2_INSTANCE_DETAILED_MONITORING_ENABLED", nist = "CA-7, SI-4" }
    "backup-plan-min-frequency-retention" = { id = "BACKUP_PLAN_MIN_FREQUENCY_AND_MIN_RETENTION_CHECK", nist = "CP-9, CP-10" }
    "s3-bucket-ssl-requests-only"         = { id = "S3_BUCKET_SSL_REQUESTS_ONLY", nist = "SC-8" }
    "s3-public-access-blocked"            = { id = "S3_BUCKET_LEVEL_PUBLIC_ACCESS_PROHIBITED", nist = "AC-3, AC-21" }
    "iam-root-access-key-check"           = { id = "IAM_ROOT_ACCESS_KEY_CHECK", nist = "AC-2, AC-6" }
    "root-account-mfa-enabled"            = { id = "ROOT_ACCOUNT_MFA_ENABLED", nist = "IA-2(1)" }
  }
}

resource "aws_config_config_rule" "rules" {
  for_each    = local.config_rules
  name        = "callops-${each.key}"
  description = "NIST 800-53 r5: ${each.value.nist}"
  source {
    owner             = "AWS"
    source_identifier = each.value.id
  }
  input_parameters = each.key == "backup-plan-min-frequency-retention" ? jsonencode({ requiredFrequencyValue = "1", requiredRetentionDays = "7", requiredFrequencyUnit = "days" }) : null
  depends_on       = [aws_config_configuration_recorder_status.main]
}

# ================= Diagnostic settings -> Log Analytics (ISO/NIST "audit diagnostic setting") =================
resource "azurerm_log_analytics_workspace" "main" {
  name                = "callops-law"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 1 # cost cap for the lab
  tags                = { Project = "callops-lab", ManagedBy = "terraform", Phase = "4-compliance" }
}

locals {
  rg = data.azurerm_resource_group.main.id
  diag_targets = {
    nsg_app     = "${local.rg}/providers/Microsoft.Network/networkSecurityGroups/callops-nsg"
    nsg_dc      = "${local.rg}/providers/Microsoft.Network/networkSecurityGroups/callops-dc-nsg"
    vnet        = "${local.rg}/providers/Microsoft.Network/virtualNetworks/callops-vnet"
    pip_app     = "${local.rg}/providers/Microsoft.Network/publicIPAddresses/callops-pip"
    pip_dchost  = "${local.rg}/providers/Microsoft.Network/publicIPAddresses/callops-dchost-pip"
    nic_app     = "${local.rg}/providers/Microsoft.Network/networkInterfaces/callops-nic"
    nic_dchost  = "${local.rg}/providers/Microsoft.Network/networkInterfaces/callops-dchost-nic"
    nic_pve     = "${local.rg}/providers/Microsoft.Network/networkInterfaces/callops-pve01-nic"
    vm_app      = "${local.rg}/providers/Microsoft.Compute/virtualMachines/callops-vm"
    vm_dchost   = "${local.rg}/providers/Microsoft.Compute/virtualMachines/callops-dchost"
    vm_pve      = "${local.rg}/providers/Microsoft.Compute/virtualMachines/callops-pve01"
    rsv         = "${local.rg}/providers/Microsoft.RecoveryServices/vaults/callops-rsv"
    openai      = "${local.rg}/providers/Microsoft.CognitiveServices/accounts/${var.openai_account}"
  }
}

data "azurerm_monitor_diagnostic_categories" "t" {
  for_each    = local.diag_targets
  resource_id = each.value
}

resource "azurerm_monitor_diagnostic_setting" "t" {
  for_each                   = local.diag_targets
  name                       = "callops-diag"
  target_resource_id         = each.value
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  dynamic "enabled_log" {
    for_each = data.azurerm_monitor_diagnostic_categories.t[each.key].log_category_types
    content {
      category = enabled_log.value
    }
  }

  dynamic "enabled_metric" {
    for_each = data.azurerm_monitor_diagnostic_categories.t[each.key].metrics
    content {
      category = enabled_metric.value
    }
  }
}
