# H5: alert when the primary (AWS) endpoint goes offline, as seen by Traffic Manager's probes.
# Fires within a few minutes of the outage; the failover drill checks that it fired.
variable "alert_email" {
  description = "Where to email the alert. Leave empty to record the alert in Azure Monitor only."
  type        = string
  default     = ""
}

resource "azurerm_monitor_action_group" "ops" {
  name                = "callops-ops"
  resource_group_name = data.azurerm_resource_group.main.name
  short_name          = "callopsops"

  dynamic "email_receiver" {
    for_each = var.alert_email == "" ? [] : [var.alert_email]
    content {
      name                    = "on-call"
      email_address           = email_receiver.value
      use_common_alert_schema = true
    }
  }

  tags = local.az_tags
}

resource "azurerm_monitor_metric_alert" "primary_down" {
  name                = "callops-primary-endpoint-down"
  resource_group_name = data.azurerm_resource_group.main.name
  scopes              = [azurerm_traffic_manager_profile.app.id]
  description         = "AWS (primary) endpoint failed Traffic Manager health probes; traffic is on Azure."
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT1M"
  auto_mitigate       = true

  criteria {
    metric_namespace = "Microsoft.Network/trafficManagerProfiles"
    metric_name      = "ProbeAgentCurrentEndpointStateByProfileResourceId"
    aggregation      = "Maximum"
    operator         = "LessThan"
    threshold        = 1

    dimension {
      name     = "EndpointName"
      operator = "Include"
      values   = ["aws-primary"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.ops.id
  }

  tags = local.az_tags
}

output "alert_rule_id" {
  value = azurerm_monitor_metric_alert.primary_down.id
}
