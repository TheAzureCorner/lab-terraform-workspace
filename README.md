## 🌍 Terraform Workspaces: Multi-Environment Management Made Easy

Managing multiple environments (dev, staging, production) with Terraform can be challenging. Different approaches exist, but **Terraform Workspaces** offer an elegant solution for maintaining separate state files whilst using the same configuration code. Let me show you how to master workspace-based multi-environment deployments! 🎯

## 🏢 Real-World Scenarios: When to Use Workspaces

Workspaces are perfect for:

### 🔄 Multiple Environments from Single Codebase

You need to deploy identical infrastructure across dev, staging, and production with environment-specific configurations:

- **Consistent infrastructure patterns**: Same resources, different sizing/settings
- **Simplified maintenance**: One configuration to maintain, not three
- **Environment isolation**: Separate state files prevent cross-environment accidents
- **Quick environment spin-up**: Create new environments in minutes

### 💰 Cost Optimisation Per Environment

Different environments have different requirements and budgets:

- **Development**: Free/cheap SKUs, minimal redundancy
- **Staging**: Mid-tier SKUs, some redundancy for testing
- **Production**: Premium SKUs, full redundancy and availability

### 🧪 Testing Infrastructure Changes Safely

Test changes in dev workspace before promoting to production:

- **Risk mitigation**: Break dev, not prod
- **Validation workflow**: Dev ➡️ Staging ➡️ Prod progression
- **Rollback capability**: Each environment independent

## 😱 The Old Way: Multiple Directories or Repositories

Before using workspaces effectively, teams typically used one of these approaches:

### Approach 1: Separate Directories

```
terraform/
├── dev/
│   ├── main.tf
│   ├── variables.tf
│   └── terraform.tfvars
├── staging/
│   ├── main.tf      # Duplicate code!
│   ├── variables.tf # Duplicate code!
│   └── terraform.tfvars
└── prod/
    ├── main.tf      # Duplicate code!
    ├── variables.tf # Duplicate code!
    └── terraform.tfvars
```

**Problems:**

- 📝 Code duplication across environments
- 🔄 Difficult to keep configurations in sync
- 🐛 Bug fixes need to be applied to all environments
- 📊 Hard to see differences between environments

### Approach 2: Separate Repositories

```
terraform-dev/
terraform-staging/
terraform-prod/
```

**Problems:**

- 🔀 Even worse code duplication
- 🚀 Difficult to promote changes between environments
- 👥 Team collaboration challenges
- 📦 Repository sprawl

## ✨ The Workspace Way: One Codebase, Multiple States

With workspaces, you maintain **one configuration** with environment-specific variables:

```
terraform/
├── main.tf              # Single source of truth
├── variables.tf         # Variable definitions
├── outputs.tf           # Output definitions
├── dev.tfvars          # Dev-specific values
├── staging.tfvars      # Staging-specific values
└── prod.tfvars         # Prod-specific values
```

**Benefits:**

- ✅ Single codebase to maintain
- ✅ Separate state files per environment (isolated)
- ✅ Environment-specific configurations via tfvars files
- ✅ Easy to see differences between environments
- ✅ Consistent deployment patterns

## 🚀 How Terraform Workspaces Work

### The Default Workspace

Every Terraform configuration starts with a `default` workspace:

```bash
terraform workspace list
* default
```

### Creating New Workspaces

Create workspaces for each environment:

```bash
# Create dev workspace
terraform workspace new dev

# Create staging workspace
terraform workspace new staging

# Create prod workspace
terraform workspace new prod
```

### Switching Between Workspaces

```bash
# Switch to dev
terraform workspace select dev

# Check current workspace
terraform workspace show
# Output: dev

# List all workspaces
terraform workspace list
#   default
# * dev
#   prod
#   staging
```

### How State is Organised

Terraform stores each workspace's state separately:

```
terraform.tfstate.d/
├── dev/
│   └── terraform.tfstate
├── staging/
│   └── terraform.tfstate
└── prod/
    └── terraform.tfstate
```

## 📋 Step-by-Step: Deploy to Multiple Environments

### Step 1: Initialise Terraform

```bash
terraform init
```

