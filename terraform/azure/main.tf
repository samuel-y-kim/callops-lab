# Phase 6: the same deployment on Azure (written and validated in CI; apply later
# once you have an Azure account). Maps 1:1 to the AWS version:
#   AWS VPC            -> Azure Virtual Network (VNet)
#   AWS subnet         -> Azure subnet
#   AWS security group -> Azure Network Security Group (NSG)
#   AWS EC2            -> Azure Linux VM
#   AWS user_data      -> Azure custom_data (cloud-init)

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
  # subscription_id comes from the ARM_SUBSCRIPTION_ID environment variable
}

locals {
  tags = {
    Project   = "callops-lab"
    ManagedBy = "terraform"
  }
}

resource "azurerm_resource_group" "main" {
  # Unique per region: re-creating a same-named group while Azure is still deleting the old one
  # makes new resources vanish (404 / "present but now absent")
  name     = "callops-rg-${var.location}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "callops-vnet"
  address_space       = [var.vnet_cidr]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_subnet" "app" {
  name                 = "callops-app-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [cidrsubnet(var.vnet_cidr, 8, 1)]

  # Rebuild the subnet whenever the VNet is rebuilt (e.g. a region change)
  lifecycle {
    replace_triggered_by = [azurerm_virtual_network.main.id]
  }
}

resource "azurerm_network_security_group" "app" {
  name                = "callops-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "allow-app-from-my-ip"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8000"
    source_address_prefix      = var.my_ip_cidr
    destination_address_prefix = "*"
  }

  tags = local.tags
}

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

resource "azurerm_public_ip" "app" {
  name                = "callops-pip"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "app" {
  #checkov:skip=CKV_AZURE_119:R6 admin access and drills, NSG allows admin IP and probes only
  name                = "callops-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.app.id
  }
}

resource "azurerm_linux_virtual_machine" "app" {
  #checkov:skip=CKV_AZURE_50:R9 Azure Backup and run-command need VM extensions
  name                  = "callops-vm"
  location              = azurerm_resource_group.main.location
  resource_group_name   = azurerm_resource_group.main.name
  size                  = var.vm_size
  admin_username        = "azureuser"
  network_interface_ids = [azurerm_network_interface.app.id]


  identity { # phase 4: lets the app call Azure OpenAI with no API key
    type = "SystemAssigned"
  }

  admin_ssh_key {
    username   = "azureuser"
    public_key = var.ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  custom_data = base64encode(templatefile("${path.module}/cloud-init.sh.tpl", {
    repo_url = var.github_repo_url
  }))

  tags = local.tags
}

# Azure Policy guest configuration (Linux): in-guest audits for the NIST/ISO initiatives.
resource "azurerm_virtual_machine_extension" "guest_config" {
  name                       = "AzurePolicyforLinux"
  virtual_machine_id         = azurerm_linux_virtual_machine.app.id
  publisher                  = "Microsoft.GuestConfiguration"
  type                       = "ConfigurationForLinux"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true
  tags                       = local.tags
}
