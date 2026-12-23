#Requires -Version 7.2
<#
.SYNOPSIS
    🗂️ Prepares Azure and GitHub for the Terraform Workspaces lab.

.DESCRIPTION
    Creates everything the lab needs that Terraform itself does not manage:
      - a storage account for Terraform state (one blob per workspace)
      - a managed identity that GitHub Actions signs in as with OIDC (no secrets)
      - access for YOU to the state, so you can migrate your local workspaces into it
      - the GitHub variables and the dev / staging / prod environments
    It also writes the storage account name into terraform/backend.tf.
    Safe to run again: anything that already exists is reused.

.EXAMPLE
    ./scripts/bootstrap.ps1

.EXAMPLE
    ./scripts/bootstrap.ps1 -Remove
#>
[CmdletBinding()]
param(
    # GitHub repository as owner/name. Worked out from 'git remote' when omitted.
    [string] $GitHubRepo,

    # Azure region for the state storage and identity.
    [string] $Location = 'uksouth',

    # Skip the "are you sure?" prompt.
    [switch] $Force,

    # Delete everything this script created (run the pipeline's destroy first).
    [switch] $Remove
)

$ErrorActionPreference = 'Stop'

# -----------------------------------------------------------------------------
# 🎨 Helpers
# -----------------------------------------------------------------------------
function Write-Step ([string] $Text) { Write-Host "`n$Text" -ForegroundColor Cyan }
function Write-Done ([string] $Text) { Write-Host "   ✅ $Text" -ForegroundColor Green }
function Write-Note ([string] $Text) { Write-Host "   💡 $Text" -ForegroundColor DarkGray }
function Write-Warn ([string] $Text) { Write-Host "   ⚠️  $Text" -ForegroundColor Yellow }

function Invoke-Az {
    $output = az @args --only-show-errors
    if ($LASTEXITCODE -ne 0) { throw "Azure CLI command failed: az $($args -join ' ')" }
    $output
}

function Invoke-Gh {
    $output = gh @args
    if ($LASTEXITCODE -ne 0) { throw "GitHub CLI command failed: gh $($args -join ' ')" }
    $output
}

function Grant-Role ([string] $PrincipalId, [string] $PrincipalType, [string] $Role, [string] $Scope, [string] $Label) {
    $existing = Invoke-Az role assignment list --scope $Scope --role $Role --query "[?principalId=='$PrincipalId'].id" -o tsv
    if ($existing) {
        Write-Note "$Label already has $Role"
        return
    }
    Invoke-Az role assignment create --assignee-object-id $PrincipalId --assignee-principal-type $PrincipalType `
        --role $Role --scope $Scope -o none
    Write-Done "$Label -> $Role"
}

# -----------------------------------------------------------------------------
# 📛 Names
# -----------------------------------------------------------------------------
$repoRoot = Split-Path $PSScriptRoot -Parent
$backendFile = Join-Path $repoRoot 'terraform' 'backend.tf'
$stateRg = 'rg-tfstate-workspaces'
$identityName = 'id-workspaces-github'
$container = 'tfstate'
$lockName = 'lock-tfstate'
$workspaces = 'dev', 'staging', 'prod'
$approvalWorkspaces = 'staging', 'prod'

Write-Host "`n🗂️ Terraform Workspaces - bootstrap" -ForegroundColor Magenta

# -----------------------------------------------------------------------------
# 🔎 Pre-flight checks
# -----------------------------------------------------------------------------
Write-Step '🔎 Pre-flight checks'

foreach ($tool in 'az', 'git') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "'$tool' is not installed. See docs/setup.md." }
}

$account = az account show --only-show-errors -o json 2>$null | ConvertFrom-Json
if (-not $account) { throw "You are not signed in to Azure. Run 'az login' first." }
Write-Done "Azure: $($account.name)"

$useGh = [bool](Get-Command gh -ErrorAction SilentlyContinue)
if ($useGh) {
    gh auth status *> $null
    $useGh = $LASTEXITCODE -eq 0
}
if ($useGh) { Write-Done 'GitHub CLI: signed in' } else { Write-Warn "GitHub CLI not signed in - you'll get manual steps at the end." }

if (-not $GitHubRepo) {
    $remote = git -C $repoRoot remote get-url origin 2>$null
    if ($remote -match 'github\.com[:/](?<repo>[^/]+/[^/]+?)(\.git)?/?$') { $GitHubRepo = $Matches.repo }
    else { throw "Couldn't work out your GitHub repo. Run again with -GitHubRepo <owner>/<name>." }
}
# Federated credentials are case-sensitive, so use GitHub's exact spelling of the repo.
if ($useGh) { $GitHubRepo = Invoke-Gh repo view $GitHubRepo --json nameWithOwner --jq .nameWithOwner }
Write-Done "GitHub repo: $GitHubRepo"

