# 🗂️ Terraform Workspaces

[![Terraform Workspaces CI/CD](https://github.com/TheAzureCorner/lab-terraform-workspace/actions/workflows/deploy.yml/badge.svg)](https://github.com/TheAzureCorner/lab-terraform-workspace/actions/workflows/deploy.yml)
![Terraform](https://img.shields.io/badge/Terraform-1.17-7B42BC?logo=terraform&logoColor=white)
![AzureRM](https://img.shields.io/badge/azurerm-5.x-0078D4?logo=microsoftazure&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-OIDC-2088FF?logo=githubactions&logoColor=white)

**One codebase, three environments.** You'll deploy the same app to **dev**, **staging** and **prod** with **Terraform workspaces**. You start on your own machine, move your state into Azure, and then let a pipeline promote each change from dev to prod, with a human approval before staging and before prod.

> [!NOTE]
> New to pipelines? Do [My First Pipeline](https://github.com/TheAzureCorner/lab-terraform-myfirstpipeline) first. This lab uses the same setup and adds workspaces on top.

---

## 🎯 What you'll learn

- **Workspaces** - one configuration, a separate state per environment
- **Swapping var files** - `environments/<workspace>.tfvars` is the *only* difference between dev and prod
- **Local → remote** - start with local state, then migrate every workspace into Azure with one command
- **Promotion** - the same commit goes dev → staging → prod, with an approval at each gate
- **Guard rails** - a precondition that stops you applying prod's settings in the dev workspace

---

## 🏗️ What gets deployed

```mermaid
flowchart LR
    C["terraform/<br/>one codebase"]

    C -->|"workspace dev<br/>+ dev.tfvars"| D
    C -->|"workspace staging<br/>+ staging.tfvars"| S
    C -->|"workspace prod<br/>+ prod.tfvars"| P

    subgraph D["🔵 rg-tfworkspace-dev"]
        D1["App Service F1 (free)<br/>Storage LRS"]
    end
    subgraph S["🟡 rg-tfworkspace-staging"]
        S1["App Service B2<br/>Storage GRS"]
    end
    subgraph P["🔴 rg-tfworkspace-prod"]
        P1["App Service P1v3<br/>Storage GZRS, no public access"]
    end

    classDef dev fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef staging fill:#fef9c3,stroke:#ca8a04,color:#713f12
    classDef prod fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    class D1 dev
    class S1 staging
    class P1 prod
```

Each environment gets a Linux web app (Node 24), its App Service plan and a storage account, all in their own resource group. Same resources, different **sizes and security** - and every difference lives in one small file per environment in [terraform/environments/](terraform/environments).

---

## 🔄 How the pipeline works

```mermaid
flowchart LR
    A["Pull<br/>request"] --> B["CI: check"]
    B --> C["CI: plan<br/>dev + staging + prod"]
    C --> D["Merge<br/>to main"]
    D --> E["🔵 dev<br/>deploys"]
    E --> F{"Approve<br/>staging?"}
    F -->|Yes| G["🟡 staging<br/>deploys"]
    G --> H{"Approve<br/>prod?"}
    H -->|Yes| I["🔴 prod<br/>deploys"]

    classDef ci fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef cd fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef gate fill:#fef9c3,stroke:#ca8a04,color:#713f12
    class B,C ci
    class E,G,I cd
    class F,H gate
```

- Pull requests **never** deploy - they show what would change in **all three** workspaces.
- Merging to `main` deploys dev straight away, then **waits for you** before staging and again before prod.
- Each deploy applies the **exact plan you reviewed**. Curious how? Read the [pipeline deep dive](docs/pipeline.md).

---

## 💷 What it costs

| Resource | Approx. UK South price |
| --- | --- |
| 🔵 dev - App Service F1 | free |
| 🟡 staging - App Service B2 (Linux) | £0.03 / hour |
| 🔴 prod - App Service P1v3 (Linux) | £0.13 / hour |
| Storage accounts, state storage | pennies / day |
| **Total with all three deployed** | **≈ £0.16 / hour (≈ £4 / day)** |

> [!WARNING]
> Staging and prod cost money while they exist. **Destroy the lab at the end of every session** (step 7 below).

---

## ✅ Prerequisites

| You need | Get it |
| --- | --- |
| Azure subscription where you're **Owner** | A free or pay-as-you-go subscription works |
| GitHub account | [Fork this repo](https://github.com/TheAzureCorner/lab-terraform-workspace/fork) and keep it **public** (private repos need GitHub Pro for approvals) |
| PowerShell 7, Azure CLI, GitHub CLI, Git, Terraform 1.17 | Windows: `winget install Microsoft.PowerShell Microsoft.AzureCLI GitHub.cli Git.Git Hashicorp.Terraform` <br> macOS: `brew install powershell azure-cli gh git hashicorp/tap/terraform` |

> [!TIP]
> No installs allowed? [Azure Cloud Shell](https://shell.azure.com) (PowerShell mode) has everything ready to go.

---

## ⚡ Quick start

### 1. Clone your fork

```powershell
git clone https://github.com/<you>/lab-terraform-workspace.git
cd lab-terraform-workspace
```

### 2. Run the setup script

```powershell
az login
gh auth login
./scripts/bootstrap.ps1
```

It creates the state storage and pipeline identity in Azure, gives *you* access to the state, creates the `dev`, `staging` and `prod` environments in GitHub, and updates `terraform/backend.tf`. Want to know what it does? See [docs/setup.md](docs/setup.md).

### 3. Follow the walkthrough below

---

## 🧭 Walkthrough

### 1️⃣ Workspaces on your machine

Start simple: state stays on your laptop. The override file swaps the Azure backend for a local one, and it's git-ignored, so it never reaches the pipeline.

```powershell
cd terraform
Copy-Item local_override.tf.example local_override.tf
terraform init
```

Create a workspace per environment, then deploy **dev**:

```powershell
terraform workspace new dev
terraform workspace new staging
terraform workspace new prod
terraform workspace select dev

terraform plan  -var-file=environments/dev.tfvars
terraform apply -var-file=environments/dev.tfvars
```

1. Run `terraform workspace list` - the `*` shows where you are.
2. Look in `terraform.tfstate.d/` - one folder per workspace, and only `dev` has resources in it.
3. Open the `web_app_url` output. That's dev, running on the free plan.

Now try to make a mistake - plan **prod's** settings while you're still in **dev**:

```powershell
terraform plan -var-file=environments/prod.tfvars
```

The **workspace guard** in [main.tf](terraform/main.tf) stops it: *You're in the "dev" workspace but the var file is for "prod"*. Without it, you'd have just planned to turn dev into a premium, locked-down prod copy.

### 2️⃣ Move your workspaces into Azure

Local state is fine for one person, but a pipeline runs on a fresh machine every time - it would forget everything. Move the state into the storage account the setup script created:

```powershell
Remove-Item local_override.tf
terraform init -migrate-state
```

Terraform asks **"Do you want to migrate all workspaces to azurerm?"** - type `yes`. Then check:

```powershell
terraform workspace list   # the same dev, staging and prod
terraform state list       # dev's resources, now read from Azure

$sa = Select-String -Path backend.tf -Pattern 'storage_account_name\s*=\s*"(.+)"' | ForEach-Object { $_.Matches.Groups[1].Value }
az storage blob list --account-name $sa -c tfstate --auth-mode login --query "[].name" -o tsv
```

Each workspace is its own blob, named `workspaces.tfstateenv:<workspace>` - so dev's state is `workspaces.tfstateenv:dev`. Delete the old `terraform.tfstate.d/` folder - Azure is the source of truth now.

### 3️⃣ Open a pull request (CI)

The setup script changed `terraform/backend.tf`. Ship it the proper way - on a branch:

```powershell
cd ..
git switch -c configure-backend
git add terraform/backend.tf
git commit -m "Point Terraform at remote state"
git push -u origin configure-backend
```

Open a pull request on GitHub. **CI - Check** runs, then three **CI - Plan** jobs - one per workspace.

1. Open the **dev** plan summary: `No changes.` The pipeline picked up exactly where your laptop left off, because it reads the same state.
2. Open **staging** and **prod**: `Plan: 5 to add` - same resources, different sizes.
3. Notice there are no deploy jobs - pull requests never change Azure.

### 4️⃣ Merge and promote (CD)

Merge the pull request, then open the **Actions** tab.

1. **🔵 dev** plans and deploys straight away - nothing to do.
2. **🟡 staging** plans, then shows **Waiting for review**. Read its plan, then **Review deployments** → tick `staging` → **Approve and deploy**.
3. **🔴 prod** does the same. Approve it.

Compare the `app_service_plan_sku` output in each deploy summary: `F1`, `B2`, `P1v3`. **One codebase, three environments.**

### 5️⃣ Make a change

**Change one environment.** Edit [staging.tfvars](terraform/environments/staging.tfvars) and set `app_service_sku = "B1"`. Open a pull request: the staging plan shows `~ update in-place`, while dev and prod say `No changes`. That's the var-file swap at work.

**Change every environment.** Add yourself as `owner` in [terraform/locals.tf](terraform/locals.tf):

```hcl
  tags = {
    environment = local.environment
    managed_by  = "terraform"
    owner       = "your-name"
    workload    = var.workload
    workspace   = terraform.workspace
  }
```

Now all three plans show the tag. Merge, then promote it through dev, staging and prod. **That's promotion.**

### 6️⃣ Break things on purpose

| Try this | What catches it |
| --- | --- |
| In the `dev` workspace, plan with `-var-file=environments/prod.tfvars` | The **workspace guard** in [main.tf](terraform/main.tf) |
| `terraform workspace select default`, then plan with `dev.tfvars` | The **workspace guard** - `default` isn't an environment |
| Set `app_always_on = true` in `dev.tfvars` | A **precondition** in [app.tf](terraform/app.tf) - the free plan can't do it |
| Set `workload = "TF-Workspace"` in `variables.tf` | **Variable validation** - lowercase only |
| Add random spaces to `terraform/main.tf` | **Check formatting** fails. Fix with `terraform -chdir=terraform fmt` |
| Click **Reject** on staging | Nothing is deployed to staging **or** prod |

### 7️⃣ Clean up

1. **Actions** → **Terraform Workspaces CI/CD** → **Run workflow** → tick **Destroy all lab resources** → **Run**.
2. dev is destroyed straight away. Approve staging, then prod - destroying needs approval too.
3. Finished with the lab for good? Remove the setup as well:

```powershell
./scripts/bootstrap.ps1 -Remove
```

---

## 📁 Repository layout

```text
.
├── .github/
│   ├── workflows/
│   │   ├── deploy.yml           the CI/CD pipeline: check, plan, promote
│   │   └── workspace.yml        plan + deploy for ONE workspace (reused 3 times)
│   └── dependabot.yml           keeps versions up to date
├── docs/
│   ├── setup.md                 what the setup script does
│   ├── workspaces.md            workspaces explained, and when not to use them
│   └── pipeline.md              the pipeline, line by line
├── scripts/
│   └── bootstrap.ps1            one-off Azure + GitHub setup
├── terraform/
│   ├── environments/
│   │   ├── dev.tfvars           🔵 what makes dev, dev
│   │   ├── staging.tfvars       🟡 ...staging, staging
│   │   └── prod.tfvars          🔴 ...and prod, prod
│   ├── terraform.tf             Terraform + provider versions
│   ├── backend.tf               where state lives (one blob per workspace)
│   ├── local_override.tf.example  local state for walkthrough step 1
│   ├── locals.tf                names and tags, from the workspace name
│   ├── main.tf                  resource group + the workspace guard
│   ├── app.tf                   App Service plan + web app
│   ├── storage.tf               storage account
│   ├── variables.tf             inputs
│   ├── outputs.tf               values shown after deploy
│   ├── .terraform.lock.hcl      exact provider versions (commit it!)
│   └── .tflint.hcl              lint rules
└── README.md
```

<details>
<summary><b>🛡️ Best practices used in this lab</b></summary>

| Practice | Where |
| --- | --- |
| One configuration, one state per environment, differences only in var files | [terraform/](terraform), [environments/](terraform/environments) |
| Workspace guard: var file must match the workspace | [main.tf](terraform/main.tf) |
| Start local, then `terraform init -migrate-state` to remote state | [local_override.tf.example](terraform/local_override.tf.example), [backend.tf](terraform/backend.tf) |
| OIDC sign-in - no Azure secrets stored in GitHub | [workspace.yml](.github/workflows/workspace.yml), [bootstrap.ps1](scripts/bootstrap.ps1) |
| One OIDC trust per GitHub environment | [bootstrap.ps1](scripts/bootstrap.ps1) |
| Plan every workspace on pull requests | [deploy.yml](.github/workflows/deploy.yml) |
| Approvals before staging and prod, `main` branch only | GitHub environments, [bootstrap.ps1](scripts/bootstrap.ps1) |
| Apply the exact plan that was reviewed | [workspace.yml](.github/workflows/workspace.yml) |
| Remote state: no storage keys, versioning, soft delete, lock | [backend.tf](terraform/backend.tf), [bootstrap.ps1](scripts/bootstrap.ps1) |
| Pinned Terraform, providers and lock file | [terraform.tf](terraform/terraform.tf), [.terraform.lock.hcl](terraform/.terraform.lock.hcl) |
| Format, validate and lint on every change | [deploy.yml](.github/workflows/deploy.yml) |
| Web app: HTTPS only, no FTP or basic-auth publishing; storage: Entra ID only | [app.tf](terraform/app.tf), [storage.tf](terraform/storage.tf) |

Sources: [HashiCorp: workspaces](https://developer.hashicorp.com/terraform/cli/workspaces) · [HashiCorp: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm) · [HashiCorp style guide](https://developer.hashicorp.com/terraform/language/style) · [azurerm 5.0 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/guides/5.0-upgrade-guide) · [Microsoft: OIDC for GitHub](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect)

</details>

<details>
<summary><b>🆘 Troubleshooting</b></summary>

| Problem | Fix |
| --- | --- |
| *You're in the "x" workspace but the var file is for "y"* | That's the guard working. `terraform workspace select y`, or use `environments/x.tfvars` |
| `REPLACE_ME` error on **Init** | Run `./scripts/bootstrap.ps1` and commit `terraform/backend.tf` |
| `403` / `AuthorizationPermissionMismatch` on `-migrate-state` | Your access to the state can take a few minutes to apply - wait and retry |
| `Backend configuration changed` on init | Expected after removing `local_override.tf` - use `terraform init -migrate-state` |
| **Check formatting** fails | Run `terraform -chdir=terraform fmt` and commit |
| `AADSTS700213` sign-in error | Repo, branch or environment name doesn't match the identity - re-run the setup script |
| `AuthorizationFailed` | New permissions can take a few minutes - re-run the job |
| Deploy jobs never appear | Expected on pull requests - deploys only run on `main` |
| `Saved plan is stale` | Something changed that workspace after the plan - re-run the workflow |
| `Error acquiring the state lock` | Another run is busy in that workspace - wait for it to finish |
| Web app name `already exists` | Names are global - run `terraform apply -replace=random_string.suffix` in that workspace |
| Dependabot pull requests fail at **Init** | Expected - Dependabot can't sign in to Azure. Merge it and `main` will plan it |

</details>

---

## 🏆 Next steps

Read [docs/workspaces.md](docs/workspaces.md) to learn **when workspaces are the wrong tool**, then try the Bronze, Silver and Gold challenges at the end of the [pipeline deep dive](docs/pipeline.md).

> [!NOTE]
> This is a learning lab. All three workspaces share one backend and one pipeline identity. HashiCorp recommends separate backends and credentials when environments need strong isolation - [docs/workspaces.md](docs/workspaces.md) explains how.
