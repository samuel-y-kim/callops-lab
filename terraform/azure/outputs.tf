output "app_url" {
  value = "http://${azurerm_public_ip.app.ip_address}:8000/health"
}
