# Phase 5: on-prem datacenter lab, hosted on an Azure VM with nested virtualization.
# Host: Windows Server 2022 + Hyper-V (V3), AD DS/DNS/DHCP (S1); Proxmox runs as a nested VM (V2).
# Dv4 supports nested virtualization; D8_v4 uses the remaining 8 of the 10-vCPU Dv4 quota.
# Cost control: auto-shutdown 19:00 ET daily; destroy with `terraform destroy` when the phase is done.

terraform {
  required_version = ">= 1.5"
  required_providers {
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

provider "azurerm" {
  features {}
}

locals {
  tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "5-onprem" }
}

data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.location}"
}

data "azurerm_virtual_network" "main" {
  name                = "callops-vnet"
  resource_group_name = data.azurerm_resource_group.main.name
}

resource "azurerm_subnet" "dc" {
  name                 = "callops-dc-subnet"
  resource_group_name  = data.azurerm_resource_group.main.name
  virtual_network_name = data.azurerm_virtual_network.main.name
  address_prefixes     = ["10.30.5.0/24"]
}

resource "azurerm_network_security_group" "dc" {
  name                = "callops-dc-nsg"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  tags                = local.tags

  security_rule {
    name                       = "allow-rdp-from-my-ip"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3389"
    source_address_prefix      = var.my_ip_cidr
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "dc" {
  subnet_id                 = azurerm_subnet.dc.id
  network_security_group_id = azurerm_network_security_group.dc.id
}

resource "azurerm_public_ip" "host" {
  name                = "callops-dchost-pip"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "host" {
  #checkov:skip=CKV_AZURE_119:R6 RDP from the admin IP only
  name                  = "callops-dchost-nic"
  location              = data.azurerm_resource_group.main.location
  resource_group_name   = data.azurerm_resource_group.main.name
  ip_forwarding_enabled = true # host routes traffic for the nested VLANs
  tags                  = local.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.dc.id
    private_ip_address_allocation = "Static"
    private_ip_address            = "10.30.5.10"
    public_ip_address_id          = azurerm_public_ip.host.id
  }
}

# Admin password is generated here and read with `terraform output -raw admin_password`.
resource "random_password" "admin" {
  length           = 24
  special          = true
  override_special = "!@#%*-_"
}

resource "azurerm_windows_virtual_machine" "host" {
  #checkov:skip=CKV_AZURE_50:R9 host is configured through run-command, an extension
  #checkov:skip=CKV_AZURE_151:R13 encryption at host unsupported on D8_v4, SSE at rest applies
  name                  = "callops-dchost"
  computer_name         = "DCHOST01"
  location              = data.azurerm_resource_group.main.location
  resource_group_name   = data.azurerm_resource_group.main.name
  size                  = var.host_size
  admin_username        = "callopsadmin"
  admin_password        = random_password.admin.result
  network_interface_ids = [azurerm_network_interface.host.id]
  # encryption_at_host not supported on D8_v4; OS disk still encrypted at rest (platform-managed keys) - risk register R13
  patch_mode = "AutomaticByOS"
  timezone   = "Eastern Standard Time"
  tags       = local.tags

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 256
  }

  identity {
    type = "SystemAssigned" # needed by the Azure Policy guest configuration extension
  }

  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-g2"
    version   = "latest"
  }
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "host" {
  virtual_machine_id    = azurerm_windows_virtual_machine.host.id
  location              = data.azurerm_resource_group.main.location
  enabled               = true
  daily_recurrence_time = "1900"
  timezone              = "Eastern Standard Time"
  tags                  = local.tags

  notification_settings {
    enabled = false
  }
}

# Azure Policy guest configuration: lets the NIST/ISO initiatives audit inside Windows
# (password policy, reversible encryption, etc.) instead of reporting "extension missing".
resource "azurerm_virtual_machine_extension" "guest_config" {
  name                       = "AzurePolicyforWindows"
  virtual_machine_id         = azurerm_windows_virtual_machine.host.id
  publisher                  = "Microsoft.GuestConfiguration"
  type                       = "ConfigurationforWindows"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true
  tags                       = local.tags
}
