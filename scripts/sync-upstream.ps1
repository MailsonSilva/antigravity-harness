# ==============================================================================
# Sincroniza o submodule upstream/harness2 (google-research/harness2) e valida
# os perfis/superficies do antigravity-harness sem modificar o upstream.
# Uso:
#   .\scripts\sync-upstream.ps1 [-Pinned] [-SkipValidate]
# ==============================================================================

param(
    [switch]$Pinned,
    [switch]$SkipValidate
)

$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$UpstreamDir = Join-Path $RepoRoot "upstream\harness2"

if (-not (Test-Path (Join-Path $RepoRoot ".gitmodules"))) {
    Write-Error "Arquivo .gitmodules nao encontrado em $RepoRoot."
    exit 1
}

Push-Location $RepoRoot
try {
    $OldSha = ""
    if (Test-Path (Join-Path $UpstreamDir ".git")) {
        $OldSha = (& git -C $UpstreamDir rev-parse HEAD 2>$null | Out-String).Trim()
    }

    if ($Pinned) {
        Write-Host "Sincronizando upstream/harness2 no commit fixado..." -ForegroundColor Cyan
        & git submodule update --init upstream/harness2
    } else {
        Write-Host "Atualizando upstream/harness2 para o topo do branch remoto..." -ForegroundColor Cyan
        & git submodule update --init --remote upstream/harness2
    }
    if ($LASTEXITCODE -ne 0) {
        Write-Error "git submodule update falhou com exit code $LASTEXITCODE."
        exit $LASTEXITCODE
    }

    $NewSha = (& git -C $UpstreamDir rev-parse HEAD | Out-String).Trim()
    Write-Host "SHA anterior: $OldSha" -ForegroundColor DarkGray
    Write-Host "SHA atual:    $NewSha" -ForegroundColor Green

    if ($OldSha -and ($OldSha -ne $NewSha)) {
        Write-Host "`nNovos commits no upstream/harness2:" -ForegroundColor Cyan
        & git -C $UpstreamDir log "$OldSha..$NewSha" --oneline
    } elseif ($OldSha) {
        Write-Host "upstream/harness2 ja esta atualizado." -ForegroundColor DarkGray
    }

    if (-not $SkipValidate) {
        Write-Host "`nValidando perfis e superficies via bridge/harness2_bridge.py..." -ForegroundColor Cyan
        $PyCmd = if (Get-Command py -ErrorAction SilentlyContinue) { "py" } elseif (Get-Command python3 -ErrorAction SilentlyContinue) { "python3" } else { "python" }
        & $PyCmd (Join-Path $RepoRoot "bridge\harness2_bridge.py") validate --profile all --surface both --jinja-safe
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Validacao do bridge falhou apos sincronizacao (exit code $LASTEXITCODE)."
            exit $LASTEXITCODE
        }
    }

    Write-Host "`nSincronizacao concluida com sucesso!" -ForegroundColor Green
}
finally {
    Pop-Location
}
