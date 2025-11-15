# Before & After: Multi-Environment Management

## ❌ Before Workspaces: Separate Directories Approach

### Directory Structure

```
project/
├── environments/
│   ├── dev/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── terraform.tfvars
│   ├── staging/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── terraform.tfvars
│   └── prod/
│       ├── main.tf
│       ├── variables.tf
│       └── terraform.tfvars
```

### What You Had to Do

**1. Duplicate code across all environments:**

Each `main.tf` file contains the same resources:

```terraform
# environments/dev/main.tf
resource "azurerm_resource_group" "main" {
  name     = "rg-myapp-dev"
  location = "uksouth"
}

resource "azurerm_storage_account" "main" {
  name                     = "stmyappdev"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
}
```

```terraform
# environments/staging/main.tf
resource "azurerm_resource_group" "main" {
  name     = "rg-myapp-staging"  # Only difference!
  location = "uksouth"
}

resource "azurerm_storage_account" "main" {
  name                     = "stmyappstaging"  # Only difference!
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "GRS"  # Different replication
}
```

```terraform
# environments/prod/main.tf
# Same code again with minimal changes...
```

**2. Navigate between directories:**

```bash
cd environments/dev
terraform init
terraform apply

cd ../staging
terraform init
terraform apply

cd ../prod
terraform init
terraform apply
```

**3. Keep configurations in sync:**

When you need to add a new resource or fix a bug:

- Update `dev/main.tf`
- Copy changes to `staging/main.tf`
- Copy changes to `prod/main.tf`
- Hope you didn't miss anything or introduce inconsistencies

**Problems:**

- 🔴 Massive code duplication
- 🔴 Hard to maintain consistency
- 🔴 Bug fixes must be applied three times
- 🔴 Easy to introduce drift between environments
- 🔴 Difficult to see actual differences
- 🔴 More files = more confusion

---

## ✅ After Workspaces: Single Configuration Approach

### Directory Structure

```
project/
├── main.tf
├── variables.tf
├── outputs.tf
├── dev.tfvars
├── staging.tfvars
└── prod.tfvars
```

### What You Do Now

**1. Write configuration once:**

```terraform
# main.tf (ONE FILE for all environments!)
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${terraform.workspace}-${var.location_short}"
  location = var.location
  
  tags = {
    Environment = terraform.workspace
  }
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${terraform.workspace}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = var.storage_account_tier
  account_replication_type = var.storage_replication_type
}
```

**2. Define environment-specific values:**

```hcl
# dev.tfvars
storage_account_tier     = "Standard"
storage_replication_type = "LRS"
```

```hcl
# staging.tfvars
storage_account_tier     = "Standard"
storage_replication_type = "GRS"
```

```hcl
# prod.tfvars
storage_account_tier     = "Premium"
storage_replication_type = "GZRS"
```

**3. Deploy with workspace commands:**

```bash
# Initialise once
terraform init

# Deploy to dev
terraform workspace new dev
terraform apply -var-file="dev.tfvars"

# Deploy to staging
terraform workspace new staging
terraform apply -var-file="staging.tfvars"

# Deploy to prod
terraform workspace new prod
terraform apply -var-file="prod.tfvars"
```

**Benefits:**

- ✅ Single source of truth
- ✅ Easy to maintain and update
- ✅ Bug fixes applied once
- ✅ Clear differences (just compare tfvars files!)
- ✅ Separate state files prevent accidents
- ✅ Much simpler file structure

---

## 📊 Side-by-Side Comparison

| Aspect | Before (Separate Dirs) | After (Workspaces) |
|--------|----------------------|-------------------|
| **Files to maintain** | 3× main.tf, 3× variables.tf | 1× main.tf, 1× variables.tf |
| **Code duplication** | High | None |
| **Adding new resource** | Update 3 files | Update 1 file |
| **Fixing bugs** | Fix in 3 places | Fix in 1 place |
| **Seeing differences** | Compare 3 files | Compare 3 tfvars |
| **State isolation** | Yes | Yes |
| **Deployment** | `cd` + `apply` | `workspace select` + `apply` |
| **Consistency** | Hard to maintain | Enforced |
| **Learning curve** | Low | Medium |

---

## 🔄 Migration Example

### Before: Separate Directory Setup

```bash
# Your old structure
project/
├── dev/
│   ├── main.tf       (150 lines)
│   ├── variables.tf  (50 lines)
│   └── terraform.tfvars
├── staging/
│   ├── main.tf       (150 lines) # Duplicate!
│   ├── variables.tf  (50 lines)  # Duplicate!
│   └── terraform.tfvars
└── prod/
    ├── main.tf       (150 lines) # Duplicate!
    ├── variables.tf  (50 lines)  # Duplicate!
    └── terraform.tfvars

Total: 600 lines of configuration
```

### After: Workspace Setup

```bash
# Your new structure
project/
├── main.tf            (150 lines)
├── variables.tf       (50 lines)
├── outputs.tf         (30 lines)
├── dev.tfvars         (20 lines)
├── staging.tfvars     (20 lines)
└── prod.tfvars        (20 lines)

Total: 290 lines of configuration (52% reduction!)
```

---

## 💡 Real-World Example

### Scenario: Adding Application Insights

**Before Workspaces:**

1. Add to `dev/main.tf`:

```terraform
resource "azurerm_application_insights" "main" {
  name                = "ai-myapp-dev"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  application_type    = "web"
}
```

2. Copy to `staging/main.tf` (change name to `ai-myapp-staging`)
3. Copy to `prod/main.tf` (change name to `ai-myapp-prod`)
4. Test in dev
5. Test in staging
6. Test in prod

**Time: 15-20 minutes, Error-prone**

**After Workspaces:**

1. Add once to `main.tf`:

```terraform
resource "azurerm_application_insights" "main" {
  name                = "ai-${var.project_name}-${terraform.workspace}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  application_type    = "web"
}
```

2. Deploy to all environments:

```bash
terraform workspace select dev && terraform apply -var-file="dev.tfvars"
terraform workspace select staging && terraform apply -var-file="staging.tfvars"
terraform workspace select prod && terraform apply -var-file="prod.tfvars"
```

**Time: 5-7 minutes, Consistent and reliable**

---

## 🎯 The Transformation

### Before: Maintenance Nightmare

- 📝 Maintain 3 copies of the same code
- 🐛 Apply bug fixes 3 times
- 🔍 Hunt for differences across files
- ⚠️ Risk of configuration drift
- 📊 Difficult code reviews

### After: Maintenance Dream

- ✅ Maintain 1 configuration
- ✅ Apply fixes once
- ✅ Differences clear in tfvars
- ✅ Guaranteed consistency
- ✅ Simple code reviews

**Workspaces don't just save time - they fundamentally improve how you manage infrastructure!** 🚀
