resource "azurerm_storage_account" "main" {
  name                     = "st${var.workload}${local.environment}${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = var.storage_replication_type
  tags                     = local.tags

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false # Entra ID sign-ins only
  default_to_oauth_authentication = true
  public_network_access           = var.storage_public_network_access
}