### Step 2: Create Workspaces

```bash
terraform workspace new dev
terraform workspace new staging
terraform workspace new prod
```

### Step 3: Deploy to Development

```bash
# Switch to dev workspace
terraform workspace select dev

# Copy example file and customise if needed
cp dev.tfvars.example dev.tfvars

# Plan deployment
terraform plan -var-file="dev.tfvars"

# Apply configuration
terraform apply -var-file="dev.tfvars"
```

**Resources created in dev:**

- Resource Group: `rg-tfworkspace-dev-uks`
- Storage Account: `sttfworkspacedevuks` (Free tier, LRS)
- App Service Plan: `asp-tfworkspace-dev-uks` (F1)
- Web App: `app-tfworkspace-dev-uks`

### Step 4: Deploy to Staging

```bash
# Switch to staging workspace
terraform workspace select staging

# Use staging variables
cp staging.tfvars.example staging.tfvars

# Deploy
terraform apply -var-file="staging.tfvars"
```

**Resources created in staging:**

- Resource Group: `rg-tfworkspace-staging-uks`
- Storage Account: `sttfworkspacestaginguks` (Standard, GRS)
- App Service Plan: `asp-tfworkspace-staging-uks` (B2)
- Web App: `app-tfworkspace-staging-uks`

### Step 5: Deploy to Production

```bash
# Switch to prod workspace
terraform workspace select prod

# Use production variables
cp prod.tfvars.example prod.tfvars

# Review carefully!
terraform plan -var-file="prod.tfvars"

# Deploy to production
terraform apply -var-file="prod.tfvars"
```

**Resources created in prod:**

- Resource Group: `rg-tfworkspace-prod-uks`
- Storage Account: `sttfworkspaceproduks` (Premium, GZRS)
- App Service Plan: `asp-tfworkspace-prod-uks` (P1v2)
- Web App: `app-tfworkspace-prod-uks`

## 🎯 Using terraform.workspace in Configuration

The `terraform.workspace` variable contains the current workspace name:

```terraform
# Dynamic naming based on workspace
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${terraform.workspace}-${var.location_short}"
  location = var.location
  
  tags = {
    Environment = terraform.workspace
  }
}

# Conditional logic based on workspace
resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${terraform.workspace}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = var.storage_account_tier
  account_replication_type = var.storage_replication_type
  
  # Production-specific settings
  public_network_access_enabled = terraform.workspace == "prod" ? false : true
}
```

## 🔑 Environment-Specific Configuration

### Development (dev.tfvars)

```hcl
# Minimal resources for development
app_service_sku          = "F1"      # Free tier
storage_replication_type = "LRS"     # Locally redundant
app_always_on            = false     # Not needed
public_network_access_enabled = true # Open for testing
```

### Staging (staging.tfvars)

```hcl
# Mid-tier resources for staging
app_service_sku          = "B2"      # Basic tier
storage_replication_type = "GRS"     # Geo-redundant
app_always_on            = true      # Keep warm
public_network_access_enabled = true
```

### Production (prod.tfvars)

```hcl
# Production-grade resources
app_service_sku          = "P1v2"    # Premium tier
storage_replication_type = "GZRS"    # Zone + geo redundancy
app_always_on            = true      # Always on
public_network_access_enabled = false # Locked down
```

## 📚 Best Practices

### 1. **Never Use `default` Workspace** 🚫

Always create named workspaces. Keep `default` empty as a reminder.

```bash
# Bad ❌
terraform apply

# Good ✅
terraform workspace select dev
terraform apply -var-file="dev.tfvars"
```

### 2. **Include Workspace in Resource Names** 🏷️

Prevent naming conflicts across environments:

```terraform
name = "rg-${var.project_name}-${terraform.workspace}"
```

### 3. **Use Workspace-Specific Variable Files** 📄

Don't rely solely on `terraform.workspace` for configuration:

```bash
terraform apply -var-file="${terraform.workspace}.tfvars"
```

### 4. **Tag Everything with Workspace Name** 🏷️

Makes cost tracking and filtering easier:

```terraform
tags = {
  Environment = terraform.workspace
  ManagedBy   = "Terraform"
}
```

