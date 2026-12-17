# Site-to-site IPsec VPN between the AWS VPC (10.20.0.0/16) and the Azure VNet (10.30.0.0/16).
# C3b: Azure gateway ACTIVE-ACTIVE (2 instances, 2 public IPs) x 2 AWS VPN connections x 2 tunnels = 4 tunnels,
# each with its own eBGP session (64512 <-> 65515). Losing any tunnel, or a whole Azure instance, keeps traffic up.
# Apply AFTER terraform/aws and terraform/azure. Destroy this FIRST.
# Build order (Terraform works it out from references):
#   Azure GatewaySubnet + public IP -> Azure VPN gateway (30-45 min)
#   -> AWS customer gateways (one per Azure instance IP) -> AWS VPN gateway + VPN connection
#   -> Azure local network gateways (one per AWS tunnel) -> Azure connections (shared keys from AWS)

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
  region = var.aws_region
  default_tags {
    tags = {
      Project   = "callops-lab"
      ManagedBy = "terraform"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  aws_cidr   = "10.20.0.0/16"
  azure_cidr = "10.30.0.0/16"
  aws_asn    = 64512
  azure_asn  = 65515
  # Azure gateway instances: each has its own public IP and two APIPA BGP addresses (one per AWS tunnel slot)
  instances = {
    i0 = { ipconf = "gw0", apipa = ["169.254.21.2", "169.254.22.2"] }
    i1 = { ipconf = "gw1", apipa = ["169.254.21.6", "169.254.22.6"] }
  }
  # AWS: one VPN connection per Azure instance, two tunnels each -> 4 tunnels
  tunnels = {
    i0t1 = { inst = "i0", n = 1, aws_bgp = "169.254.21.1", az_primary = "169.254.21.2", az_secondary = "169.254.21.6" }
    i0t2 = { inst = "i0", n = 2, aws_bgp = "169.254.22.1", az_primary = "169.254.22.2", az_secondary = "169.254.22.6" }
    i1t1 = { inst = "i1", n = 1, aws_bgp = "169.254.21.5", az_primary = "169.254.21.2", az_secondary = "169.254.21.6" }
    i1t2 = { inst = "i1", n = 2, aws_bgp = "169.254.22.5", az_primary = "169.254.22.2", az_secondary = "169.254.22.6" }
  }
  inside = {
    i0 = ["169.254.21.0/30", "169.254.22.0/30"]
    i1 = ["169.254.21.4/30", "169.254.22.4/30"]
  }
  tags = {
    Project   = "callops-lab"
    ManagedBy = "terraform"
  }
}

# ---------- Look up what the aws/ and azure/ stacks already built ----------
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

data "azurerm_resource_group" "main" {
  name = "callops-rg-${var.azure_location}"
}

data "azurerm_virtual_network" "main" {
  name                = "callops-vnet"
  resource_group_name = data.azurerm_resource_group.main.name
}

# ---------- Azure side: active-active gateway ----------
resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet" # Azure requires exactly this name
  resource_group_name  = data.azurerm_resource_group.main.name
  virtual_network_name = data.azurerm_virtual_network.main.name
  address_prefixes     = ["10.30.255.0/27"]
}

resource "azurerm_public_ip" "vpn" {
  for_each            = local.instances
  name                = "callops-vpn-pip-${each.key}"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"] # required by AZ gateway SKUs
  tags                = local.tags
}

resource "azurerm_virtual_network_gateway" "vpn" {
  name                = "callops-vpn-gw"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  type                = "Vpn"
  vpn_type            = "RouteBased"
  sku                 = "VpnGw1AZ" # non-AZ SKUs retired by Azure
  active_active       = true
  bgp_enabled         = true

  bgp_settings {
    asn = local.azure_asn
    dynamic "peering_addresses" {
      for_each = local.instances
      content {
        ip_configuration_name = peering_addresses.value.ipconf
        apipa_addresses       = peering_addresses.value.apipa
      }
    }
  }

  dynamic "ip_configuration" {
    for_each = local.instances
    content {
      name                          = ip_configuration.value.ipconf
      public_ip_address_id          = azurerm_public_ip.vpn[ip_configuration.key].id
      private_ip_address_allocation = "Dynamic"
      subnet_id                     = azurerm_subnet.gateway.id
    }
  }

  tags = local.tags
}

