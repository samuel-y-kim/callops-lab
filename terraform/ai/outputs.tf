output "endpoint" {
  value = azurerm_cognitive_account.openai.endpoint
}

output "deployment" {
  value = azurerm_cognitive_deployment.chat.name
}

output "key" {
  value     = azurerm_cognitive_account.openai.primary_access_key
  sensitive = true
}
