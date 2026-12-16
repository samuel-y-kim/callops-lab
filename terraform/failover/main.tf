# Phase 3d: cross-cloud failover (AWS -> Azure) with Azure Traffic Manager.
# Users reach the app at <name>.trafficmanager.net:8000. Traffic Manager health-checks /health in
# both clouds and answers DNS with AWS (priority 1) while it is healthy, Azure (priority 2) otherwise.
# Probes come from the AzureTrafficManager service-tag ranges, so both clouds allow port 8000 from them:
#   AWS:   extra security groups (probe CIDRs, split into chunks of 53) attached to the app instance's interface
#   Azure: an extra NSG rule using the AzureTrafficManager service tag
# Apply only for the drill and destroy after. While this stack is up, do not re-apply terraform/aws
# or terraform/azure (they would remove the extra SG attachment / NSG rule).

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
      Phase     = "3d-failover"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  az_tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "3d-failover" }
}

# ---------- AWS side (primary) ----------
data "aws_instance" "app" {
  filter {
    name   = "tag:Name"
    values = ["callops-app"]
  }
  filter {
    name   = "instance-state-name"
    values = ["running"]
  }
}

data "aws_subnet" "app" {
  id = data.aws_instance.app.subnet_id
}

# 210 probe ranges do not fit one security group (60 rules), so they are split into chunks of 53.
# One network interface can carry 5 security groups: the app SG + up to 4 probe SGs (212 rules).
locals {
  probe_chunks = chunklist(var.tm_probe_cidrs, 53)
}

resource "aws_security_group" "tm_probes" {
  #checkov:skip=CKV2_AWS_5:R17 attached with aws_network_interface_sg_attachment, Checkov does not follow it
  count       = length(local.probe_chunks)
  name        = "callops-tm-probes-${count.index + 1}"
  description = "Port 8000 from Azure Traffic Manager health probes (part ${count.index + 1})"
  vpc_id      = data.aws_subnet.app.vpc_id

  ingress {
    description = "Traffic Manager probes"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = local.probe_chunks[count.index]
  }
}

resource "aws_network_interface_sg_attachment" "tm_probes" {
  count                = length(local.probe_chunks)
  security_group_id    = aws_security_group.tm_probes[count.index].id
  network_interface_id = data.aws_instance.app.network_interface_id
}

# ---------- Azure side (secondary) ----------
data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.location}"
}

data "azurerm_public_ip" "app" {
  name                = "callops-pip"
  resource_group_name = data.azurerm_resource_group.main.name
}

resource "azurerm_network_security_rule" "tm_probes" {
  name                        = "allow-app-from-traffic-manager"
  priority                    = 110
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "8000"
  source_address_prefix       = "AzureTrafficManager"
  destination_address_prefix  = "*"
  resource_group_name         = data.azurerm_resource_group.main.name
  network_security_group_name = "callops-nsg"
}

# ---------- Traffic Manager ----------
resource "random_string" "dns" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_traffic_manager_profile" "app" {
  name                   = "callops-tm"
  resource_group_name    = data.azurerm_resource_group.main.name
  traffic_routing_method = "Priority"

  dns_config {
    relative_name = "callops-${random_string.dns.result}"
    ttl           = 10 # short TTL so clients pick up the switch quickly
  }

  monitor_config {
    protocol                     = "HTTP"
    port                         = 8000
    path                         = "/health"
    interval_in_seconds          = 10
    timeout_in_seconds           = 5
    tolerated_number_of_failures = 1
  }

  tags = local.az_tags
}

resource "azurerm_traffic_manager_external_endpoint" "aws" {
  name       = "aws-primary"
  profile_id = azurerm_traffic_manager_profile.app.id
  target     = data.aws_instance.app.public_ip
  priority   = 1
  depends_on = [aws_network_interface_sg_attachment.tm_probes]
}

resource "azurerm_traffic_manager_external_endpoint" "azure" {
  name       = "azure-secondary"
  profile_id = azurerm_traffic_manager_profile.app.id
  target     = data.azurerm_public_ip.app.ip_address
  priority   = 2
  depends_on = [azurerm_network_security_rule.tm_probes]
}
