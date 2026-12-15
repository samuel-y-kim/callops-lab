# Phase 9: site-to-site IPsec VPN between the AWS VPC (10.20.0.0/16) and the Azure VNet (10.30.0.0/16).
# Apply AFTER terraform/aws and terraform/azure. Destroy this FIRST.
# Build order (Terraform works it out from references):
#   Azure GatewaySubnet + public IP -> Azure VPN gateway (30-45 min)
#   -> AWS customer gateway (points at Azure's public IP) -> AWS VPN gateway + VPN connection
#   -> Azure local network gateway (points at AWS tunnel 1) -> Azure connection (shared key from AWS)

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
  # BGP: private ASNs + link-local (APIPA) tunnel addresses
  aws_asn        = 64512
  azure_asn      = 65515
  tunnel1_inside = "169.254.21.0/30"
  aws_bgp_ip     = "169.254.21.1"
  azure_bgp_ip   = "169.254.21.2"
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

# ---------- Azure side: gateway ----------
resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet" # Azure requires exactly this name
  resource_group_name  = data.azurerm_resource_group.main.name
  virtual_network_name = data.azurerm_virtual_network.main.name
  address_prefixes     = ["10.30.255.0/27"]
}

resource "azurerm_public_ip" "vpn" {
  name                = "callops-vpn-pip"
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
  active_active       = false
  bgp_enabled         = true

  bgp_settings {
    asn = local.azure_asn
    peering_addresses {
      ip_configuration_name = "vnetGatewayConfig"
      apipa_addresses       = [local.azure_bgp_ip]
    }
  }

  ip_configuration {
    name                          = "vnetGatewayConfig"
    public_ip_address_id          = azurerm_public_ip.vpn.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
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
  bgp_asn    = local.azure_asn
  ip_address = azurerm_public_ip.vpn.ip_address
  type       = "ipsec.1"
  tags       = { Name = "callops-cgw-azure" }

  depends_on = [azurerm_virtual_network_gateway.vpn]
}

resource "aws_vpn_connection" "azure" {
  vpn_gateway_id      = aws_vpn_gateway.main.id
  customer_gateway_id = aws_customer_gateway.azure.id
  type                = "ipsec.1"
  static_routes_only  = false # dynamic routing with BGP
  tunnel1_inside_cidr = local.tunnel1_inside
  tags                = { Name = "callops-vpn-to-azure" }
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

# ---------- Azure side: point at AWS tunnel 1 ----------
resource "azurerm_local_network_gateway" "aws" {
  name                = "callops-lng-aws"
  location            = data.azurerm_resource_group.main.location
  resource_group_name = data.azurerm_resource_group.main.name
  gateway_address     = aws_vpn_connection.azure.tunnel1_address
  tags                = local.tags

  bgp_settings {
    asn                 = local.aws_asn
    bgp_peering_address = local.aws_bgp_ip
  }
}

resource "azurerm_virtual_network_gateway_connection" "aws" {
  name                       = "callops-conn-aws"
  location                   = data.azurerm_resource_group.main.location
  resource_group_name        = data.azurerm_resource_group.main.name
  type                       = "IPsec"
  virtual_network_gateway_id = azurerm_virtual_network_gateway.vpn.id
  local_network_gateway_id   = azurerm_local_network_gateway.aws.id
  shared_key                 = aws_vpn_connection.azure.tunnel1_preshared_key
  bgp_enabled                = true
  tags                       = local.tags

  custom_bgp_addresses {
    primary = local.azure_bgp_ip
  }
}
