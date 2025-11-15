terraform {
  required_version = ">= 1.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {}
}

# Resource Group - name varies by workspace/environment
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${terraform.workspace}-${var.location_short}"
  location = var.location

  tags = merge(
    var.common_tags,
    {
      Environment = terraform.workspace
      ManagedBy   = "Terraform"
      Workspace   = terraform.workspace
    }
  )
}

# Storage Account - configuration varies by environment
resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${terraform.workspace}${var.location_short}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = var.storage_account_tier
  account_replication_type = var.storage_replication_type

  # Production gets additional security features
  min_tls_version                 = var.min_tls_version
  https_traffic_only_enabled      = true
  public_network_access_enabled   = var.public_network_access_enabled
  allow_nested_items_to_be_public = var.allow_public_access

  tags = merge(
    var.common_tags,
    {
      Environment = terraform.workspace
      ManagedBy   = "Terraform"
    }
  )
}

# App Service Plan - size varies by environment
resource "azurerm_service_plan" "main" {
  name                = "asp-${var.project_name}-${terraform.workspace}-${var.location_short}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku

  tags = merge(
    var.common_tags,
    {
      Environment = terraform.workspace
      ManagedBy   = "Terraform"
    }
  )
}

# Linux Web App
resource "azurerm_linux_web_app" "main" {
  name                = "app-${var.project_name}-${terraform.workspace}-${var.location_short}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.main.id

  site_config {
    always_on = var.app_always_on

    application_stack {
      node_version = "18-lts"
    }
  }

  app_settings = {
    "ENVIRONMENT"          = terraform.workspace
    "STORAGE_ACCOUNT_NAME" = azurerm_storage_account.main.name
  }

  tags = merge(
    var.common_tags,
    {
      Environment = terraform.workspace
      ManagedBy   = "Terraform"
    }
  )
}
