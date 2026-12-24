# ==============================================================================
# Antigravity Harness - Verificação Unificada de Qualidade (Windows / Linux / macOS)
# Executa Design System Gate, dart format, análise estática e suíte de testes (-j 1)
# ==============================================================================

param(
    [switch]$SkipTests = $false,
    [switch]$SkipLint = $false,
    [switch]$SkipFormat = $false,
    [string]$AppPath = "."
)

$ErrorActionPreference = "Stop"

function Get-HarnessYamlLists {
    param([string]$YamlPath)

    $result = @{
        design_system_dirs   = @()
        design_system_ignore = @()
    }
    if (-not (Test-Path $YamlPath)) { return $result }

    $currentListKey = ""
    foreach ($rawLine in (Get-Content -Path $YamlPath -Encoding UTF8)) {
        $line = ($rawLine -replace '\s+#.*$', '')
        if ([string]::IsNullOrWhiteSpace($line)) { continue }

        if ($line -match '^\s*(design_system_dirs|design_system_ignore)\s*:\s*(.*)$') {
            $key = $Matches[1]
            $val = $Matches[2].Trim()
            $currentListKey = ""

            if ($val -eq "[]") {
                $result[$key] = @()
            }
            elseif ($val -match '^\[(.*)\]$') {
                $inner = $Matches[1]
                $items = @()
                foreach ($part in ($inner -split ',')) {
                    $clean = $part.Trim().Trim('"').Trim("'")
                    if (-not [string]::IsNullOrWhiteSpace($clean)) {
                        $items += ($clean -replace '\\', '/').TrimStart('./')
                    }
                }
                $result[$key] = $items
            }
            elseif ($val -eq "") {
                $currentListKey = $key
            }
        }
        elseif ($currentListKey -ne "" -and $line -match '^\s+-\s+(.+)$') {
            $item = $Matches[1].Trim().Trim('"').Trim("'")
            if (-not [string]::IsNullOrWhiteSpace($item)) {
                $result[$currentListKey] += ($item -replace '\\', '/').TrimStart('./')
            }
        }
        elseif ($line -match '^\s*[a-zA-Z0-9_]+\s*:') {
            $currentListKey = ""
        }
    }

    return $result
}

function Test-IsIgnoredPath {
    param(
        [string]$RelativePath,
        [string[]]$IgnoreList
    )
    $normRel = ($RelativePath -replace '\\', '/').TrimStart('./')
    foreach ($entry in $IgnoreList) {
        $normEntry = ($entry -replace '\\', '/').TrimStart('./').TrimEnd('/')
        if ([string]::IsNullOrWhiteSpace($normEntry)) { continue }
        if ($normRel -eq $normEntry -or $normRel.StartsWith("$normEntry/")) {
            return $true
        }
    }
    return $false
}

Write-Host "=====================================================" -ForegroundColor Cyan
Write-Host "  🔍 Verificação de Qualidade do Antigravity Harness " -ForegroundColor Cyan
Write-Host "=====================================================" -ForegroundColor Cyan

$InitialLocation = (Get-Location).Path
$targetDir = $AppPath
if (-not (Test-Path (Join-Path $targetDir "pubspec.yaml")) -and (Test-Path "apps\mobile\pubspec.yaml")) {
    $targetDir = "apps\mobile"
}

$targetDirAbs = (Resolve-Path $targetDir).Path
$HarnessYamlPath = $null
foreach ($candidateYaml in @(
    (Join-Path $targetDirAbs ".agents\harness.yaml"),
    (Join-Path $InitialLocation ".agents\harness.yaml"),
    (Join-Path $PSScriptRoot "..\harness.yaml")
)) {
    if (Test-Path $candidateYaml) {
        $HarnessYamlPath = $candidateYaml
        break
    }
}

$YamlConfig = if ($HarnessYamlPath) { Get-HarnessYamlLists -YamlPath $HarnessYamlPath } else { @{ design_system_dirs = @(); design_system_ignore = @() } }

$hasPubspec = Test-Path (Join-Path $targetDirAbs "pubspec.yaml")
$hasPackageJson = Test-Path (Join-Path $targetDirAbs "package.json")

Push-Location $targetDir

