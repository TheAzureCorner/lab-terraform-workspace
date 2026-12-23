# 🗂️ Workspaces explained

This guide is the *why* behind the walkthrough: what a workspace really is, how the lab uses it, and - just as important - when you **shouldn't** use one.

---

## 🧠 What is a workspace?

A workspace is a **separately named state** for the same configuration. That's all.

| Without workspaces | With workspaces |
| --- | --- |
| One configuration → one state | One configuration → one state **per workspace** |
| To get dev + prod, copy the folder | `terraform workspace new prod` |

Every working directory starts with a workspace called `default`. Run `terraform plan` in a new workspace and Terraform sees **nothing** - the resources in other workspaces still exist, they're just in a different state file.

> [!NOTE]
> These are **CLI workspaces**. HCP Terraform also has "workspaces", but there each one is more like a whole separate working directory, with its own variables and run history.

---

## 🔀 The three things that change per workspace

In this lab, the workspace name picks everything that differs between environments:

```mermaid
flowchart LR
    W(["workspace = staging"])
    W --> S["🗄️ State<br/>workspaces.tfstateenv:staging"]
    W --> V["📄 Var file<br/>environments/staging.tfvars"]
    W --> N["🏷️ Names + tags<br/>rg-tfworkspace-staging"]

    classDef ws fill:#fef9c3,stroke:#ca8a04,color:#713f12
    class W ws
```

| | Comes from | Example in staging |
| --- | --- | --- |
| **Where state lives** | Terraform, automatically | blob `workspaces.tfstateenv:staging` |
| **Sizes and settings** | The var file you pass with `-var-file` | `app_service_sku = "B2"` |
| **Names and tags** | `terraform.workspace` in [locals.tf](../terraform/locals.tf) | `rg-tfworkspace-staging`, tag `workspace = staging` |

### 🤔 Why not just use `terraform.workspace` for everything?

You *could* write `sku_name = terraform.workspace == "prod" ? "P1v3" : "F1"`. Don't:

- The settings end up scattered through the code instead of side by side in three small files.
- Comparing environments means reading code, not diffing `dev.tfvars` and `prod.tfvars`.
- Adding a fourth environment means editing every conditional.

So the rule in this lab is: **`terraform.workspace` for names, var files for settings.**

---

## 🛡️ The workspace guard

There's one way this goes badly wrong: the right var file in the **wrong workspace**.

```powershell
terraform workspace select dev
terraform apply -var-file=environments/prod.tfvars   # 😱 turns dev into a prod copy
```

Each var file says which environment it's for (`environment = "prod"`), and a precondition in [main.tf](../terraform/main.tf) checks it matches:

```hcl
  lifecycle {
    precondition {
      condition     = terraform.workspace == var.environment
      error_message = "You're in the \"${terraform.workspace}\" workspace but the var file is for \"${var.environment}\". ..."
    }
  }
```

It also blocks the `default` workspace, because `environment` can only be `dev`, `staging` or `prod`. The pipeline can never hit this - it always passes `environments/<workspace>.tfvars` - but people at a terminal can.

---

## 🏠 ➡️ ☁️ ➡️ 🚀 From your laptop to the pipeline

The walkthrough takes the same three workspaces on a journey:

```mermaid
flowchart LR
    subgraph L["1️⃣ Local"]
        L1["terraform.tfstate.d/dev<br/>terraform.tfstate.d/staging<br/>terraform.tfstate.d/prod"]
    end
    subgraph R["2️⃣ Remote"]
        R1["Azure Storage<br/>workspaces.tfstateenv:dev<br/>...env:staging<br/>...env:prod"]
    end
    subgraph P["3️⃣ Pipeline"]
        P1["dev → staging → prod<br/>GitHub Actions"]
    end
    L -->|"terraform init<br/>-migrate-state"| R
    R -->|"same state,<br/>new runner"| P

    classDef local fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef remote fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef pipe fill:#fef9c3,stroke:#ca8a04,color:#713f12
    class L1 local
    class R1 remote
    class P1 pipe
```

| Stage | Where state lives | Who can run it | Watch out for |
| --- | --- | --- | --- |
| 1️⃣ Local | `terraform.tfstate.d/<workspace>/` on your disk | Only you, on this machine | Lose the laptop, lose the state. Never commit it |
| 2️⃣ Remote | One blob per workspace in Azure Storage, locked during runs | Anyone with **Storage Blob Data Contributor** on the container | Who has access - state can contain sensitive values |
| 3️⃣ Pipeline | The same blobs | GitHub Actions, through OIDC | Running locally *and* in the pipeline - pick one for applies |

