output "fqdn" {
  value = azurerm_traffic_manager_profile.app.fqdn
}

output "url" {
  value = "http://${azurerm_traffic_manager_profile.app.fqdn}:8000/health"
}

output "aws_ip" {
  value = data.aws_instance.app.public_ip
}

output "azure_ip" {
  value = data.azurerm_public_ip.app.ip_address
}

output "aws_instance_id" {
  value = data.aws_instance.app.id
}

output "resource_group" {
  value = data.azurerm_resource_group.main.name
}
