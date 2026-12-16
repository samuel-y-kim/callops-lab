# Phase 5 (V2, S3): Proxmox VE 9 on Debian 13, on an Azure VM with nested virtualization.
# Rack 2 of the on-prem site: same subnet as the Hyper-V host (10.30.5.0/24), no public IP.
# Admin: Azure run-command, or the Proxmox UI at https://10.30.5.20:8006 from DCHOST01 (RDP jump).
# Stage 1 (cloud-init below): Proxmox repo + Proxmox kernel, then reboot.
# Stage 2/3 (scripts/proxmox/*.sh via run-command): proxmox-ve, ZFS pool, VLAN bridge, template, clone.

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
  tags = { Project = "callops-lab", ManagedBy = "terraform", Phase = "5-proxmox" }
}

data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.location}"
}

data "azurerm_subnet" "dc" {
  name                 = "callops-dc-subnet"
  virtual_network_name = "callops-vnet"
  resource_group_name  = data.azurerm_resource_group.main.name
}

resource "azurerm_network_interface" "pve" {
  name                  = "callops-pve01-nic"
  location              = data.azurerm_resource_group.main.location
  resource_group_name   = data.azurerm_resource_group.main.name
  ip_forwarding_enabled = true # routes for the guest VLANs
  tags                  = local.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = data.azurerm_subnet.dc.id
    private_ip_address_allocation = "Static"
    private_ip_address            = "10.30.5.20"
  }
}

# root@pam password for the Proxmox UI; read with: source scripts/tfout.sh; tfout proxmox root_password
resource "random_password" "root" {
  length           = 24
  special          = true
  override_special = "!@#%*-_"
}

resource "azurerm_linux_virtual_machine" "pve" {
  #checkov:skip=CKV_AZURE_50:R9 host is configured through run-command, an extension
  name                  = "callops-pve01"
  computer_name         = "pve01"
  location              = data.azurerm_resource_group.main.location
  resource_group_name   = data.azurerm_resource_group.main.name
  size                  = var.pve_size
  admin_username        = "azureuser"
  network_interface_ids = [azurerm_network_interface.pve.id]
  tags                  = local.tags

  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 64
  }

  source_image_reference {
    publisher = "Debian"
    offer     = var.debian_offer
    sku       = var.debian_sku
    version   = "latest"
  }

  boot_diagnostics {} # serial console if the network ever needs fixing

  identity { # K4: guest configuration needs a system identity
    type = "SystemAssigned"
  }

  custom_data = base64encode(file("${path.module}/stage1.sh"))
}

# ZFS pool disk
resource "azurerm_managed_disk" "zfs" {
  #checkov:skip=CKV_AZURE_93:R19 platform-managed keys (SSE) for the lab, no customer-managed disk encryption set
  name                 = "callops-pve01-zfs"
  location             = data.azurerm_resource_group.main.location
  resource_group_name  = data.azurerm_resource_group.main.name
  storage_account_type = "StandardSSD_LRS"
  create_option        = "Empty"
  disk_size_gb         = 128
  tags                 = local.tags

  public_network_access_enabled = false # CKV_AZURE_251: no SAS export/import over the internet
  network_access_policy         = "DenyAll"
}

resource "azurerm_virtual_machine_data_disk_attachment" "zfs" {
  managed_disk_id    = azurerm_managed_disk.zfs.id
  virtual_machine_id = azurerm_linux_virtual_machine.pve.id
  lun                = 0
  caching            = "None"
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "pve" {
  virtual_machine_id    = azurerm_linux_virtual_machine.pve.id
  location              = data.azurerm_resource_group.main.location
  enabled               = true
  daily_recurrence_time = "1900"
  timezone              = "Eastern Standard Time"
  tags                  = local.tags
  notification_settings {
    enabled = false
  }
}

# K4 (ISO 27001 / NIST): Azure Policy guest configuration on the Proxmox host, same as the app VM.
resource "azurerm_virtual_machine_extension" "guest_config" {
  name                       = "AzurePolicyforLinux"
  virtual_machine_id         = azurerm_linux_virtual_machine.pve.id
  publisher                  = "Microsoft.GuestConfiguration"
  type                       = "ConfigurationForLinux"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true
  tags                       = local.tags
}
