output "app_service_plan_sku" {
  type        = string
  description = "App Service plan size for this workspace - compare it across dev, staging and prod."
  value       = azurerm_service_plan.main.sku_name
}

output "resource_group_name" {
  type        = string
  description = "Name of the resource group that contains this workspace's resources."
  value       = azurerm_resource_group.main.name
}

output "resource_group_portal_url" {
  type        = string
  description = "Direct Azure portal link to the resource group."
  value       = "https://portal.azure.com/#resource${azurerm_resource_group.main.id}"
}

output "storage_account_name" {
  type        = string
  description = "Name of the storage account."
  value       = azurerm_storage_account.main.name
}

output "web_app_url" {
  type        = string
  description = "URL of the web app."
  value       = "https://${azurerm_linux_web_app.main.default_hostname}"
}

output "workspace" {
  type        = string
  description = "The Terraform workspace these outputs belong to."
  value       = terraform.workspace
}