### 🔁 How the override trick works

[backend.tf](../terraform/backend.tf) always says `azurerm`. In step 1 you copy [local_override.tf.example](../terraform/local_override.tf.example) to `local_override.tf`:

```hcl
terraform {
  backend "local" {}
}
```

Terraform merges any `*_override.tf` file **over** the rest of the configuration, so the local backend wins. The file is git-ignored, so the pipeline only ever sees `azurerm`. Delete it, run `terraform init -migrate-state`, and Terraform offers to copy **every** workspace across in one go.

### 🗂️ Selecting a workspace in automation

The pipeline runs this before every plan:

```bash
terraform workspace select -or-create "$WORKSPACE"
```

`-or-create` creates the workspace the first time and just selects it after that. You'll see older pipelines use `terraform workspace select dev || terraform workspace new dev` - this replaces that.

---

## 😱 Before and after

### ❌ Before: a folder per environment

```text
environments/
├── dev/       main.tf  variables.tf  terraform.tfvars
├── staging/   main.tf  variables.tf  terraform.tfvars   # copy of dev
└── prod/      main.tf  variables.tf  terraform.tfvars   # copy of dev
```

Every fix is made three times, and the copies slowly drift apart.

### ✅ After: one configuration, three workspaces

```text
terraform/
├── main.tf  app.tf  storage.tf  ...       # written once
└── environments/
    ├── dev.tfvars                          # 10 lines
    ├── staging.tfvars                      # 10 lines
    └── prod.tfvars                         # 10 lines
```

| | Folder per environment | Workspaces |
| --- | --- | --- |
| **Code to maintain** | 3 copies | 1 |
| **Add a resource** | Edit 3 folders | Edit 1 file |
| **See what's different** | Diff whole folders | Diff two `.tfvars` files |
| **State isolation** | ✅ | ✅ |
| **Separate backends + credentials per environment** | ✅ easy | ❌ not possible |

That last row matters. Read on.

---

## ⚠️ When NOT to use workspaces

HashiCorp is clear: **workspaces are not for strong isolation**. All workspaces in a working directory share **one backend**, and usually one set of credentials. In this lab, the same identity can read and write dev's state *and* prod's.

Choose something else when:

| Situation | Why workspaces fall short | Use instead |
| --- | --- | --- |
| Prod must have **different credentials or access** to dev | Same backend, same credentials | A separate root configuration (and backend) per environment, sharing a **module** |
| Different teams own different environments | Anyone who can reach the backend can reach every workspace | Separate repos or configurations, each with its own access control |
| Environments are **built differently**, not just sized differently | You'd fill the code with `terraform.workspace` conditionals | Separate configurations |
| You're splitting a big system into parts (network, data, apps) | Workspaces copy one configuration - they don't decompose it | Separate configurations, joined with data sources or `terraform_remote_state` |
| You want per-environment variables, run history and policies in a UI | CLI workspaces have none of that | HCP Terraform workspaces |

Workspaces shine for what this lab does: **the same infrastructure, sized differently, managed by one team** - and for short-lived copies, like a workspace per feature branch that you create, test and delete.

---

## 📖 Quick reference

```powershell
terraform workspace list                      # * marks the current one
terraform workspace show                      # just the current name
terraform workspace new staging               # create and switch
terraform workspace select dev                # switch
terraform workspace select -or-create test    # switch, creating it if needed
terraform workspace delete test               # must be empty (destroy first)
```

The everyday loop, from the `terraform` folder:

```powershell
terraform workspace select staging
terraform plan  -var-file=environments/staging.tfvars -out=tfplan
terraform apply tfplan
```

---

## 📚 Further reading

- [HashiCorp - Manage workspaces (CLI)](https://developer.hashicorp.com/terraform/cli/workspaces) - including *When not to use multiple workspaces*
- [HashiCorp - Workspaces and state](https://developer.hashicorp.com/terraform/language/state/workspaces)
- [HashiCorp - Override files](https://developer.hashicorp.com/terraform/language/files/override)
- [HashiCorp - azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)
- [Microsoft - Azure naming conventions](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
