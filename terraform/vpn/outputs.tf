output "azure_vpn_public_ip" {
  value = azurerm_public_ip.vpn.ip_address
}

output "aws_tunnel1_address" {
  value = aws_vpn_connection.azure.tunnel1_address
}

output "check_tunnel_status" {
  value = "aws ec2 describe-vpn-connections --vpn-connection-ids ${aws_vpn_connection.azure.id} --query 'VpnConnections[0].VgwTelemetry[*].[OutsideIpAddress,Status]' --output table"
}

output "check_bgp_azure" {
  value = "az network vnet-gateway list-bgp-peer-status -g ${data.azurerm_resource_group.main.name} -n ${azurerm_virtual_network_gateway.vpn.name} -o table"
}
