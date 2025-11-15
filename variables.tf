# Project Configuration
variable "project_name" {
  description = "Project name used in resource naming"
  type        = string
  default     = "tfworkspace"
}

variable "location" {
  description = "Azure region where resources will be created"
  type        = string
  default     = "uksouth"
}

variable "location_short" {
  description = "Short name for Azure region"
  type        = string
  default     = "uks"
}

# Storage Account Configuration
variable "storage_account_tier" {
  description = "Storage account tier"
  type        = string
  default     = "Standard"
}

variable "storage_replication_type" {
  description = "Storage account replication type"
  type        = string
  default     = "LRS"
}

variable "min_tls_version" {
  description = "Minimum TLS version for storage account"
  type        = string
  default     = "TLS1_2"
}

variable "public_network_access_enabled" {
  description = "Enable public network access to storage account"
  type        = bool
  default     = true
}

variable "allow_public_access" {
  description = "Allow public access to blobs"
  type        = bool
  default     = false
}

# App Service Configuration
variable "app_service_sku" {
  description = "App Service Plan SKU"
  type        = string
  default     = "B1"
}

variable "app_always_on" {
  description = "Enable Always On for App Service"
  type        = bool
  default     = false
}

# Tags
variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project    = "Terraform Workspaces Lab"
    ManagedBy  = "Terraform"
    Repository = "lab-terraform-workspaces"
  }
}
