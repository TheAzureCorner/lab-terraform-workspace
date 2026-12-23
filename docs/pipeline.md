# 🔬 Pipeline deep dive

This guide walks through the two workflow files block by block. Open them side by side:

- [.github/workflows/deploy.yml](../.github/workflows/deploy.yml) - **when** things run and in **what order**
- [.github/workflows/workspace.yml](../.github/workflows/workspace.yml) - **what** runs for one workspace

> [!TIP]
> Done [My First Pipeline](https://github.com/TheAzureCorner/lab-terraform-myfirstpipeline)? Look out for the 🆕 markers - they're what this lab adds.

---

## 🗺️ The big picture

| | 🔍 CI - Check | 🔍 CI - Plan | 🔵 dev | 🟡 staging | 🔴 prod |
| --- | --- | --- | --- | --- | --- |
| **Runs on** | Every PR and push to `main` | Pull requests | `main` | `main`, after dev | `main`, after staging |
| **Signs in to Azure?** | No | Yes | Yes | Yes | Yes |
| **Waits for approval?** | No | No | No | **Yes** | **Yes** |
| **Changes Azure?** | Never | Never | Yes | Yes | Yes |

```mermaid
flowchart LR
    subgraph PR["Pull request"]
        direction LR
        C1["🔍 Check"] --> P1["📋 Plan dev"]
        C1 --> P2["📋 Plan staging"]
        C1 --> P3["📋 Plan prod"]
    end
    subgraph MAIN["Push to main"]
        direction LR
        C2["🔍 Check"] --> D["🔵 dev<br/>plan → deploy"]
        D --> S["🟡 staging<br/>plan → ⏸️ → deploy"]
        S --> P["🔴 prod<br/>plan → ⏸️ → deploy"]
    end

    classDef ci fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef cd fill:#dcfce7,stroke:#16a34a,color:#14532d
    class C1,P1,P2,P3,C2 ci
    class D,S,P cd
```

How GitHub signs in to Azure without a password:

```mermaid
sequenceDiagram
    autonumber
    participant GH as GitHub Actions
    participant Entra as Microsoft Entra ID
    participant Azure

    GH->>Entra: Signed token for repo X, environment staging
    Entra->>Entra: Matches a federated credential?
    Entra-->>GH: Short-lived Azure access token
    GH->>Azure: terraform plan / apply
```

No password or client secret exists anywhere. The token lasts minutes, and only works from the five places you trusted in [setup](setup.md).

---

## 1️⃣ Triggers - when does it run?

```yaml
on:
  pull_request:
    branches: [main]
    paths: ["terraform/**", ".github/workflows/**"]
  push:
    branches: [main]
    paths: ["terraform/**", ".github/workflows/**"]
  workflow_dispatch:
    inputs:
      destroy:
        description: "💣 Destroy all lab resources (every workspace)"
        type: boolean
        default: false
```

| Trigger | When | What happens |
| --- | --- | --- |
| `pull_request` | A PR into `main` is opened or updated | Check, then plan all three workspaces |
| `push` | A commit lands on `main` (usually a merge) | Check, then dev → staging → prod |
| `workflow_dispatch` | You click **Run workflow** | Same as a push. Tick destroy to tear down every workspace |

`paths` means editing the docs doesn't start a run. Editing a single `.tfvars` file **does** - it's under `terraform/`.

---

## 2️⃣ Permissions - least privilege

```yaml
permissions:
  contents: read # read the code
  id-token: write # sign in to Azure with OIDC
```

Listing permissions turns everything else **off**. `id-token: write` doesn't let the job write to your repo - it only lets it ask for a sign-in token. Workflows that `deploy.yml` calls get these same permissions, never more.

---

## 3️⃣ The CI check job

```yaml
  check:
    name: 🔍 CI - Check
```

| Step | Command | Why |
| --- | --- | --- |
| Check formatting | `terraform fmt -check -recursive` | Code must be in standard style. Fix with `terraform fmt` |
| Init | `terraform init -backend=false` | 🆕 Downloads providers but **skips state** - checking code doesn't need Azure |
| Validate | `terraform validate` | Catches typos, wrong types and broken references |
| Lint | `tflint` | Catches what validate can't. Rules: [.tflint.hcl](../terraform/.tflint.hcl) |

Because it never signs in, this job is fast and safe, and every other job waits for it (`needs: check`).

---

## 4️⃣ 🆕 One workflow, called once per workspace

dev, staging and prod run **identical steps** - only the name changes. Rather than copying the steps three times (the folder-per-environment mistake, in YAML!), they live once in [workspace.yml](../.github/workflows/workspace.yml):

```yaml
on:
  workflow_call:
    inputs:
      workspace: # dev, staging or prod
      deploy:    # apply after approval?
      destroy:   # plan a destroy instead?
```

and [deploy.yml](../.github/workflows/deploy.yml) calls it:

```yaml
  staging:
    name: 🟡 staging
    needs: dev
    uses: ./.github/workflows/workspace.yml
    with:
      workspace: staging
      deploy: true
      destroy: ${{ inputs.destroy == true }}
```

The `workspace` input picks **three** things at once:

| | How | staging example |
| --- | --- | --- |
| 🗂️ Terraform workspace | `terraform workspace select -or-create "$WORKSPACE"` | `staging` state |
| 📄 Var file | `-var-file="environments/$WORKSPACE.tfvars"` | `B2`, `GRS` |
| ⏸️ GitHub environment | `environment: ${{ inputs.workspace }}` | its approval rule and OIDC trust |

> [!IMPORTANT]
> That's why the workspace, the var file and the GitHub environment all share one name. Rename one and the others stop lining up.

---

## 5️⃣ 🆕 Planning every workspace on a pull request

```yaml
  plan:
    name: 🔍 CI - Plan
    if: github.event_name == 'pull_request'
    strategy:
      fail-fast: false
      matrix:
        workspace: [dev, staging, prod]
    uses: ./.github/workflows/workspace.yml
    with:
      workspace: ${{ matrix.workspace }}
```

A `matrix` runs the same job once per value - three plans, side by side. `deploy` isn't set, so it defaults to `false`: plan only. `fail-fast: false` means one failing plan doesn't hide the other two.

Why plan **all three**? Because a change that's harmless in dev might `-/+` replace something in prod. You want to see that in the pull request, not halfway through a release.

---

## 6️⃣ Inside one workspace: plan

| Step | Command | Why |
| --- | --- | --- |
| Init | `terraform init` | Connects to remote state |
| 🆕 Select workspace | `terraform workspace select -or-create "$WORKSPACE"` | Points every following command at this workspace's state. Creates it the first time |
| Plan | `terraform plan -var-file=environments/$WORKSPACE.tfvars -out=tfplan` | 🆕 Swaps in this workspace's settings |
| Show plan | `terraform show tfplan` | Puts the plan on the **Summary** page, headed with the workspace name |
| 🆕 Save plan | `actions/upload-artifact` | Hands this exact plan to the deploy job |

### 📋 Plan or plan destroy?

```yaml
      - name: 📋 Plan
        if: ${{ !inputs.destroy }}
        run: terraform plan -var-file="environments/$WORKSPACE.tfvars" -out=tfplan

      - name: 💣 Plan destroy
        if: ${{ inputs.destroy }}
        run: terraform plan -destroy -var-file="environments/$WORKSPACE.tfvars" -out=tfplan
```

Only one ever runs. A destroy still needs the var file, because `environment` has no default.

---

## 7️⃣ Inside one workspace: the approval gate

```yaml
  apply:
    environment: ${{ inputs.workspace }} # ⏸️ staging and prod pause here until a reviewer approves
    concurrency: tfstate-${{ inputs.workspace }} # one deployment per workspace at a time
```

The **rules** aren't in the YAML - they're on each GitHub environment (**Settings → Environments**):

| Environment | Required reviewer | Branches |
| --- | --- | --- |
| `dev` | none - deploys straight away | `main` only |
| `staging` | you | `main` only |
| `prod` | you | `main` only |

Nothing runs and no Azure token is issued until the gate opens. And because each environment has its own federated credential, a deploy job can only sign in **as** the environment it's in.

`concurrency` is per workspace: two runs can't apply to staging at once, but dev and prod never block each other.

---

## 8️⃣ Inside one workspace: deploy

Init → **Select workspace** → **Get the reviewed plan** → Apply → Show outputs.

### 🆕 🤔 Why not plan again, like My First Pipeline did?

My First Pipeline re-planned in CD because its plan file held the **VM password**, and plan files store every value in plain text. This lab has **no secrets** in its plan, so it does the better thing: it saves the plan it showed you and applies **exactly that**.

```yaml
      - name: 📦 Save plan for deploy
        uses: actions/upload-artifact@v7
        with:
          name: tfplan-${{ inputs.workspace }}
          path: terraform/tfplan
          retention-days: 1
```

`terraform apply tfplan` refuses to run a **stale** plan - if anything changed that workspace's state since the plan, it stops. So what you approved is what you get, or nothing at all.

> [!WARNING]
> Anyone who can read a public repo can download its artifacts. The moment a plan contains a secret, go back to re-planning in the deploy job.

---

## 9️⃣ What a destroy run looks like

1. **Run workflow** with destroy ticked.
2. **🔵 dev** plans a destroy and runs it straight away.
3. **🟡 staging** plans a destroy - the summary shows `N to destroy` - and waits. Approve it.
4. **🔴 prod** does the same. Approve it, and everything is gone.

---

## 🧠 Terraform ideas you'll meet

| Idea | In one line |
| --- | --- |
| **Workspace** | A separately named state for the same configuration |
| **`terraform.workspace`** | The current workspace's name, usable anywhere in your code |
| **Var file** | A `.tfvars` file of input values, passed with `-var-file` |
| **Precondition** | A check that stops the plan with your own error message |
| **Saved plan** | `plan -out=tfplan` then `apply tfplan` - applies exactly that plan, or fails if it's stale |
| **Override file** | `*_override.tf` merges over the rest of the config - used here to swap the backend |
| **Lock file** | `.terraform.lock.hcl` pins exact provider versions - commit it |

---

## 🏆 Challenges

### 🥉 Bronze

- Change `storage_replication_type` in `prod.tfvars` only. Check that only prod's plan changes.
- **Reject** the staging deployment and check prod never runs.
- Add a 5-minute **wait timer** to `prod` in **Settings → Environments**.

### 🥈 Silver

- Add a fourth workspace, `test`, between dev and staging. You'll need a var file, a GitHub environment, a federated credential and a job in `deploy.yml` - and you'll see why the names must match.
- Post each workspace's plan as a PR comment with `actions/github-script` (the job needs `pull-requests: write`).
- Add an `on: schedule` trigger that plans all three workspaces nightly to spot **drift**.
- Write a [`terraform test`](https://developer.hashicorp.com/terraform/language/tests) with `mock_provider` that proves the workspace guard rejects `prod.tfvars` in the dev workspace.

### 🥇 Gold

- **Least privilege:** give pull requests a *read-only* identity (Reader + Storage Blob Data Reader), so a PR plan can never change Azure.
- **Real isolation:** give prod its **own** identity, with access to prod's resource group and prod's state only. Then read *When NOT to use workspaces* in [workspaces.md](workspaces.md) and decide whether prod should leave the workspace altogether.
- **Pin actions to commit SHAs** instead of tags like `@v7`. Dependabot will still keep them up to date.
- **Feature-branch workspaces:** on a pull request, create a workspace named after the branch, deploy a temporary copy, and destroy it and delete the workspace when the PR closes.

---

## 📚 Further reading

- [HashiCorp - Manage workspaces (CLI)](https://developer.hashicorp.com/terraform/cli/workspaces)
- [HashiCorp - Running Terraform in automation](https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform)
- [HashiCorp - azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)
- [GitHub - Reusing workflows](https://docs.github.com/actions/using-workflows/reusing-workflows)
- [GitHub - Using environments for deployment](https://docs.github.com/actions/deployment/targeting-different-environments/using-environments-for-deployment)
- [Microsoft - Connect GitHub Actions to Azure with OIDC](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect)
