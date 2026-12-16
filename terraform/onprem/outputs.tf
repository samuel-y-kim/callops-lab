output "host_public_ip" {
  value = azurerm_public_ip.host.ip_address
}

output "rdp" {
  value = "mstsc /v:${azurerm_public_ip.host.ip_address}  (user: callopsadmin)"
}

output "admin_password" {
  value     = random_password.admin.result
  sensitive = true
}
