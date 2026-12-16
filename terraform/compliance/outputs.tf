output "azure_assignments" {
  value = [azurerm_resource_group_policy_assignment.nist.name, azurerm_resource_group_policy_assignment.iso.name]
}

output "aws_config_rules" {
  value = sort([for r in aws_config_config_rule.rules : r.name])
}
