output "aws_vault" {
  value = aws_backup_vault.main.name
}

output "aws_plan_id" {
  value = aws_backup_plan.daily.id
}

output "aws_backup_role_arn" {
  value = aws_iam_role.backup.arn
}

output "aws_protected_instance" {
  value = data.aws_instance.app.id
}

output "azure_vault" {
  value = azurerm_recovery_services_vault.main.name
}

output "azure_protected_vm" {
  value = data.azurerm_virtual_machine.app.name
}

output "azure_restore_staging_sa" {
  value = azurerm_storage_account.restore_staging.name
}
