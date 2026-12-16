output "pve_ip" {
  value = azurerm_network_interface.pve.private_ip_address
}

output "pve_ui" {
  value = "https://${azurerm_network_interface.pve.private_ip_address}:8006 (open from DCHOST01; user root, realm PAM)"
}

output "root_password" {
  value     = random_password.root.result
  sensitive = true
}
