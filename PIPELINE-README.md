# 🚀 Terraform Workspaces CI/CD Pipeline Guide

## Visual Workflow Overview

```mermaid
graph LR
    A[Developer Pushes to Main] --> B[GitHub Actions Triggered]
    B --> C[🔵 Dev Environment]
    C --> D{Auto Deploy}
    D --> E[✅ Dev Deployed]
    E --> F{Manual Approval}
    F -->|QA Approves| G[🟡 Staging Environment]
    G --> H[✅ Staging Deployed]
    H --> I{Manual Approval}
    I -->|Product Owner Approves| J[🔴 Production Environment]
    J --> K[✅ Production Deployed]
    
    style C fill:#4A90E2,color:#fff
    style G fill:#F5A623,color:#fff
    style J fill:#D0021B,color:#fff
```

## 🎯 Real-World Production Scenario

### The Business Context

You're managing infrastructure for an e-commerce application that processes payments. You need:

- **Dev**: Fast iterations for developers to test features
- **Staging**: QA team validates before production
- **Production**: Customer-facing, requires strict change control

### The Workspace Advantage

Instead of managing 3 separate repositories or directories:

❌ **Old Way**:

```
terraform-dev/
terraform-staging/
terraform-prod/
```

✅ **Workspace Way**:

```
terraform/
  ├── main.tf              (Same code for all!)
  ├── dev.tfvars.example
  ├── staging.tfvars.example
  └── prod.tfvars.example
```

---

## 🚨 About This Example Pipeline 🚨

> **📋 Important Note**
>
> The pipeline workflow file included in this repository is **an example for educational purposes**. It will not execute within this repository because:
>
> - The workflow demonstrates best practices and structure
> - It serves as a template to understand the deployment flow
> - You'll need to configure it with your own Azure credentials and settings
>
> **However, you can still explore it!**
>
> 1. Navigate to the **Actions** tab in your GitHub repository
> 2. Click on the workflow file (e.g., "Terraform Workspaces Deployment")
> 3. Explore the visual representation of the pipeline stages
> 4. See how the Dev → Staging → Production flow is structured
> 5. Review the approval gates and environment dependencies
>
> This provides valuable insight into how GitHub Actions visualises multi-stage deployments with approval workflows, helping you understand the deployment flow before implementing it in your own environment.

---

## 📋 Prerequisites

### 1. Azure Service Principal Setup

Create a Service Principal with Contributor access:

```bash
# Login to Azure
az login

# Create Service Principal
az ad sp create-for-rbac --name "terraform-deployer" \
  --role Contributor \
  --scopes /subscriptions/YOUR_SUBSCRIPTION_ID

# Output will show:
# {
#   "appId": "00000000-0000-0000-0000-000000000000",          # CLIENT_ID
#   "displayName": "terraform-deployer",
#   "password": "your-secret-password",                       # CLIENT_SECRET
#   "tenant": "11111111-1111-1111-1111-111111111111"          # TENANT_ID
# }
```

### 2. Configure GitHub Secrets

Navigate to: `Settings` → `Secrets and variables` → `Actions` → `New repository secret`

Add the following secrets:

| Secret Name | Value | Description |
|------------|-------|-------------|
| `AZURE_CLIENT_ID` | `appId` from above | Service Principal App ID |
| `AZURE_CLIENT_SECRET` | `password` from above | Service Principal Password |
| `AZURE_SUBSCRIPTION_ID` | Your subscription ID | Azure Subscription |
| `AZURE_TENANT_ID` | `tenant` from above | Azure AD Tenant ID |

### 3. Configure GitHub Environments with Approvals

#### Step-by-Step: Creating Protected Environments

1. **Navigate to Settings** → **Environments** → **New environment**

2. **Create Dev Environment**:
   - Name: `dev`
   - ✅ No protection rules (auto-deploy)
   - Click **Configure environment**

3. **Create Staging Environment**:
   - Name: `staging`
   - ✅ Enable **Required reviewers**
   - Add QA team members
   - Set **Wait timer**: 0 minutes (optional)
   - Click **Save protection rules**

