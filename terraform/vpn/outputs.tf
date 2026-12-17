output "azure_vpn_public_ips" {
  value = { for k, p in azurerm_public_ip.vpn : k => p.ip_address }
}

output "aws_vpn_connection_ids" {
  value = { for k, c in aws_vpn_connection.azure : k => c.id }
}

output "check_tunnel_status" {
  value = "aws ec2 describe-vpn-connections --vpn-connection-ids ${join(" ", [for c in aws_vpn_connection.azure : c.id])} --query 'VpnConnections[].VgwTelemetry[].[OutsideIpAddress,Status]' --output table"
}

output "check_bgp_azure" {
  value = "az network vnet-gateway list-bgp-peer-status -g ${data.azurerm_resource_group.main.name} -n ${azurerm_virtual_network_gateway.vpn.name} -o table"
}