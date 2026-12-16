output "lb_ip" {
  value = azurerm_public_ip.lb.ip_address
}

output "lb_url" {
  description = "Ready ~5 minutes after apply (instances build the app on first boot)"
  value       = "http://${azurerm_public_ip.lb.ip_address}/health"
}

output "vmss_name" {
  value = azurerm_linux_virtual_machine_scale_set.app.name
}

output "resource_group" {
  value = data.azurerm_resource_group.main.name
}