### 5. **Validate Workspace Before Dangerous Operations** ⚠️

Add safety checks for production:

```bash
# Check current workspace
terraform workspace show

# Confirm before destroying
if [ "$(terraform workspace show)" = "prod" ]; then
  read -p "You're about to destroy PRODUCTION! Continue? (yes/no) " -n 1 -r
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then exit 1; fi
fi
```

### 6. **Document Your Workspace Strategy** 📖

Create a README explaining:

- Workspace naming conventions
- Which tfvars file to use with each workspace
- Promotion process (dev → staging → prod)

### 7. **Use Remote State with Workspaces** ☁️

Store state in Azure Storage:

```terraform
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "tfstateaccount"
    container_name       = "tfstate"
    key                  = "workspaces.tfstate"
    # Workspace name is automatically appended to the key
  }
}
```

## ⚠️ When NOT to Use Workspaces

Workspaces aren't always the right solution:

### ❌ Completely Different Infrastructure Patterns

If your environments are fundamentally different, use separate configurations:

- Dev has 3 resources, prod has 30 resources
- Different Azure subscriptions with different networking
- Completely different application architectures

### ❌ Multiple Customers/Tenants

Don't use workspaces for multi-tenancy:

- Use separate Terraform configurations per tenant
- Different state backends per customer
- Workspace mixing could cause catastrophic data leaks

### ❌ Different Teams Managing Different Environments

If different teams own different environments:

- Use separate repositories with appropriate access controls
- Implement proper RBAC and approval processes
- Consider Terraform Cloud/Enterprise

## 🎯 The Bottom Line

Terraform Workspaces simplify multi-environment management by:

⚡ **Maintaining one codebase** instead of duplicating code across directories
✅ **Isolating state** so changes in dev don't affect prod
📊 **Making differences explicit** through environment-specific tfvars files
🚀 **Speeding up deployments** with consistent patterns across environments

Perfect for teams that need identical infrastructure patterns across environments with different sizing, security, or cost configurations.

---

## 📖 Quick Reference

### Workspace Commands

```bash
# List workspaces
terraform workspace list

# Show current workspace
terraform workspace show

# Create new workspace
terraform workspace new <name>

# Switch workspace
terraform workspace select <name>

# Delete workspace (must be empty)
terraform workspace delete <name>
```

### Typical Workflow

```bash
# Development
terraform workspace select dev
terraform plan -var-file="dev.tfvars"
terraform apply -var-file="dev.tfvars"

# Staging
terraform workspace select staging
terraform plan -var-file="staging.tfvars"
terraform apply -var-file="staging.tfvars"

# Production (with extra care!)
terraform workspace select prod
terraform plan -var-file="prod.tfvars" -out=prod.tfplan
# Review the plan carefully
terraform apply prod.tfplan
```

---

## 📎 Example Files

This repository includes:

- **[main.tf](./main.tf)** - Main Terraform configuration with workspace-aware naming
- **[variables.tf](./variables.tf)** - Variable definitions with sensible defaults
- **[outputs.tf](./outputs.tf)** - Outputs for each environment
- **[dev.tfvars.example](./dev.tfvars.example)** - Development environment configuration
- **[staging.tfvars.example](./staging.tfvars.example)** - Staging environment configuration
- **[prod.tfvars.example](./prod.tfvars.example)** - Production environment configuration

---

## 🔗 Additional Resources

- **[Terraform Workspaces Documentation](https://developer.hashicorp.com/terraform/language/state/workspaces)** - Official Terraform workspace documentation
- **[Terraform CLI Workspace Commands](https://developer.hashicorp.com/terraform/cli/workspaces)** - Complete workspace command reference
- **[Managing Multiple Environments](https://developer.hashicorp.com/terraform/tutorials/modules/organize-configuration)** - HashiCorp tutorial on environment management
- **[Terraform Best Practices](https://developer.hashicorp.com/terraform/cloud-docs/recommended-practices)** - Recommended practices for Terraform workflows
- **[Azure Naming Conventions](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)** - Microsoft's resource naming best practices

**Master workspaces, master multi-environment deployments!** 🎉
