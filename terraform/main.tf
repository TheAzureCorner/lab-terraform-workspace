# Storage account and web app names must be unique across all of Azure.
# Each workspace keeps its own suffix in its own state.
resource "random_string" "suffix" {
  length  = 4
  upper   = false
  special = false
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_suffix}"
  location = var.location
  tags     = local.tags

  # 🛡️ The workspace guard: stops prod.tfvars being applied in the dev workspace (and vice versa).
  lifecycle {
    precondition {
      condition     = terraform.workspace == var.environment
      error_message = "You're in the \"${terraform.workspace}\" workspace but the var file is for \"${var.environment}\". Run 'terraform workspace select ${var.environment}', or use -var-file=environments/${terraform.workspace}.tfvars."
    }
  }
}