try {
    if (-not $hasPubspec -and $hasPackageJson) {
        $pkgRaw = Get-Content -Path "package.json" -Raw -Encoding UTF8
        $pkg = $pkgRaw | ConvertFrom-Json
        $deps = @{}
        if ($pkg.dependencies) {
            foreach ($p in $pkg.dependencies.PSObject.Properties) { $deps[$p.Name] = $true }
        }
        if ($pkg.devDependencies) {
            foreach ($p in $pkg.devDependencies.PSObject.Properties) { $deps[$p.Name] = $true }
        }
        $isReactNative = $deps.ContainsKey("expo") -or $deps.ContainsKey("react-native")
        $stackLabel = if ($isReactNative) { "React Native / Expo" } else { "Web / Node.js" }
        Write-Host "📦 Stack detectada automaticamente: $stackLabel ($targetDir)" -ForegroundColor Cyan

        $hasLintScript = ($pkg.scripts -and ($pkg.scripts.PSObject.Properties.Name -contains "lint"))
        $hasTestScript = ($pkg.scripts -and ($pkg.scripts.PSObject.Properties.Name -contains "test"))
        $hasBuildScript = ($pkg.scripts -and ($pkg.scripts.PSObject.Properties.Name -contains "build"))

        if (-not $SkipLint) {
            if (Test-Path "tsconfig.json") {
                Write-Host "`n[1/3] Executando checagem TypeScript (npx tsc --noEmit)..." -ForegroundColor Yellow
                npx tsc --noEmit
                if ($LASTEXITCODE -ne 0) {
                    Write-Host "❌ Falha na checagem TypeScript." -ForegroundColor Red
                    exit $LASTEXITCODE
                }
                Write-Host "✔ TypeScript sem erros." -ForegroundColor Green
            } else {
                Write-Host "`n[1/3] tsconfig.json não encontrado (pulando tsc)." -ForegroundColor DarkGray
            }

            if ($hasLintScript) {
                Write-Host "`n[2/3] Executando lint (npm run lint)..." -ForegroundColor Yellow
                npm run lint
                if ($LASTEXITCODE -ne 0) {
                    Write-Host "❌ Falha no lint." -ForegroundColor Red
                    exit $LASTEXITCODE
                }
                Write-Host "✔ Lint aprovado." -ForegroundColor Green
            } else {
                Write-Host "`n[2/3] Script 'lint' ausente em package.json (pulando lint)." -ForegroundColor DarkGray
            }
        } else {
            Write-Host "`n[1/3] TypeScript ignorado (-SkipLint)." -ForegroundColor DarkGray
            Write-Host "[2/3] Lint ignorado (-SkipLint)." -ForegroundColor DarkGray
        }

        if (-not $SkipTests) {
            if ($isReactNative) {
                if ($hasTestScript) {
                    Write-Host "`n[3/3] Executando testes RN (npm test -- --ci --watchAll=false)..." -ForegroundColor Yellow
                    npm test -- --ci --watchAll=false
                    if ($LASTEXITCODE -ne 0) {
                        Write-Host "❌ Falha nos testes automatizados." -ForegroundColor Red
                        exit $LASTEXITCODE
                    }
                    Write-Host "✔ Testes RN aprovados." -ForegroundColor Green
                } else {
                    Write-Host "`n[3/3] Script 'test' ausente em package.json (pulando testes)." -ForegroundColor DarkGray
                }
            } else {
                if ($hasBuildScript) {
                    Write-Host "`n[3/3] Executando build de produção (npm run build)..." -ForegroundColor Yellow
                    npm run build
                    if ($LASTEXITCODE -ne 0) {
                        Write-Host "❌ Falha no build de produção." -ForegroundColor Red
                        exit $LASTEXITCODE
                    }
                    Write-Host "✔ Build de produção aprovado." -ForegroundColor Green
                }
                if ($hasTestScript -and ($pkg.scripts.test -notmatch "no test specified")) {
                    Write-Host "`n[3/3+] Executando testes (npm test)..." -ForegroundColor Yellow
                    npm test
                    if ($LASTEXITCODE -ne 0) {
                        Write-Host "❌ Falha nos testes automatizados." -ForegroundColor Red
                        exit $LASTEXITCODE
                    }
                    Write-Host "✔ Testes aprovados." -ForegroundColor Green
                }
            }
        } else {
            Write-Host "`n[3/3] Testes/build ignorados (-SkipTests)." -ForegroundColor DarkGray
        }

        Write-Host "`n=====================================================" -ForegroundColor Green
        Write-Host "  🎉 Gate de Qualidade ($stackLabel) Aprovado!       " -ForegroundColor Green
        Write-Host "=====================================================" -ForegroundColor Green
        exit 0
    }

    if (-not $SkipLint) {
        # 1. Design System Gate (zero cores literais nos diretórios UI configurados/detectados)
        $configuredDirs = @()
        foreach ($d in $YamlConfig.design_system_dirs) {
            $dWin = ($d -replace '/', '\').TrimEnd('\')
            if ($dWin -and (Test-Path $dWin)) {
                $configuredDirs += $dWin
            }
        }

        if ($configuredDirs.Count -eq 0) {
            foreach ($fallbackDir in @("lib\features", "lib\pages", "lib\components", "lib\widgets")) {
                if (Test-Path $fallbackDir) {
                    $configuredDirs += $fallbackDir
                }
            }
        }

        if ($configuredDirs.Count -gt 0) {
            $dirsDisplay = ($configuredDirs | ForEach-Object { $_ -replace '\\', '/' }) -join ", "
            Write-Host "`n[1/4] Executando Design System Gate em $targetDir ($dirsDisplay)..." -ForegroundColor Yellow
            $violations = @()
            $currentRootLen = (Get-Location).Path.Length + 1
            $seenFiles = @{}

            foreach ($uiDir in $configuredDirs) {
                Get-ChildItem -Path $uiDir -Filter "*.dart" -Recurse -File | ForEach-Object {
                    if ($seenFiles.ContainsKey($_.FullName)) { return }
                    $seenFiles[$_.FullName] = $true

                    $relPath = $_.FullName.Substring($currentRootLen) -replace '\\', '/'
                    if (Test-IsIgnoredPath -RelativePath $relPath -IgnoreList $YamlConfig.design_system_ignore) {
                        return
                    }

                    $lineNum = 0
                    foreach ($line in [System.IO.File]::ReadAllLines($_.FullName)) {
                        $lineNum++
                        if ($line -match '^\s*//') { continue }
                        if ($line -match 'Color\(0x' -or $line -match '\bColors\.(?!transparent\b)[A-Za-z0-9_]+') {
                            $violations += "${relPath}:${lineNum}: $($line.Trim())"
                        }
                    }
                }
            }

            if ($violations.Count -gt 0) {
                Write-Host "❌ Violação de Design System ($dirsDisplay):" -ForegroundColor Red
                $violations | ForEach-Object { Write-Host "   $_" -ForegroundColor Red }
                Write-Host "Substitua cores hardcoded (Color(0x...) / Colors.*) pelos tokens semânticos de lib/core/theme/ (_references/brand/DESIGN_SYSTEM.md) ou adicione em design_system_ignore." -ForegroundColor Red
                exit 1
            }
            Write-Host "✔ Design System Gate aprovado (zero cores hardcoded em $dirsDisplay)." -ForegroundColor Green
        } else {
            Write-Host "`n[1/4] Nenhum diretório UI (lib/features, lib/pages, lib/components, lib/widgets) encontrado em $targetDir (pulando Design System Gate)." -ForegroundColor Yellow
        }

        # 2. Formatação (dart format)
        if (-not $SkipFormat) {
            Write-Host "`n[2/4] Verificando formatação em $targetDir (dart format)..." -ForegroundColor Yellow
            dart format --output=none --set-exit-if-changed .
            if ($LASTEXITCODE -ne 0) {
                Write-Host "❌ Falha na formatação Dart. Execute 'dart format .' ou use -SkipFormat." -ForegroundColor Red
                exit $LASTEXITCODE
            }
            Write-Host "✔ Formatação Dart alinhada." -ForegroundColor Green
        } else {
            Write-Host "`n[2/4] Formatação Dart ignorada (-SkipFormat)." -ForegroundColor DarkGray
        }

        # 3. Análise Estática (Dart Analyzer)
        Write-Host "`n[3/4] Executando análise estática em $targetDir (dart analyze)..." -ForegroundColor Yellow
        dart analyze
        if ($LASTEXITCODE -ne 0) {
            Write-Host "❌ Falha na análise estática. Corrija os avisos antes de prosseguir." -ForegroundColor Red
            exit $LASTEXITCODE
        }
        Write-Host "✔ Análise estática limpa sem avisos." -ForegroundColor Green
    } else {
        Write-Host "`n[1/4] Design System Gate ignorado (-SkipLint)." -ForegroundColor DarkGray
        Write-Host "[2/4] Formatação Dart ignorada (-SkipLint)." -ForegroundColor DarkGray
        Write-Host "[3/4] Análise estática ignorada (-SkipLint)." -ForegroundColor DarkGray
    }

    # 4. Bateria de Testes com concorrência segura (-j 1 para isolamento SQLite/Windows)
    if (-not $SkipTests) {
        if (Test-Path "test") {
            Write-Host "`n[4/4] Executando suíte de testes em $targetDir (flutter test -j 1)..." -ForegroundColor Yellow
            flutter test -j 1
            if ($LASTEXITCODE -ne 0) {
                Write-Host "❌ Falha nos testes automatizados." -ForegroundColor Red
                exit $LASTEXITCODE
            }
            Write-Host "✔ Todos os testes passaram com sucesso!" -ForegroundColor Green
        } else {
            Write-Host "`n[4/4] Diretório de testes 'test/' não encontrado em $targetDir (pulando testes)." -ForegroundColor Yellow
        }
    } else {
        Write-Host "`n[4/4] Testes ignorados (-SkipTests)." -ForegroundColor DarkGray
    }

    Write-Host "`n=====================================================" -ForegroundColor Green
    Write-Host "  🎉 Gate de Qualidade Aprovado com Sucesso!         " -ForegroundColor Green
    Write-Host "=====================================================" -ForegroundColor Green
}
finally {
    Pop-Location
}
