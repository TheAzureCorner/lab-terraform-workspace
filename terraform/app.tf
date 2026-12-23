resource "azurerm_service_plan" "main" {
  name                = "asp-${local.name_suffix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  tags                = local.tags
}

resource "azurerm_linux_web_app" "main" {
  name                = "app-${local.name_suffix}-${random_string.suffix.result}"
  location            = azurerm_service_plan.main.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.main.id
  tags                = local.tags

  https_only                                     = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  site_config {
    always_on = var.app_always_on

    application_stack {
      node_version = "24-lts"
    }
  }

  app_settings = {
    ENVIRONMENT          = local.environment
    STORAGE_ACCOUNT_NAME = azurerm_storage_account.main.name
  }

  lifecycle {
    precondition {
      condition     = !(var.app_always_on && contains(["F1", "D1"], var.app_service_sku))
      error_message = "app_always_on must be false on the Free and Shared plans (F1, D1)."
    }
  }
}