4. **Create Production Environment**:
   - Name: `production`
   - ✅ Enable **Required reviewers**
   - Add: Product Owner, Tech Lead, Security Team
   - Set **Wait timer**: 5 minutes (cooling period)
   - ✅ Enable **Prevent self-review** (optional)
   - Click **Save protection rules**

---

## 🔄 Pipeline Flow Explained

### Stage 1: Development (Auto-Deploy)

```yaml
deploy-dev:
  name: Deploy to Dev
  runs-on: ubuntu-latest
  environment: dev  # No approval needed
```

**What Happens:**

1. ✅ Code pushed to `main` branch
2. ✅ Pipeline automatically triggers
3. ✅ Terraform selects/creates `dev` workspace
4. ✅ Applies configuration using `dev.tfvars.example`
5. ✅ Creates resources with `-dev` suffix

**Resources Created:**

```
rg-myapp-dev
st-myapp-dev
app-myapp-dev (Free/F1 tier)
```

**Timeline**: ~2-3 minutes

---

### Stage 2: Staging (QA Approval Required)

```yaml
deploy-staging:
  name: Deploy to Staging
  runs-on: ubuntu-latest
  needs: deploy-dev        # Waits for dev to succeed
  environment: staging     # Requires approval
```

**What Happens:**

1. ⏸️ **Pipeline pauses** after Dev succeeds
2. 📧 GitHub notifies QA team members
3. 👤 QA reviews dev deployment and test results
4. ✅ QA approves in GitHub UI
5. ✅ Terraform selects/creates `staging` workspace
6. ✅ Applies configuration using `staging.tfvars.example`

**Approval Screen Example:**

```
┌─────────────────────────────────────────┐
│ Review required                         │
│                                         │
│ deploy-staging is waiting for approval │
│ Environment: staging                    │
│                                         │
│ [Approve] [Reject]                      │
│                                         │
│ Comment: _____________________          │
└─────────────────────────────────────────┘
```

**Resources Created:**

```
rg-myapp-staging
st-myapp-staging
app-myapp-staging (Standard/B2 tier)
```

**Timeline**: Dev (3 min) + Approval (varies) + Deploy (3 min)

---

### Stage 3: Production (Leadership Approval Required)

```yaml
deploy-prod:
  name: Deploy to Production
  runs-on: ubuntu-latest
  needs: deploy-staging    # Waits for staging to succeed
  environment: production  # Requires multiple approvals
```

**What Happens:**

1. ⏸️ **Pipeline pauses** after Staging succeeds
2. ⏱️ **5-minute cooling period** (configured in environment)
3. 📧 GitHub notifies: Product Owner, Tech Lead, Security
4. 👥 **All required approvers** must approve
5. ✅ Terraform selects/creates `prod` workspace
6. ✅ Applies configuration using `prod.tfvars.example`

**Production Approval Checklist:**

- ✅ Staging validation completed
- ✅ Performance tests passed
- ✅ Security scan clean
- ✅ Rollback plan documented
- ✅ Change ticket approved

**Resources Created:**

```
rg-myapp-prod
st-myapp-prod
app-myapp-prod (Premium/P1v2 tier)
```

**Timeline**: Dev (3 min) + QA Approval + Staging (3 min) + Prod Approval + Production (4 min)

---

## 📊 Complete Deployment Visualisation

### Terraform State Isolation

Each workspace maintains its own state file:

```
.terraform/
  terraform.tfstate.d/
    ├── dev/
    │   └── terraform.tfstate      # Dev resources only
    ├── staging/
    │   └── terraform.tfstate      # Staging resources only
    └── prod/
        └── terraform.tfstate      # Production resources only
```

### Resource Naming Convention

The pipeline automatically creates environment-specific resources:

```hcl
# In main.tf
resource "azurerm_resource_group" "main" {
  name     = "rg-myapp-${terraform.workspace}"
  location = var.location
}
```

**Result:**