# ---------- AWS side ----------
resource "aws_vpn_gateway" "main" {
  vpc_id          = data.aws_vpc.main.id
  amazon_side_asn = local.aws_asn
  tags            = { Name = "callops-vgw" }
}

resource "aws_customer_gateway" "azure" {
  for_each   = local.instances
  bgp_asn    = local.azure_asn
  ip_address = azurerm_public_ip.vpn[each.key].ip_address
  type       = "ipsec.1"
  tags       = { Name = "callops-cgw-azure-${each.key}" }

  depends_on = [azurerm_virtual_network_gateway.vpn]
}

resource "aws_vpn_connection" "azure" {
  for_each            = local.instances
  vpn_gateway_id      = aws_vpn_gateway.main.id
  customer_gateway_id = aws_customer_gateway.azure[each.key].id
  type                = "ipsec.1"
  static_routes_only  = false # dynamic routing with BGP
  tunnel1_inside_cidr = local.inside[each.key][0]
  tunnel2_inside_cidr = local.inside[each.key][1]
  tags                = { Name = "callops-vpn-to-azure-${each.key}" }
}

# Routes learned over BGP are propagated into the public route table automatically
resource "aws_vpn_gateway_route_propagation" "public" {
  vpn_gateway_id = aws_vpn_gateway.main.id
  route_table_id = data.aws_route_table.public.id
}

# Allow ping and the app port from Azure's private range
resource "aws_vpc_security_group_ingress_rule" "icmp_from_azure" {
  security_group_id = data.aws_security_group.app.id
  cidr_ipv4         = local.azure_cidr
  ip_protocol       = "icmp"
  from_port         = -1
  to_port           = -1
  description       = "Ping from Azure over VPN"
}

resource "aws_vpc_security_group_ingress_rule" "app_from_azure" {
  security_group_id = data.aws_security_group.app.id
  cidr_ipv4         = local.azure_cidr
  ip_protocol       = "tcp"
  from_port         = 8000
  to_port           = 8000
  description       = "App from Azure over VPN"
}

# ---------- Azure side: one local network gateway + connection per AWS tunnel ----------
resource "azurerm_local_network_gateway" "aws" {
  for_each            = local.tunnels
  name                = "callops-lng-aws-${each.key}"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  gateway_address     = each.value.n == 1 ? aws_vpn_connection.azure[each.value.inst].tunnel1_address : aws_vpn_connection.azure[each.value.inst].tunnel2_address
  tags                = local.tags

  bgp_settings {
    asn                 = local.aws_asn
    bgp_peering_address = each.value.aws_bgp
  }
}

resource "azurerm_virtual_network_gateway_connection" "aws" {
  for_each                   = local.tunnels
  name                       = "callops-conn-aws-${each.key}"
  location                   = data.azurerm_resource_group.main.location
  resource_group_name        = data.azurerm_resource_group.main.name
  type                       = "IPsec"
  virtual_network_gateway_id = azurerm_virtual_network_gateway.vpn.id
  local_network_gateway_id   = azurerm_local_network_gateway.aws[each.key].id
  shared_key                 = each.value.n == 1 ? aws_vpn_connection.azure[each.value.inst].tunnel1_preshared_key : aws_vpn_connection.azure[each.value.inst].tunnel2_preshared_key
  bgp_enabled                = true
  tags                       = local.tags

  # primary = instance 0's APIPA address, secondary = instance 1's, for this tunnel slot
  custom_bgp_addresses {
    primary   = each.value.az_primary
    secondary = each.value.az_secondary
  }
}