# Phase 7 (CHG-20261219-01, design review docs/reviews/phase7-firewall-design-review.md): two NGFWs.
#   FortiGate-VM (PAYG) = DC edge: trust port2 in callops-dc-subnet (10.30.5.4), untrust port1 in fw-untrust.
#     IPsec x2 + eBGP 65010 <-> AWS VGW 64512 (both AWS tunnels), IPsec + eBGP 65010 <-> Palo Alto 65020.
#   Palo Alto VM-Series (PAYG bundle 1) = Azure cloud edge in front of callops-app-subnet (configured by scripts/fw_config.sh).
# UDRs: DC subnet -> AWS and app subnet via FortiGate; app subnet -> DC subnet via Palo Alto. Everything else stays as is.
# Apply AFTER aws, azure, onprem. Destroy right after the tests (PAYG licence + VM ~ $1.5-2.5/h).
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 5.0" }
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.0" }
    random  = { source = "hashicorp/random", version = "~> 3.0" }
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { Project = "callops-lab", ManagedBy = "terraform" }
  }
}

provider "azurerm" {
  features {}
}

variable "my_ip_cidr" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

locals {
  tags     = { Project = "callops-lab", ManagedBy = "terraform", Change = "CHG-20261219-01" }
  fgt_asn  = 65010
  pa_asn   = 65020
  aws_asn  = 64512
  fgt_dc   = "10.30.5.4"
  pa_trust = "10.30.8.4" # one-arm: ethernet1/1 carries IKE and app traffic (quota, see the VM size note)
  # AWS tunnel inside /30s (AWS = .1/.5, FortiGate = .2/.6); FortiGate <-> Palo Alto tunnel 169.254.30.0/30
  aws_inside = ["169.254.22.0/30", "169.254.22.4/30"]
}

data "azurerm_resource_group" "main" {
  name = "callops-rg-eastus"
}

data "azurerm_virtual_network" "main" {
  name                = "callops-vnet"
  resource_group_name = data.azurerm_resource_group.main.name
}

data "azurerm_subnet" "dc" {
  name                 = "callops-dc-subnet"
  virtual_network_name = data.azurerm_virtual_network.main.name
  resource_group_name  = data.azurerm_resource_group.main.name
}

data "azurerm_subnet" "app" {
  name                 = "callops-app-subnet"
  virtual_network_name = data.azurerm_virtual_network.main.name
  resource_group_name  = data.azurerm_resource_group.main.name
}

data "aws_vpc" "main" {
  tags = { Name = "callops-vpc" }
}

data "aws_route_table" "public" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "callops-public-rt" }
}

data "aws_security_group" "app" {
  name   = "callops-app"
  vpc_id = data.aws_vpc.main.id
}

resource "random_password" "fw" {
  length           = 20
  special          = true
  override_special = "#%+="
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 1
}

# ---------------- Azure subnets ----------------
resource "azurerm_subnet" "fw" {
  for_each = {
    fw-untrust = "10.30.6.0/24" # FortiGate port1
    pa-mgmt    = "10.30.7.0/24"
    pa-untrust = "10.30.8.0/24"
    pa-trust   = "10.30.9.0/24"
  }
  name                 = "callops-${each.key}"
  resource_group_name  = data.azurerm_resource_group.main.name
  virtual_network_name = data.azurerm_virtual_network.main.name
  address_prefixes     = [each.value]
}