| Workspace | Resource Group Name | App Service Plan | Storage Account |
|-----------|---------------------|------------------|-----------------|
| `dev` | `rg-myapp-dev` | `Free (F1)` | `stmyappdev` |
| `staging` | `rg-myapp-staging` | `Standard (B2)` | `stmyappstaging` |
| `prod` | `rg-myapp-prod` | `Premium (P1v2)` | `stmyappprod` |

---

## 🎬 Step-by-Step: Your First Deployment

### Day 1: Initial Setup

**1. Fork/Clone this repository**

```bash
git clone https://github.com/yourusername/terraform-workspaces.git
cd terraform-workspaces
```

**2. Configure your variable files**

```bash
# Copy examples and customise
cp dev.tfvars.example dev.tfvars
cp staging.tfvars.example staging.tfvars
cp prod.tfvars.example prod.tfvars

# Edit with your values
code dev.tfvars
```

**3. Test locally (optional)**

```bash
# Initialise Terraform
terraform init

# Create and select dev workspace
terraform workspace new dev
terraform workspace select dev

# Plan with dev variables
terraform plan -var-file="dev.tfvars"
```

**4. Push to GitHub**

```bash
git add .
git commit -m "Initial Terraform workspace setup"
git push origin main
```

### What Happens Next

#### Minute 0-3: Dev Deployment

```
[12:00:00] 🔵 GitHub Actions triggered
[12:00:15] ✅ Terraform initialised
[12:00:30] ✅ Dev workspace selected
[12:01:00] ✅ Terraform plan created (15 resources)
[12:02:30] ✅ Dev environment deployed
```

**GitHub Actions Log:**

```
Run terraform workspace select dev || terraform workspace new dev
Switched to workspace "dev"

Run terraform apply -auto-approve tfplan-dev
azurerm_resource_group.main: Creating...
azurerm_resource_group.main: Creation complete after 2s
azurerm_storage_account.main: Creating...
...
Apply complete! Resources: 15 added, 0 changed, 0 destroyed.
```

#### Minute 3: Waiting for QA Approval

**QA Team Receives Notification:**

```
📧 Email Subject: "Review required for deploy-staging"

Hi @qa-team,

The deployment to staging requires your approval.

Review the changes:
- Commit: feat: add payment processing (abc123)
- Author: John Doe
- Dev Deployment: ✅ Successful
- Tests: ✅ 127 passing

[Review Deployment] [View Logs]
```

**QA Validates:**

1. Opens dev environment: `https://app-myapp-dev.azurewebsites.net`
2. Runs smoke tests
3. Checks logs in Application Insights
4. Reviews Terraform plan for staging

**QA Approves:**

```
Comment: "Smoke tests passed. Payment flow validated."
[Approve] ✅
```

#### Minute 10-13: Staging Deployment

```
[12:10:00] 🟡 Staging deployment started
[12:10:15] ✅ Terraform initialised
[12:10:30] ✅ Staging workspace selected
[12:11:00] ✅ Terraform plan created (15 resources)
[12:12:30] ✅ Staging environment deployed
```

#### Minute 13: Waiting for Production Approval

**Leadership Receives Notification:**

```
📧 Email Subject: "PRODUCTION deployment requires approval"

Hi @product-owner @tech-lead @security,

Critical: Production deployment is pending your approval.

Change Summary:
- Feature: Payment processing enhancement
- Staging Validation: ✅ Complete
- Load Tests: ✅ 10,000 req/s sustained
- Security Scan: ✅ No vulnerabilities

This deployment will affect 50,000+ active users.

[Review Changes] [Approve/Reject]
```

**Required Approvers (All must approve):**

1. ✅ Product Owner: "Business requirements met"
2. ✅ Tech Lead: "Architecture review complete"
3. ✅ Security: "Security scan passed"

#### Minute 23-27: Production Deployment