# Storage account names are global, so derive a unique but repeatable one from the subscription ID.
# The 'sttfws' prefix keeps it different from the My First Pipeline lab's state account.
$hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($account.id)))
$stateSa = 'sttfws' + $hash.Substring(0, 12).ToLower()

Write-Host ''
Write-Host "   Subscription : $($account.name) ($($account.id))"
Write-Host "   GitHub repo  : $GitHubRepo"
Write-Host "   Location     : $Location"
Write-Host "   State storage: $stateRg / $stateSa"
Write-Host "   Workspaces   : $($workspaces -join ', ')"

if (-not $Force) {
    $action = if ($Remove) { 'DELETE the lab setup' } else { 'Create or update the lab setup' }
    if ((Read-Host "`n   👉 $action? (y/N)") -notmatch '^(y|yes)$') {
        Write-Host '   👋 Nothing changed.'
        return
    }
}

# -----------------------------------------------------------------------------
# 🧹 Remove mode
# -----------------------------------------------------------------------------
if ($Remove) {
    Write-Step '🧹 Removing the lab setup'
    Write-Warn 'Run the pipeline with "destroy" ticked first, or the dev/staging/prod resources are left behind.'

    $principalId = az identity show -n $identityName -g $stateRg --query principalId -o tsv --only-show-errors 2>$null
    if ($principalId) {
        $assignmentIds = Invoke-Az role assignment list --scope "/subscriptions/$($account.id)" --query "[?principalId=='$principalId'].id" -o tsv
        foreach ($id in $assignmentIds) { Invoke-Az role assignment delete --ids $id }
        Write-Done 'Subscription access removed'
    }

    if ((Invoke-Az group exists -n $stateRg) -eq 'true') {
        az lock delete --name $lockName -g $stateRg --only-show-errors 2>$null
        Invoke-Az group delete -n $stateRg --yes
        Write-Done "Deleted $stateRg (state storage + identity)"
    }

    $backend = Get-Content $backendFile -Raw
    Set-Content $backendFile ($backend -replace '(storage_account_name\s*=\s*)"[^"]*"', '${1}"REPLACE_ME"') -NoNewline
    Write-Done 'terraform/backend.tf reset to REPLACE_ME'

    if ($useGh) {
        foreach ($name in 'AZURE_CLIENT_ID', 'AZURE_TENANT_ID', 'AZURE_SUBSCRIPTION_ID') { gh variable delete $name --repo $GitHubRepo 2>$null }
        foreach ($workspace in $workspaces) { gh api -X DELETE "repos/$GitHubRepo/environments/$workspace" 2>$null | Out-Null }
        Write-Done 'GitHub variables and environments removed'
    }

    Write-Host "`n🎉 All cleaned up!`n" -ForegroundColor Magenta
    return
}

# -----------------------------------------------------------------------------
# 📦 Resource providers
# -----------------------------------------------------------------------------
Write-Step '📦 Registering Azure resource providers'
foreach ($namespace in 'Microsoft.Storage', 'Microsoft.ManagedIdentity', 'Microsoft.Web') {
    Invoke-Az provider register --namespace $namespace --wait
}
Write-Done 'Storage, ManagedIdentity, Web'

# -----------------------------------------------------------------------------
# 🗄️ Terraform state storage
# -----------------------------------------------------------------------------
Write-Step '🗄️  Creating Terraform state storage'
Invoke-Az group create -n $stateRg -l $Location -o none

# Private, HTTPS-only, and no storage keys: only Microsoft Entra ID sign-ins can read the state.
Invoke-Az storage account create -n $stateSa -g $stateRg -l $Location `
    --sku Standard_LRS --kind StorageV2 --https-only true --min-tls-version TLS1_2 `
    --allow-blob-public-access false --allow-shared-key-access false -o none

if ((Invoke-Az storage container-rm exists --storage-account $stateSa -g $stateRg -n $container --query exists -o tsv) -ne 'true') {
    Invoke-Az storage container-rm create --storage-account $stateSa -g $stateRg -n $container -o none
}