# Untrust: only IKE/NAT-T (UDP 500/4500) from the VPN peers, HTTPS admin from the admin /32
resource "azurerm_network_security_group" "untrust" {
  name                = "callops-fw-untrust-nsg"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  tags                = local.tags

  security_rule {
    name                       = "ike-from-peers"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Udp"
    source_port_range          = "*"
    destination_port_ranges    = ["500", "4500"]
    source_address_prefixes    = [aws_vpn_connection.fgt.tunnel1_address, aws_vpn_connection.fgt.tunnel2_address, azurerm_public_ip.fgt.ip_address, azurerm_public_ip.pa_untrust.ip_address]
    destination_address_prefix = "*"
  }
  security_rule {
    name                       = "admin-https-ssh"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["443", "22"]
    source_address_prefix      = var.my_ip_cidr
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_security_group" "mgmt" {
  name                = "callops-pa-mgmt-nsg"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  tags                = local.tags

  security_rule {
    name                       = "admin-https-ssh"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["443", "22"]
    source_address_prefix      = var.my_ip_cidr
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_security_group" "trust" {
  name                = "callops-fw-trust-nsg"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  tags                = local.tags

  security_rule {
    name                       = "dc-and-aws-via-firewalls"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefixes    = ["10.30.0.0/16", "10.20.0.0/16"]
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "fw" {
  for_each = {
    fw-untrust = azurerm_network_security_group.untrust.id
    pa-untrust = azurerm_network_security_group.untrust.id
    pa-mgmt    = azurerm_network_security_group.mgmt.id
    pa-trust   = azurerm_network_security_group.trust.id
  }
  subnet_id                 = azurerm_subnet.fw[each.key].id
  network_security_group_id = each.value
}

# ---------------- Public IPs ----------------
resource "azurerm_public_ip" "fgt" {
  name                = "callops-fgt-pip"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_public_ip" "pa_untrust" {
  name                = "callops-pa-untrust-pip"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_public_ip" "pa_mgmt" {
  name                = "callops-pa-mgmt-pip"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

# ---------------- AWS side: VGW + VPN to the FortiGate ----------------
resource "aws_vpn_gateway" "main" {
  vpc_id          = data.aws_vpc.main.id
  amazon_side_asn = local.aws_asn
  tags            = { Name = "callops-vgw-fgt" }
}

resource "aws_customer_gateway" "fgt" {
  bgp_asn    = local.fgt_asn
  ip_address = azurerm_public_ip.fgt.ip_address
  type       = "ipsec.1"
  tags       = { Name = "callops-cgw-fortigate" }
}

resource "aws_vpn_connection" "fgt" {
  vpn_gateway_id                       = aws_vpn_gateway.main.id
  customer_gateway_id                  = aws_customer_gateway.fgt.id
  type                                 = "ipsec.1"
  static_routes_only                   = false
  tunnel1_inside_cidr                  = local.aws_inside[0]
  tunnel2_inside_cidr                  = local.aws_inside[1]
  tunnel1_ike_versions                 = ["ikev2"]
  tunnel2_ike_versions                 = ["ikev2"]
  tunnel1_phase1_encryption_algorithms = ["AES256"]
  tunnel2_phase1_encryption_algorithms = ["AES256"]
  tunnel1_phase2_encryption_algorithms = ["AES256"]
  tunnel2_phase2_encryption_algorithms = ["AES256"]
  tunnel1_phase1_integrity_algorithms  = ["SHA2-256"]
  tunnel2_phase1_integrity_algorithms  = ["SHA2-256"]
  tunnel1_phase2_integrity_algorithms  = ["SHA2-256"]
  tunnel2_phase2_integrity_algorithms  = ["SHA2-256"]
  tunnel1_phase1_dh_group_numbers      = [14]
  tunnel2_phase1_dh_group_numbers      = [14]
  tunnel1_phase2_dh_group_numbers      = [14]
  tunnel2_phase2_dh_group_numbers      = [14]
  tags                                 = { Name = "callops-vpn-to-fortigate" }
}

resource "aws_vpn_gateway_route_propagation" "public" {
  vpn_gateway_id = aws_vpn_gateway.main.id
  route_table_id = data.aws_route_table.public.id
}

# App host: ping, app port and the 8081 test server, from the DC subnet only (arrives through the FortiGate tunnel)
resource "aws_vpc_security_group_ingress_rule" "from_dc" {
  for_each          = { icmp = [-1, -1, "icmp"], app = [8000, 8000, "tcp"], test = [8081, 8081, "tcp"] }
  security_group_id = data.aws_security_group.app.id
  cidr_ipv4         = "10.30.5.0/24"
  from_port         = each.value[0]
  to_port           = each.value[1]
  ip_protocol       = each.value[2]
  description       = "DC subnet via FortiGate IPsec (${each.key})"
}

# ---------------- FortiGate-VM ----------------
resource "azurerm_network_interface" "fgt" {
  # checkov:skip=CKV_AZURE_119:R24 IPsec endpoint / management needs a public IP; NSG allows only the peer and admin /32
  for_each = {
    port1 = { subnet = azurerm_subnet.fw["fw-untrust"].id, ip = "10.30.6.4", pip = azurerm_public_ip.fgt.id }
    port2 = { subnet = data.azurerm_subnet.dc.id, ip = local.fgt_dc, pip = null }
  }
  name                  = "callops-fgt-${each.key}"
  location              = data.azurerm_resource_group.main.location
  resource_group_name   = data.azurerm_resource_group.main.name
  ip_forwarding_enabled = true # checkov:skip=CKV_AZURE_118:R24 a firewall must forward
  tags                  = local.tags

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = each.value.subnet
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ip
    public_ip_address_id          = each.value.pip
  }
}

resource "azurerm_linux_virtual_machine" "fgt" {
  # checkov:skip=CKV_AZURE_178:R24 vendor appliance, password auth set by the image
  # checkov:skip=CKV_AZURE_149:R24 vendor appliance, password auth set by the image
  # checkov:skip=CKV_AZURE_1:R24 vendor appliance, password auth set by the image (admin port limited to admin /32)
  # checkov:skip=CKV_AZURE_50:R24 vendor appliance has no Azure agent extensions
  name                            = "callops-fgt"
  location                        = data.azurerm_resource_group.main.location
  resource_group_name             = data.azurerm_resource_group.main.name
  size                            = "Standard_D2s_v4" # F2s_v2: SkuNotAvailable (capacity) in eastus 2026-12-17
  admin_username                  = "fgtadmin"
  admin_password                  = random_password.fw.result
  disable_password_authentication = false
  network_interface_ids           = [azurerm_network_interface.fgt["port1"].id, azurerm_network_interface.fgt["port2"].id]
  custom_data = base64encode(templatefile("${path.module}/fortigate.conf.tftpl", {
    aws_t1_ip = aws_vpn_connection.fgt.tunnel1_address, aws_t1_psk = aws_vpn_connection.fgt.tunnel1_preshared_key
    aws_t2_ip = aws_vpn_connection.fgt.tunnel2_address, aws_t2_psk = aws_vpn_connection.fgt.tunnel2_preshared_key
    pa_ip     = azurerm_public_ip.pa_untrust.ip_address, pa_psk = random_password.psk.result
    ssh_key   = var.ssh_public_key, admin_ip = split("/", var.my_ip_cidr)[0], pw = random_password.fw.result
  }))
  tags = local.tags

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "fortinet"
    offer     = "fortinet_fortigate-vm_v5"
    sku       = "fortinet_fg-vm_payg_2023"
    version   = "latest"
  }
  plan {
    publisher = "fortinet"
    product   = "fortinet_fortigate-vm_v5"
    name      = "fortinet_fg-vm_payg_2023"
  }
}

resource "random_password" "psk" {
  length  = 32
  special = false
}

# ---------------- Palo Alto VM-Series ----------------
resource "azurerm_network_interface" "pa" {
  # checkov:skip=CKV_AZURE_119:R24 IPsec endpoint / management needs a public IP; NSG allows only the peer and admin /32
  for_each = {
    mgmt    = { subnet = azurerm_subnet.fw["pa-mgmt"].id, ip = "10.30.7.4", pip = azurerm_public_ip.pa_mgmt.id, fwd = false }
    untrust = { subnet = azurerm_subnet.fw["pa-untrust"].id, ip = "10.30.8.4", pip = azurerm_public_ip.pa_untrust.id, fwd = true }
  }
  name                           = "callops-pa-${each.key}"
  location                       = data.azurerm_resource_group.main.location
  resource_group_name            = data.azurerm_resource_group.main.name
  ip_forwarding_enabled          = each.value.fwd # checkov:skip=CKV_AZURE_118:R24 a firewall must forward
  accelerated_networking_enabled = false
  tags                           = local.tags

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = each.value.subnet
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ip
    public_ip_address_id          = each.value.pip
  }
}

resource "azurerm_linux_virtual_machine" "pa" {
  # checkov:skip=CKV_AZURE_178:R24 vendor appliance, password auth set by the image
  # checkov:skip=CKV_AZURE_149:R24 vendor appliance, password auth set by the image
  # checkov:skip=CKV_AZURE_1:R24 vendor appliance, password auth set by the image (admin port limited to admin /32)
  # checkov:skip=CKV_AZURE_50:R24 vendor appliance has no Azure agent extensions
  name                            = "callops-pa"
  location                        = data.azurerm_resource_group.main.location
  resource_group_name             = data.azurerm_resource_group.main.name
  size                            = "Standard_D4s_v4" # DS3_v2 SkuNotAvailable in eastus 2026-12-17; 24-vCPU regional quota leaves 4 -> 2 NICs, one-arm
  admin_username                  = "paadmin"
  admin_password                  = random_password.fw.result
  disable_password_authentication = false
  network_interface_ids           = [azurerm_network_interface.pa["mgmt"].id, azurerm_network_interface.pa["untrust"].id]
  tags                            = local.tags

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
  source_image_reference {
    publisher = "paloaltonetworks"
    offer     = "vmseries-flex"
    sku       = "bundle1"
    version   = "latest"
  }
  plan {
    publisher = "paloaltonetworks"
    product   = "vmseries-flex"
    name      = "bundle1"
  }
}

# ---------------- UDRs ----------------
resource "azurerm_route_table" "dc" {
  name                = "callops-dc-rt"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  tags                = local.tags
  route {
    name                   = "aws-via-fortigate"
    address_prefix         = "10.20.0.0/16"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = local.fgt_dc
  }
  route {
    name                   = "azure-app-via-fortigate"
    address_prefix         = "10.30.1.0/24"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = local.fgt_dc
  }
}

resource "azurerm_route_table" "app" {
  name                = "callops-app-rt"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  tags                = local.tags
  route {
    name                   = "dc-via-paloalto"
    address_prefix         = "10.30.5.0/24"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = local.pa_trust
  }
}

resource "azurerm_subnet_route_table_association" "dc" {
  subnet_id      = data.azurerm_subnet.dc.id
  route_table_id = azurerm_route_table.dc.id
  depends_on     = [azurerm_linux_virtual_machine.fgt]
}

resource "azurerm_subnet_route_table_association" "app" {
  subnet_id      = data.azurerm_subnet.app.id
  route_table_id = azurerm_route_table.app.id
  depends_on     = [azurerm_linux_virtual_machine.pa]
}

output "fgt_public_ip" {
  value = azurerm_public_ip.fgt.ip_address
}
output "pa_mgmt_ip" {
  value = azurerm_public_ip.pa_mgmt.ip_address
}
output "pa_untrust_ip" {
  value = azurerm_public_ip.pa_untrust.ip_address
}
output "fw_password" {
  value     = random_password.fw.result
  sensitive = true
}
output "pa_psk" {
  value     = random_password.psk.result
  sensitive = true
}
output "aws_vpn_connection_id" {
  value = aws_vpn_connection.fgt.id
}
