# ⚙️ Setup

The lab needs a few things in place before you start. One script does all of it, so you can get straight to the fun part: **workspaces**.

---

## ✅ Before you start

- You're **Owner** on an Azure subscription (the script creates role assignments).
- You've forked the repo and cloned your fork.
- You have **PowerShell 7**, **Azure CLI**, **GitHub CLI**, **Git** and **Terraform 1.17** - or you're using [Azure Cloud Shell](https://shell.azure.com) in PowerShell mode, where they're all pre-installed.

---

## ▶️ Run it

From the root of your clone:

```powershell
az login          # sign in to Azure
gh auth login     # sign in to GitHub
./scripts/bootstrap.ps1
```

The script shows you the subscription and repo it's about to use and asks before it changes anything.

> [!TIP]
> Re-running the script is safe. Anything that already exists is reused, so if something fails part-way, just fix it and run it again.

### 🎛️ Options

| Option | What it does |
| --- | --- |
| `-Location westeurope` | Use a different Azure region for the state storage (default `uksouth`) |
| `-GitHubRepo owner/name` | Set the repo if it can't be worked out from `git remote` |
| `-Force` | Skip the "are you sure?" prompt |
| `-Remove` | Delete everything the script created |

---

## 🔍 What just happened?

<details>
<summary><b>Click to see everything the script set up, and why</b></summary>

| Created | Why |
| --- | --- |
| Azure resource providers registered (Storage, ManagedIdentity, Web) | The azurerm v5 provider no longer registers them for you |
| Resource group `rg-tfstate-workspaces` with a storage account and `tfstate` container | Terraform's **state** - its memory of what it built. Every workspace gets its own blob in here |
| Storage hardening: no public access, HTTPS only, **storage keys disabled**, versioning, soft delete, delete lock | Only Microsoft Entra ID sign-ins can read the state, and mistakes can be rolled back |
| Managed identity `id-workspaces-github` | The "user" GitHub Actions signs in to Azure as |
| 5 federated credentials: pull requests, the `main` branch, and the `dev`, `staging` and `prod` environments | **OIDC**: Azure trusts short-lived tokens from *those places in your repo only*. Plans run on pull requests and `main`; each deploy runs in its workspace's environment |
| Contributor on the subscription, Storage Blob Data Contributor on the state container | Lets the pipeline create the lab resources and read/write state |
| Storage Blob Data Contributor on the state container **for you** | So you can migrate your local workspaces into Azure in walkthrough step 2 |
| `storage_account_name` set in `terraform/backend.tf` | Points Terraform at your state |
| GitHub variables `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` | Tell the pipeline which identity, tenant and subscription to use. These are IDs, not secrets |
| GitHub environment `dev`: `main` branch only | Deploys automatically - dev is for moving fast |
| GitHub environments `staging` and `prod`: you as required reviewer, `main` branch only | The **approval gates** - nothing reaches staging or prod until you say so |

Want to read the commands? [scripts/bootstrap.ps1](../scripts/bootstrap.ps1) has a comment on every block.

</details>

> [!NOTE]
> The state storage name starts with `sttfws`, so it never clashes with the My First Pipeline lab's state if you use the same subscription.

---

## 🙋 No GitHub CLI?

The script still sets up Azure and prints the values you need. Add them in your repo:

1. **Settings → Secrets and variables → Actions → Variables**: add `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` and `AZURE_SUBSCRIPTION_ID`.
2. **Settings → Environments → New environment** `dev`. Under **Deployment branches and tags**, choose **Selected branches** and add `main`.
3. Do the same for `staging` and `prod`, and also tick **Required reviewers** and add yourself.

> [!IMPORTANT]
> The environment names must be exactly `dev`, `staging` and `prod`. They match the workspace names, the var file names and the identity's federated credentials.

---

## 🙋 Couldn't grant you access to the state?

If the script warned that it couldn't look up your user (for example, you signed in to the Azure CLI as a service principal), grant access yourself:

```powershell
$sa = az storage account list -g rg-tfstate-workspaces --query "[0].id" -o tsv
az role assignment create --assignee <your-user-object-id> `
  --role "Storage Blob Data Contributor" --scope "$sa/blobServices/default/containers/tfstate"
```

---

## 🧹 Clean up

When you've finished the lab:

1. Run the pipeline with **Destroy all lab resources** ticked and approve staging and prod.
2. Then remove the setup:

```powershell
./scripts/bootstrap.ps1 -Remove
```

> [!WARNING]
> Do step 1 first. `-Remove` deletes the state, so Terraform would no longer know about any resources still running in dev, staging or prod.

---

## 🆘 Troubleshooting

| Problem | Fix |
| --- | --- |
| `You are not signed in to Azure` | Run `az login` (in Cloud Shell you already are) |
| `AuthorizationFailed` while granting access | You need **Owner** (or User Access Administrator) on the subscription |
| `Could not configure 'staging'` | Private repos need GitHub Pro/Team for environment approvals - make your fork public |
| `AADSTS700213` in the pipeline | The repo name changed since setup - re-run the script |
| Pipeline `AuthorizationFailed` right after setup | Azure permissions can take a few minutes - re-run the job |
| Script blocked on Windows | Run `Unblock-File ./scripts/bootstrap.ps1`, or use `pwsh -ExecutionPolicy Bypass -File ./scripts/bootstrap.ps1` |

---

All set? Head back to the [readme](../README.md) and start with walkthrough step 1.