```
[12:23:00] 🔴 Production deployment started
[12:23:00] ⏱️  5-minute cooling period elapsed
[12:23:15] ✅ All approvals received
[12:23:30] ✅ Terraform initialised
[12:24:00] ✅ Production workspace selected
[12:25:00] ✅ Terraform plan created (15 resources)
[12:26:30] ✅ Production environment deployed
[12:27:00] 🎉 DEPLOYMENT COMPLETE
```

---

## 🛠️ Common Operations

### Viewing Pipeline Status

1. Navigate to **Actions** tab in GitHub
2. Click on the latest workflow run
3. View the deployment graph:

```
✅ deploy-dev (2m 34s)
   ↓
⏸️  deploy-staging (Waiting for approval)
   ↓
⏸️  deploy-prod (Not started)
```

### Manual Deployment Trigger

Sometimes you need to redeploy without code changes:

1. Go to **Actions** → **Terraform Workspaces Deployment**
2. Click **Run workflow**
3. Select branch: `main`
4. Click **Run workflow**

### Approving Deployments

**As a Reviewer:**

1. Navigate to **Actions** → Select the workflow run
2. Click **Review deployments**
3. Select environment(s) to approve: `☑ staging` `☑ production`
4. Add comment: `"Load tests passed - approved for production"`
5. Click **Approve and deploy**

### Rolling Back a Deployment

If production deployment fails or issues are detected:

**Option 1: Revert via Git**

```bash
# Revert the problematic commit
git revert HEAD
git push origin main

# Pipeline will automatically deploy the previous version
```

**Option 2: Manual Rollback via Terraform**

```bash
# Select production workspace
terraform workspace select prod

# Target specific resource to replace
terraform apply -var-file="prod.tfvars" -replace=azurerm_app_service.main
```

---

## 📈 Monitoring Deployments

### GitHub Actions Dashboard

```
Recent workflow runs:
┌────────────────────────────────────────────────────────┐
│ ✅ Deploy to all environments          #42  main  5m   │
│ ✅ Deploy to all environments          #41  main  7m   │
│ ❌ Deploy to all environments          #40  main  3m   │
│ ✅ Deploy to all environments          #39  main  6m   │
└────────────────────────────────────────────────────────┘
```

### Azure Resource Validation

After deployment, verify in Azure Portal:

```bash
# List all resource groups by workspace
az group list --query "[?contains(name, 'myapp')].{Name:name, Location:location}" -o table

# Expected Output:
Name                Location
------------------  ----------
rg-myapp-dev        eastus
rg-myapp-staging    eastus
rg-myapp-prod       eastus
```

### Terraform State Verification

```bash
# Check current workspace
terraform workspace list

# Output:
  default
  dev
  staging
* prod

# Show resources in current workspace
terraform state list
```

---

## 🔐 Security Best Practices

### 1. Least Privilege Access

```yaml
# Service Principal should have minimal permissions
# Instead of Contributor on subscription, use:
# - Contributor on specific resource groups
# - Or custom role with only required permissions
```

### 2. Separate Service Principals (Advanced)

For enhanced security, use different credentials per environment:

```yaml
# .github/workflows/terraform-deploy.yml
jobs:
  deploy-dev:
    environment: dev
    env:
      ARM_CLIENT_ID: ${{ secrets.DEV_AZURE_CLIENT_ID }}
      ARM_CLIENT_SECRET: ${{ secrets.DEV_AZURE_CLIENT_SECRET }}
  
  deploy-prod:
    environment: production
    env:
      ARM_CLIENT_ID: ${{ secrets.PROD_AZURE_CLIENT_ID }}
      ARM_CLIENT_SECRET: ${{ secrets.PROD_AZURE_CLIENT_SECRET }}
```

### 3. State File Backend

**⚠️ Important**: Don't use local state in production!

Configure remote backend in `main.tf`:

```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "sttfstate"
    container_name       = "tfstate"
    key                  = "workspaces.tfstate"
  }
}
```

---

## 🚨 Troubleshooting

### Issue: Pipeline Stuck on "Waiting for approval"

**Cause**: No reviewers configured for the environment

**Solution**:

1. Go to **Settings** → **Environments** → Select environment
2. Add **Required reviewers**
3. Save protection rules
4. Re-run the workflow