# Versioning and soft delete let you roll back a broken or deleted state file.
Invoke-Az storage account blob-service-properties update --account-name $stateSa -g $stateRg `
    --enable-versioning true `
    --enable-delete-retention true --delete-retention-days 30 `
    --enable-container-delete-retention true --container-delete-retention-days 30 -o none

Invoke-Az lock create --name $lockName -g $stateRg --lock-type CanNotDelete -o none
Write-Done "$stateSa (versioning, soft delete, delete lock)"

# -----------------------------------------------------------------------------
# 🪪 Pipeline identity + OIDC trust
# -----------------------------------------------------------------------------
Write-Step '🪪 Creating the pipeline identity'
$identity = Invoke-Az identity create -n $identityName -g $stateRg -l $Location -o json | ConvertFrom-Json
Write-Done $identityName

# Each credential trusts exactly one place in your repo. Tokens from anywhere else are rejected.
# Plans run on pull requests and main; deploys run in one GitHub environment per workspace.
$trusts = [ordered]@{
    'github-pull-request' = "repo:${GitHubRepo}:pull_request"
    'github-main'         = "repo:${GitHubRepo}:ref:refs/heads/main"
}
foreach ($workspace in $workspaces) { $trusts["github-$workspace"] = "repo:${GitHubRepo}:environment:$workspace" }

foreach ($name in $trusts.Keys) {
    Invoke-Az identity federated-credential create --identity-name $identityName -g $stateRg -n $name `
        --issuer 'https://token.actions.githubusercontent.com' --audiences 'api://AzureADTokenExchange' `
        --subject $trusts[$name] -o none
    Write-Done "Trusts $($trusts[$name])"
}

# -----------------------------------------------------------------------------
# 🔐 Permissions
# -----------------------------------------------------------------------------
Write-Step '🔐 Granting access'
$stateScope = (Invoke-Az storage account show -n $stateSa -g $stateRg --query id -o tsv) + "/blobServices/default/containers/$container"

Grant-Role $identity.principalId 'ServicePrincipal' 'Contributor' "/subscriptions/$($account.id)" 'Pipeline'
Grant-Role $identity.principalId 'ServicePrincipal' 'Storage Blob Data Contributor' $stateScope 'Pipeline'

# You need this in walkthrough step 2, to migrate your local workspaces into Azure.
$userId = az ad signed-in-user show --query id -o tsv --only-show-errors 2>$null
if ($userId) {
    Grant-Role $userId 'User' 'Storage Blob Data Contributor' $stateScope 'You'
}
else {
    Write-Warn "Couldn't look up your user - grant yourself Storage Blob Data Contributor on the state container (docs/setup.md)."
}

# -----------------------------------------------------------------------------
# ✏️ Point Terraform at the state storage
# -----------------------------------------------------------------------------
Write-Step '✏️  Updating terraform/backend.tf'
$backend = Get-Content $backendFile -Raw
$updated = $backend -replace '(storage_account_name\s*=\s*)"[^"]*"', ('${1}"' + $stateSa + '"')
if ($updated -ne $backend) {
    Set-Content $backendFile $updated -NoNewline
    Write-Done "storage_account_name = `"$stateSa`""
}
else {
    Write-Note 'Already up to date'
}

# -----------------------------------------------------------------------------
# 😺 GitHub configuration
# -----------------------------------------------------------------------------
Write-Step '😺 Configuring GitHub'
$variables = [ordered]@{
    AZURE_CLIENT_ID       = $identity.clientId
    AZURE_TENANT_ID       = $account.tenantId
    AZURE_SUBSCRIPTION_ID = $account.id
}

if (-not $useGh) {
    Write-Warn 'Add these in GitHub yourself (see "No GitHub CLI?" in docs/setup.md):'
    foreach ($name in $variables.Keys) { Write-Host "      Variable     $name = $($variables[$name])" }
    Write-Host '      Environment  dev      (main branch only)'
    Write-Host '      Environment  staging  (main branch only, you as a required reviewer)'
    Write-Host '      Environment  prod     (main branch only, you as a required reviewer)'
}
else {
    foreach ($name in $variables.Keys) { Invoke-Gh variable set $name --repo $GitHubRepo --body $variables[$name] | Out-Null }
    Write-Done 'Variables: AZURE_CLIENT_ID, AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID'

    $userGhId = Invoke-Gh api user --jq .id
    foreach ($workspace in $workspaces) {
        $environment = @{ deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true } }
        if ($workspace -in $approvalWorkspaces) { $environment.reviewers = @(@{ type = 'User'; id = [long] $userGhId }) }

        $environment | ConvertTo-Json -Depth 4 | gh api -X PUT "repos/$GitHubRepo/environments/$workspace" --input - 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Warn "Could not configure '$workspace'. Private repos need GitHub Pro/Team for approvals - or make the repo public."
            continue
        }

        $branches = Invoke-Gh api "repos/$GitHubRepo/environments/$workspace/deployment-branch-policies" --jq '.branch_policies[].name'
        if ($branches -notcontains 'main') {
            Invoke-Gh api -X POST "repos/$GitHubRepo/environments/$workspace/deployment-branch-policies" -f name=main -f type=branch | Out-Null
        }
        $gate = if ($workspace -in $approvalWorkspaces) { 'you approve' } else { 'deploys automatically' }
        Write-Done "Environment: $workspace ($gate, main branch only)"
    }
}

# -----------------------------------------------------------------------------
# 🎉 Done
# -----------------------------------------------------------------------------
Write-Host "`n🎉 All set! Give Azure a couple of minutes to apply the new permissions, then start with local workspaces:`n" -ForegroundColor Magenta
Write-Host '   cd terraform'
Write-Host '   Copy-Item local_override.tf.example local_override.tf'
Write-Host '   terraform init'
Write-Host '   terraform workspace new dev'
Write-Host "`n   🧭 Then follow walkthrough step 1 in the readme.`n"
