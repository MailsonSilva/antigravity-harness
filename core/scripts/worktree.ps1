# ==============================================================================
# Antigravity Harness - Gerenciador de Git Worktrees por Card (PowerShell 5.1+)
# Isolamento da Esteira AI Squad: 1 card = 1 branch = 1 worktree
# Uso:
#   .\.agents\scripts\worktree.ps1 create <card-id> [-BaseRef HEAD]
#   .\.agents\scripts\worktree.ps1 status <card-id>
#   .\.agents\scripts\worktree.ps1 remove <card-id> [-Force]
# ==============================================================================

param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet("create", "status", "remove")]
    [string]$Command,

    [Parameter(Mandatory = $true, Position = 1)]
    [string]$CardId,

    [Parameter(Mandatory = $false)]
    [string]$BaseRef = "HEAD",

    [switch]$Force
)

$ErrorActionPreference = "Stop"

if ($CardId -notmatch '^[A-Za-z0-9._-]+$') {
    throw "CardId inválido '$CardId'. Use apenas letras, números, '.', '_' ou '-'."
}

$RepoRoot = (git rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($RepoRoot)) {
    throw "Este comando deve ser executado dentro de um repositório Git."
}
$RepoRoot = $RepoRoot.Trim()

$WorktreeRootRel = ".worktrees"
$RuntimeJsonPath = Join-Path $RepoRoot ".agents\runtime.json"
if (Test-Path $RuntimeJsonPath) {
    try {
        $runtime = Get-Content -Path $RuntimeJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($runtime.worktree_root -and -not [string]::IsNullOrWhiteSpace($runtime.worktree_root)) {
            $WorktreeRootRel = $runtime.worktree_root.Trim()
        }
    }
    catch {
        Write-Warning "Falha ao ler .agents/runtime.json; usando '$WorktreeRootRel'."
    }
}

$WorktreeRootAbs = Join-Path $RepoRoot ($WorktreeRootRel -replace '/', '\')
$WorktreePath = Join-Path $WorktreeRootAbs $CardId
$BranchName = "squad/$CardId"

switch ($Command) {
    "create" {
        if (-not (Test-Path $WorktreeRootAbs)) {
            New-Item -ItemType Directory -Path $WorktreeRootAbs -Force | Out-Null
        }

        if (Test-Path $WorktreePath) {
            $sha = (git -C $WorktreePath rev-parse HEAD).Trim()
            Write-Output "worktree_exists=true"
            Write-Output "card_id=$CardId"
            Write-Output "branch=$BranchName"
            Write-Output "worktree=$WorktreeRootRel/$CardId"
            Write-Output "commit_sha=$sha"
            exit 0
        }

        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            git show-ref --verify --quiet "refs/heads/$BranchName" 2>$null
            if ($LASTEXITCODE -eq 0) {
                git worktree add $WorktreePath $BranchName 2>&1 | ForEach-Object { Write-Output "$_" }
            }
            else {
                git worktree add -b $BranchName $WorktreePath $BaseRef 2>&1 | ForEach-Object { Write-Output "$_" }
            }
            $wtExit = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $prevEap
        }
        if ($wtExit -ne 0) {
            exit $wtExit
        }

        $sha = (git -C $WorktreePath rev-parse HEAD).Trim()
        Write-Output "card_id=$CardId"
        Write-Output "branch=$BranchName"
        Write-Output "worktree=$WorktreeRootRel/$CardId"
        Write-Output "commit_sha=$sha"
    }

    "status" {
        if (-not (Test-Path $WorktreePath)) {
            Write-Error "Worktree não encontrada para o card '$CardId': $WorktreePath"
            exit 1
        }
        $currentBranch = (git -C $WorktreePath rev-parse --abbrev-ref HEAD).Trim()
        $sha = (git -C $WorktreePath rev-parse HEAD).Trim()
        $dirty = @(git -C $WorktreePath status --short)

        Write-Output "card_id=$CardId"
        Write-Output "branch=$currentBranch"
        Write-Output "worktree=$WorktreeRootRel/$CardId"
        Write-Output "commit_sha=$sha"
        Write-Output "dirty=$([bool]($dirty.Count -gt 0))"
        if ($dirty.Count -gt 0) {
            $dirty | ForEach-Object { Write-Output "change=$_ " }
        }
    }

    "remove" {
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $rmExit = 0
        try {
            if (Test-Path $WorktreePath) {
                if ($Force) {
                    git worktree remove --force $WorktreePath 2>&1 | ForEach-Object { Write-Output "$_" }
                }
                else {
                    git worktree remove $WorktreePath 2>&1 | ForEach-Object { Write-Output "$_" }
                }
                $rmExit = $LASTEXITCODE
            }
            if ($rmExit -eq 0) {
                git worktree prune 2>&1 | ForEach-Object { Write-Output "$_" }
            }
        }
        finally {
            $ErrorActionPreference = $prevEap
        }
        if ($rmExit -ne 0) {
            exit $rmExit
        }
        Write-Output "removed=true"
        Write-Output "card_id=$CardId"
        Write-Output "worktree=$WorktreeRootRel/$CardId"
    }
}