---

### Issue: "Error acquiring the state lock"

**Cause**: Another pipeline run is in progress

**Solution**:

```bash
# Cancel conflicting workflow in GitHub Actions UI
# Or force unlock (use with caution)
terraform workspace select <env>
terraform force-unlock <LOCK_ID>
```

---

### Issue: "Workspace does not exist"

**Cause**: First-time deployment or state corruption

**Solution**:

```bash
# The pipeline handles this automatically with:
terraform workspace select dev || terraform workspace new dev
```

---

### Issue: Different Resources Than Expected

**Cause**: Wrong workspace selected

**Solution**:

```bash
# Always verify current workspace
terraform workspace show

# Switch to correct workspace
terraform workspace select prod
```

---

## 📚 Additional Resources

- [Terraform Workspaces Documentation](https://www.terraform.io/docs/language/state/workspaces.html)
- [GitHub Actions Environments](https://docs.github.com/en/actions/deployment/targeting-different-environments)
- [Azure Service Principal Setup](https://learn.microsoft.com/en-us/azure/developer/terraform/authenticate-to-azure)

---

## 🎓 Key Takeaways

### For Developers

✅ Push to `main` → Dev deploys automatically  
✅ Same code deploys to all environments  
✅ Environment-specific configs via `.tfvars` files  

### For QA Teams

✅ Automatic notifications when staging is ready  
✅ Review dev results before approving staging  
✅ Simple one-click approval process  

### For Operations/Leadership

✅ Full audit trail of who approved what  
✅ Cooling periods prevent rushed deployments  
✅ Multiple approvers for production safety  
✅ Easy rollback via Git revert  

---

## 🎯 Success Metrics

After implementing this pipeline, expect:

| Metric | Before | After | Improvement |
|--------|--------|-------|-------------|
| Deployment Time | 45 min | 15 min | **67% faster** |
| Human Errors | 5/month | 0/month | **100% reduction** |
| Rollback Time | 30 min | 5 min | **83% faster** |
| Approval Tracking | Email chains | Built-in audit | **100% traceable** |

---

## ⚠️ Important Notice: Lab Environment Only

> **🎓 Educational Purpose**
>
> This pipeline is designed **exclusively for laboratory and learning purposes** to develop your understanding of:
>
> - Terraform Workspaces for multi-environment management
> - GitHub Actions CI/CD pipelines
> - Infrastructure as Code (IaC) best practices
> - DevOps workflow patterns
>
> **🚫 NOT FOR PRODUCTION USE**
>
> This lab environment is intentionally simplified for learning. Before considering production deployment, you **must** implement:
>
> ### Critical Production Requirements
>
> 1. **State Management**:
>    - Configure remote state backend (Azure Storage with encryption)
>    - Implement state locking mechanisms
>    - Enable versioning and backup strategies
>
> 2. **Security Enhancements**:
>    - Rotate Service Principal credentials regularly
>    - Implement least-privilege RBAC policies
>    - Enable Azure Private Endpoints
>    - Add network security groups and firewall rules
>    - Implement secret scanning and vulnerability assessments
>
> 3. **Compliance & Governance**:
>    - Add Azure Policy enforcement
>    - Implement compliance scanning (CIS benchmarks)
>    - Enable audit logging and monitoring
>    - Configure cost management and budgets
>
> 4. **Resilience & Recovery**:
>    - Implement proper backup and disaster recovery
>    - Add automated testing (unit, integration, security)
>    - Configure monitoring and alerting
>    - Document and test rollback procedures
>
> 5. **Pipeline Hardening**:
>    - Add manual approval gates with proper authorisation
>    - Implement drift detection
>    - Add plan validation and cost estimation
>    - Configure branch protection rules
>    - Enable workflow concurrency controls
>
> **Use this lab to upskill your knowledge and experiment safely. Always engage your security and operations teams before deploying infrastructure to production environments.**

---

**Ready to deploy in your lab environment?** Follow the setup steps above and push your first change! 🚀
