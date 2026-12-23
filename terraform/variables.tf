variable "app_always_on" {
  type        = bool
  description = "Keep the web app loaded between requests. Must be false on the Free (F1) plan."
  default     = false
}

variable "app_service_sku" {
  type        = string
  description = "App Service plan size, e.g. F1 (free), B2 (basic), P1v3 (premium)."
  default     = "F1"
}

variable "environment" {
  type        = string
  description = "The environment this var file is for. Must match the selected workspace."
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "The environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  type        = string
  description = "Azure region for all resources."
  default     = "uksouth"
}

variable "storage_public_network_access" {
  type        = string
  description = "Whether the storage account can be reached from the internet: Enabled, Disabled or SecuredByPerimeter."
  default     = "Enabled"
  validation {
    condition     = contains(["Enabled", "Disabled", "SecuredByPerimeter"], var.storage_public_network_access)
    error_message = "Must be one of: Enabled, Disabled, SecuredByPerimeter."
  }
}

variable "storage_replication_type" {
  type        = string
  description = "How many copies of the data Azure keeps, and where: LRS, ZRS, GRS, RAGRS, GZRS or RAGZRS."
  default     = "LRS"
  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "RAGRS", "GZRS", "RAGZRS"], var.storage_replication_type)
    error_message = "Must be one of: LRS, ZRS, GRS, RAGRS, GZRS, RAGZRS."
  }
}

variable "workload" {
  type        = string
  description = "Short workload name, used in resource names and tags."
  default     = "tfworkspace"
  # Storage account names max out at 24 characters: st + workload + environment + 4.
  validation {
    condition     = can(regex("^[a-z0-9]{2,11}$", var.workload))
    error_message = "The workload name must be 2-11 lowercase letters or numbers."
  }
}
