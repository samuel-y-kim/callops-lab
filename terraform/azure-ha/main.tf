# Phase 3b: high availability on Azure.
# Standard Load Balancer (zone-redundant frontend) -> VM Scale Set with 2 instances in zones 1 and 2.
# Reuses the resource group, VNet and app subnet (with its NSG) from ../azure.
# Covers requirements N6 (load balancing, Azure side) and H1 (HA, Azure side) in docs/requirements-matrix.md.

terraform {
  required_version = ">= 1.5"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  tags = {
    Project   = "callops-lab"
    ManagedBy = "terraform"
    Phase     = "3b-azure-ha"
  }
}

# ---------- Existing network from ../azure ----------
data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.location}"
}

data "azurerm_subnet" "app" {
  name                 = "callops-app-subnet"
  virtual_network_name = "callops-vnet"
  resource_group_name  = data.azurerm_resource_group.main.name
}

# ---------- Load balancer ----------
resource "azurerm_public_ip" "lb" {
  name                = "callops-lb-pip"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"] # zone-redundant frontend
  tags                = local.tags
}

resource "azurerm_lb" "app" {
  name                = "callops-lb"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  sku                 = "Standard"

  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.lb.id
  }

  tags = local.tags
}

resource "azurerm_lb_backend_address_pool" "app" {
  name            = "callops-pool"
  loadbalancer_id = azurerm_lb.app.id
}

# Health probe: every 5 s, 2 failures = unhealthy (~10 s detection, same target as the AWS side)
resource "azurerm_lb_probe" "health" {
  name                = "health"
  loadbalancer_id     = azurerm_lb.app.id
  protocol            = "Http"
  port                = 8000
  request_path        = "/health"
  interval_in_seconds = 5
  probe_threshold     = 2
}

# Port 80 on the load balancer -> port 8000 on the instances
resource "azurerm_lb_rule" "http" {
  name                           = "http"
  loadbalancer_id                = azurerm_lb.app.id
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 8000
  frontend_ip_configuration_name = "public"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.app.id]
  probe_id                       = azurerm_lb_probe.health.id
  disable_outbound_snat          = true # outbound handled by the explicit rule below
}

# Explicit outbound so instances (no public IPs) can install packages and clone the repo
resource "azurerm_lb_outbound_rule" "egress" {
  name                    = "egress"
  loadbalancer_id         = azurerm_lb.app.id
  protocol                = "All"
  backend_address_pool_id = azurerm_lb_backend_address_pool.app.id

  frontend_ip_configuration {
    name = "public"
  }
}

# The app subnet's NSG only allows port 8000 from the admin IP. With a public Standard LB the
# client IP is preserved, so that rule already admits the admin's traffic via the LB; the LB
# health probe is allowed by Azure's default AllowAzureLoadBalancerInBound rule.

# ---------- Scale set: 2 instances in 2 zones, no public IPs ----------
resource "azurerm_linux_virtual_machine_scale_set" "app" {
  name                = "callops-vmss"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  sku                 = var.vm_size
  instances           = 2
  zones               = ["1", "2"]
  zone_balance        = true
  admin_username      = "azureuser"
  upgrade_mode        = "Manual"
  health_probe_id     = azurerm_lb_probe.health.id

  # Phase 4 hardening
  disable_password_authentication = true # SSH key only (CKV_AZURE_49)
  encryption_at_host_enabled      = true # temp disks + caches encrypted on the host (CKV_AZURE_97)
  # needs once per subscription: az feature register --namespace Microsoft.Compute --name EncryptionAtHost

  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  network_interface {
    name    = "nic"
    primary = true

    ip_configuration {
      name                                   = "internal"
      primary                                = true
      subnet_id                              = data.azurerm_subnet.app.id
      load_balancer_backend_address_pool_ids = [azurerm_lb_backend_address_pool.app.id]
    }
  }

  custom_data = base64encode(templatefile("${path.module}/../azure/cloud-init.sh.tpl", {
    repo_url = var.github_repo_url
  }))

  # Self-healing: replace instances the health probe reports unhealthy (Azure minimum grace is 10 min)
  automatic_instance_repair {
    enabled      = true
    grace_period = "PT10M"
  }

  tags = local.tags

  depends_on = [azurerm_lb_rule.http, azurerm_lb_outbound_rule.egress]
}
