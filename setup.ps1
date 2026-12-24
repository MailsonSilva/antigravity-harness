# ==============================================================================
# Antigravity Harness Setup & Update (Windows / PowerShell 5.1+)
# Configura ou atualiza o ambiente Antigravity (v5 Modular) no projeto-alvo.
# Uso:
#   .\setup.ps1                                                     # modo interativo: pergunta qual stack usar
#   .\setup.ps1 -Profile flutter      [-TargetDir <caminho>] [-EntryFile AGENTS.md] [-WithOptionalMcps] [-InitApp]
#   .\setup.ps1 -Profile react-native [-TargetDir <caminho>] [-EntryFile AGENTS.md] [-WithOptionalMcps]
#   .\setup.ps1 -Profile web          [-TargetDir <caminho>] [-EntryFile AGENTS.md] [-Repo <owner/repo>] [-Branch main]
# ==============================================================================

param(
    [Parameter(Mandatory = $false)]
    [string]$Profile = "",

    [Parameter(Mandatory = $false)]
    [string]$TargetDir = (Get-Location).Path,

    [Parameter(Mandatory = $false)]
    [string]$Repo = "MailsonSilva/antigravity-harness",

    [Parameter(Mandatory = $false)]
    [string]$Branch = "main",

    [Parameter(Mandatory = $false)]
    [string]$AppDir = "",

    [Parameter(Mandatory = $false)]
    [string]$Org = "com.example",

    [Parameter(Mandatory = $false)]
    [string]$ProjectName = "",

    [Parameter(Mandatory = $false)]
    [string]$EntryFile = "AGENTS.md",

    [switch]$InitApp,

    [switch]$WithOptionalMcps
)

$ErrorActionPreference = "Stop"
$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$HarnessVersion = "5.0.0"

function Extract-YamlSectionBlock {
    param(
        [string]$YamlPath,
        [string]$SectionName
    )
    if (-not (Test-Path $YamlPath)) { return "" }
    $raw = Get-Content -Path $YamlPath -Raw -Encoding UTF8
    if ($raw -notmatch "(?m)^${SectionName}:\s*$") { return "" }

    $lines = Get-Content -Path $YamlPath -Encoding UTF8
    $capturing = $false
    $block = @()
    foreach ($line in $lines) {
        if (-not $capturing) {
            if ($line -match "^${SectionName}:\s*$") {
                $capturing = $true
                $block += $line
            }
        }
        else {
            if ($line -match '^[a-zA-Z0-9_]+:') {
                break
            }
            $block += $line
        }
    }
    while ($block.Count -gt 0 -and [string]::IsNullOrWhiteSpace($block[$block.Count - 1])) {
        $block = $block[0..($block.Count - 2)]
    }
    return ($block -join "`n")
}

function Extract-WorkflowBlock {
    param([string]$YamlPath)
    if (-not (Test-Path $YamlPath)) { return "" }
    $raw = Get-Content -Path $YamlPath -Raw -Encoding UTF8
    if ($raw -notmatch '(?m)^workflow:\s*$') { return "" }
    return (Extract-YamlSectionBlock -YamlPath $YamlPath -SectionName "workflow")
}

function Extract-WorkspacesBlock {
    param([string]$YamlPath)
    if (-not (Test-Path $YamlPath)) { return "" }
    $raw = Get-Content -Path $YamlPath -Raw -Encoding UTF8
    if ($raw -notmatch '(?m)^workspaces:\s*$') { return "" }
    if ($raw -notmatch 'design_system_dirs:' -and $raw -notmatch 'specs_dir:') { return "" }
    return (Extract-YamlSectionBlock -YamlPath $YamlPath -SectionName "workspaces")
}

function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, $Utf8NoBom)
}

function Get-FileSha256 {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return "" }
    return (Get-FileHash -Path $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Parse-ProfileYaml {
    param([string]$YamlPath)
    $result = @{
        name         = ""
        aliases      = @()
        display_name = ""
        rules_file   = ""
        mcps_default = @()
        mcps_optional = @()
        dir          = Split-Path -Parent $YamlPath
    }
    $section = ""
    $subSection = ""
    foreach ($rawLine in (Get-Content -Path $YamlPath -Encoding UTF8)) {
        $line = $rawLine -replace '\s+#.*$', ''
        if ([string]::IsNullOrWhiteSpace($line)) { continue }

        if ($line -match '^([a-zA-Z0-9_]+):\s*(.*)$') {
            $key = $Matches[1]
            $val = $Matches[2].Trim().Trim('"').Trim("'")
            $section = $key
            $subSection = ""
            if ($key -in @("name", "display_name", "rules_file", "gemini_file") -and $val -ne "") {
                if ($key -eq "gemini_file") {
                    if ([string]::IsNullOrWhiteSpace($result.rules_file)) { $result.rules_file = $val }
                } else {
                    $result[$key] = $val
                }
            }
        }
        elseif ($line -match '^\s{2}([a-zA-Z0-9_]+):\s*(.*)$') {
            $subKey = $Matches[1]
            $subVal = $Matches[2].Trim()
            $subSection = $subKey
            # Suporta lista vazia inline []
            if ($subVal -eq "[]") { continue }
        }
        elseif ($line -match '^\s+-\s+(.+)$') {
            $item = $Matches[1].Trim().Trim('"').Trim("'")
            if ($section -eq "aliases") {
                $result.aliases += $item
            }
            elseif ($section -eq "mcps" -and $subSection -eq "default") {
                $result.mcps_default += $item
            }
            elseif ($section -eq "mcps" -and $subSection -eq "optional") {
                $result.mcps_optional += $item
            }
        }
    }
    return $result
}

function Get-McpCatalog {
    return @{
        dart_mcp = @{
            command     = "dart"
            args        = @("mcp-server")
            description = "Inspeção da árvore de widgets em runtime, resolução de símbolos, pubspec e execução assistida de testes Flutter."
        }
        supabase_mcp = @{
            command     = "npx"
            args        = @("-y", "@supabase/mcp-server-supabase@latest")
            description = "Inspeção de schema Postgres, criação de migrations, políticas RLS, Edge Functions e geração de tipos."
        }
        google_stitch = @{
            command     = "npx"
            args        = @("-y", "@google/stitch-mcp-server")
            env         = @{
                STITCH_REFERENCES_DIR = "./_references/screens"
                STITCH_OUTPUT_DIR     = "./_specs"
            }
            description = "Extração de Design Tokens e fidelidade visual a partir de telas em _references/screens/."
        }
        patrol_mcp = @{
            command     = "dart"
            args        = @("run", "patrol_mcp")
            description = "Testes E2E em dispositivos/emuladores com interação nativa via Patrol MCP."
        }
        graft_ast = @{
            command     = "graft"
            args        = @("mcp", "--watch")
            description = "Navegação em árvore sintática (AST) para localizar chamadas e impactos."
        }
        ai_memory = @{
            command     = "ai-memory"
            args        = @("mcp")
            env         = @{
                AI_MEMORY_DB_PATH = "./.agents/memory/context.db"
            }
            description = "Memória episódica de decisões arquiteturais entre subagentes."
        }
    }
}

$TempCloneDir = $null
try {
    # 1. Resolver fonte (local vs remota)
    $SourceType = "local"
    $HarnessRoot = $PSScriptRoot
    if (-not $HarnessRoot -or -not (Test-Path (Join-Path $HarnessRoot "core"))) {
        $SourceType = "remote"
        $TempCloneDir = Join-Path $env:TEMP ("antigravity-harness-" + [Guid]::NewGuid().ToString("N"))
        $RepoUrl = "https://github.com/$Repo.git"
        Write-Host "`n🌐 Baixando Antigravity Harness ($Repo@$Branch)..." -ForegroundColor Cyan
        git clone --quiet --depth 1 --branch $Branch $RepoUrl $TempCloneDir
        if ($LASTEXITCODE -ne 0) {
            throw "Falha ao clonar $RepoUrl (branch $Branch)."
        }
        $HarnessRoot = $TempCloneDir
    }

    $CoreDir = Join-Path $HarnessRoot "core"
    $ProfilesRoot = Join-Path $HarnessRoot "profiles"
    if (-not (Test-Path $CoreDir) -or -not (Test-Path $ProfilesRoot)) {
        throw "Estrutura inválida em $HarnessRoot (core/ ou profiles/ ausentes)."
    }

    # 2. Descobrir e resolver perfil dinamicamente via profile.yaml
    $ProfileYamls = @(Get-ChildItem -Path $ProfilesRoot -Filter "profile.yaml" -Recurse | Sort-Object FullName)
    $ParsedProfiles = @($ProfileYamls | ForEach-Object { Parse-ProfileYaml -YamlPath $_.FullName })

    if ([string]::IsNullOrWhiteSpace($Profile)) {
        Write-Host "`nSelecione o perfil para este projeto:" -ForegroundColor Cyan
        for ($i = 0; $i -lt $ParsedProfiles.Count; $i++) {
            $p = $ParsedProfiles[$i]
            Write-Host ("  [{0}] {1} — {2}" -f ($i + 1), $p.name, $p.display_name) -ForegroundColor White
        }
        $choice = (Read-Host "Opcao (numero ou nome)").Trim()
        if ($choice -match '^\d+$') {
            $idx = [int]$choice - 1
            if ($idx -ge 0 -and $idx -lt $ParsedProfiles.Count) {
                $Profile = $ParsedProfiles[$idx].name
            }
        }
        if ([string]::IsNullOrWhiteSpace($Profile)) {
            $Profile = $choice
        }
        if (-not $WithOptionalMcps) {
            $mcpAns = (Read-Host "Habilitar MCPs opcionais? [s/N]").Trim()
            if ($mcpAns -match '^(s|sim|y|yes)$') {
                $WithOptionalMcps = $true
            }
        }
        if (($Profile -in @("flutter", "mobile")) -and (-not $InitApp) -and (-not (Test-Path (Join-Path $TargetDir "pubspec.yaml")))) {
            $initAns = (Read-Host "Executar scaffolding inicial Flutter (-InitApp)? [s/N]").Trim()
            if ($initAns -match '^(s|sim|y|yes)$') {
                $InitApp = $true
            }
        }
    }

    $SelectedProfile = $null
    foreach ($parsed in $ParsedProfiles) {
        if ($parsed.name -eq $Profile -or ($parsed.aliases -contains $Profile)) {
            $SelectedProfile = $parsed
            break
        }
    }
    if (-not $SelectedProfile) {
        $available = ($ParsedProfiles | ForEach-Object { $_.name }) -join ", "
        throw "Perfil '$Profile' não encontrado. Perfis disponíveis: $available"
    }

    $ProfileName = $SelectedProfile.name
    $SelectedProfileDir = $SelectedProfile.dir
    $ProfileMd = $SelectedProfile.rules_file
    if ([string]::IsNullOrWhiteSpace($EntryFile)) { $EntryFile = "AGENTS.md" }
    $EntryFile = $EntryFile.Trim()

    if (-not (Test-Path $TargetDir)) {
        New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
    }
    $TargetDir = (Resolve-Path $TargetDir).Path

    Write-Host "`n🚀 Configurando Antigravity Harness ($ProfileName)..." -ForegroundColor Cyan
    Write-Host "📁 Destino: $TargetDir" -ForegroundColor DarkGray

    $AgentsDir = Join-Path $TargetDir ".agents"
    $WorkflowsDir = Join-Path $AgentsDir "workflows"
    $SkillsDir = Join-Path $AgentsDir "skills"
    $SpecsDir = Join-Path $TargetDir "_specs"
    $ManifestPath = Join-Path $AgentsDir ".harness-manifest.json"

    # 3. Carregar manifesto anterior (se existir) e criar backup de arquivos gerenciados
    $PreviousManifest = $null
    $InstalledAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    if (Test-Path $ManifestPath) {
        try {
            $PreviousManifest = Get-Content -Path $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($PreviousManifest.installedAt) {
                $InstalledAt = $PreviousManifest.installedAt
            }
        } catch {
            Write-Warning "Manifesto anterior inválido; será recriado."
        }
    }

    $BackupCandidates = @($EntryFile, ".agents\workflows", ".agents\sub_agents", ".agents\mcp.json", ".agents\mcp_config.json", ".agents\harness.yaml", ".agents\rules", "harness-studio.html")
    if ($EntryFile -ne "GEMINI.md") { $BackupCandidates += "GEMINI.md" }
    $HasExisting = $false
    foreach ($c in $BackupCandidates) {
        if (Test-Path (Join-Path $TargetDir $c)) { $HasExisting = $true; break }
    }
    if ($HasExisting) {
        $BackupDir = Join-Path $env:TEMP ("harness-backup-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
        New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
        foreach ($c in $BackupCandidates) {
            $src = Join-Path $TargetDir $c
            if (Test-Path $src) {
                $dst = Join-Path $BackupDir $c
                $dstParent = Split-Path -Parent $dst
                if (-not (Test-Path $dstParent)) { New-Item -ItemType Directory -Path $dstParent -Force | Out-Null }
                Copy-Item -Path $src -Destination $dst -Recurse -Force
            }
        }
        Write-Host "🛟 Backup criado em: $BackupDir" -ForegroundColor DarkGray
    }

    # Limpar sobras legadas v3 conhecidas antes de instalar v4
    $LegacyV3Files = @(
        ".agents\rules\global.md",
        ".agents\rules\mobile.md",
        ".agents\rules\web.md",
        ".agents\workflows\dev-cycle.yaml"
    )
    foreach ($legacyRel in $LegacyV3Files) {
        $legacyFull = Join-Path $TargetDir $legacyRel
        if (Test-Path $legacyFull) {
            Remove-Item -Path $legacyFull -Force
        }
    }
    $LegacyRulesDir = Join-Path $AgentsDir "rules"
    if ((Test-Path $LegacyRulesDir) -and (@(Get-ChildItem -Path $LegacyRulesDir -Force).Count -eq 0)) {
        Remove-Item -Path $LegacyRulesDir -Force
    }

    New-Item -ItemType Directory -Path $AgentsDir, $WorkflowsDir, $SkillsDir, $SpecsDir -Force | Out-Null

    $ManagedFiles = @()
    $ManagedSkills = @()

    # 4. Copiar Workflows Core
    Write-Host "📦 Atualizando workflows (plan.md e orchestrate.md)..." -ForegroundColor Green
    Get-ChildItem -Path (Join-Path $CoreDir "workflows") -File | ForEach-Object {
        $destFile = Join-Path $WorkflowsDir $_.Name
        Copy-Item -Path $_.FullName -Destination $destFile -Force
        $ManagedFiles += @{ path = ".agents/workflows/$($_.Name)"; sha256 = (Get-FileSha256 $destFile) }
    }

    # 4.1 Copiar Subagentes Canônicos (core/sub_agents -> .agents/sub_agents)
    $SubAgentsSourceDir = Join-Path $CoreDir "sub_agents"
    if (Test-Path $SubAgentsSourceDir) {
        $SubAgentsDestDir = Join-Path $AgentsDir "sub_agents"
        if (Test-Path $SubAgentsDestDir) { Remove-Item -Path $SubAgentsDestDir -Recurse -Force }
        New-Item -ItemType Directory -Path $SubAgentsDestDir -Force | Out-Null
        Get-ChildItem -Path $SubAgentsSourceDir -Directory | ForEach-Object {
            $dstAgentDir = Join-Path $SubAgentsDestDir $_.Name
            Copy-Item -Path $_.FullName -Destination $dstAgentDir -Recurse -Force
            $dstAgentMd = Join-Path $dstAgentDir "AGENT.md"
            if (Test-Path $dstAgentMd) {
                $ManagedFiles += @{ path = ".agents/sub_agents/$($_.Name)/AGENT.md"; sha256 = (Get-FileSha256 $dstAgentMd) }
            }
        }
    }

    # 5. Copiar Skills Core -> .agents/skills/ e Skills de Stack -> .agents/skills_library/ (sob demanda)
    Write-Host "🧠 Instalando skills core e biblioteca sob demanda ($ProfileName)..." -ForegroundColor Green
    $SkillsLibraryDir = Join-Path $AgentsDir "skills_library"
    New-Item -ItemType Directory -Path $SkillsLibraryDir -Force | Out-Null
    $SkillsLibrary = @()

    $CoreSkillsDir = Join-Path $CoreDir "skills"
    if (Test-Path $CoreSkillsDir) {
        Get-ChildItem -Path $CoreSkillsDir -Directory | ForEach-Object {
            $destSkill = Join-Path $SkillsDir $_.Name
            if (Test-Path $destSkill) { Remove-Item -Path $destSkill -Recurse -Force }
            Copy-Item -Path $_.FullName -Destination $destSkill -Recurse -Force
            if ($ManagedSkills -notcontains $_.Name) {
                $ManagedSkills += $_.Name
            }
        }
    }

    $ProfileSkillsDir = Join-Path $SelectedProfileDir "skills"
    if (Test-Path $ProfileSkillsDir) {
        Get-ChildItem -Path $ProfileSkillsDir -Directory | ForEach-Object {
            $destLibSkill = Join-Path $SkillsLibraryDir $_.Name
            if (Test-Path $destLibSkill) { Remove-Item -Path $destLibSkill -Recurse -Force }
            Copy-Item -Path $_.FullName -Destination $destLibSkill -Recurse -Force
            if ($SkillsLibrary -notcontains $_.Name) {
                $SkillsLibrary += $_.Name
            }
        }
    }

    # Remover apenas skills antigas que pertenciam ao manifesto anterior e saíram do conjunto core
    if ($PreviousManifest -and $PreviousManifest.managedSkills) {
        foreach ($oldSkill in $PreviousManifest.managedSkills) {
            if ($ManagedSkills -notcontains $oldSkill) {
                $oldPath = Join-Path $SkillsDir $oldSkill
                if (Test-Path $oldPath) {
                    Remove-Item -Path $oldPath -Recurse -Force
                }
            }
        }
    }
    if ($PreviousManifest -and $PreviousManifest.skillsLibrary) {
        foreach ($oldLibSkill in $PreviousManifest.skillsLibrary) {
            if ($SkillsLibrary -notcontains $oldLibSkill) {
                $oldLibPath = Join-Path $SkillsLibraryDir $oldLibSkill
                if (Test-Path $oldLibPath) {
                    Remove-Item -Path $oldLibPath -Recurse -Force
                }
            }
        }
    }

    # 6. Gerar arquivo de diretrizes unificado na raiz (padrão neutro: AGENTS.md; configurável via -EntryFile)
    Write-Host "📝 Gerando $EntryFile na raiz do projeto..." -ForegroundColor Green
    $BaseMdContent = (Get-Content -Path (Join-Path $CoreDir "AGENTS.base.md") -Raw -Encoding UTF8).TrimEnd()
    $ProfileMdContent = (Get-Content -Path (Join-Path $SelectedProfileDir $ProfileMd) -Raw -Encoding UTF8).TrimEnd()
    $UnifiedRulesMd = "$BaseMdContent`n`n---`n`n$ProfileMdContent`n"

    $ResolvedAppDir = "."
    if ($ProfileName -eq "flutter") {
        $ResolvedAppDir = $AppDir
        if ([string]::IsNullOrWhiteSpace($ResolvedAppDir)) {
            if (Test-Path (Join-Path $TargetDir "apps\mobile\pubspec.yaml")) {
                $ResolvedAppDir = "apps/mobile"
            } else {
                $ResolvedAppDir = "."
            }
        }
        $bt = [char]96
        $UnifiedRulesMd += "`n---`n`n## Workspace Flutter Detectado`n- Diretório do pacote Dart/Flutter: " + $bt + $ResolvedAppDir + $bt + " (execute " + $bt + "flutter test" + $bt + " e " + $bt + "dart analyze" + $bt + " a partir deste caminho).`n"
    }

    $TargetEntryFile = Join-Path $TargetDir $EntryFile
    $TargetEntryParent = Split-Path -Parent $TargetEntryFile
    if (-not (Test-Path $TargetEntryParent)) {
        New-Item -ItemType Directory -Path $TargetEntryParent -Force | Out-Null
    }
    Write-Utf8NoBom -Path $TargetEntryFile -Content $UnifiedRulesMd
    $EntryFileRel = $EntryFile -replace '\\', '/'
    $ManagedFiles += @{ path = $EntryFileRel; sha256 = (Get-FileSha256 $TargetEntryFile) }

    if ($EntryFileRel -ne "GEMINI.md" -and (Test-Path (Join-Path $TargetDir "GEMINI.md"))) {
        Write-Warning "Detectado 'GEMINI.md' legado na raiz (preservado). As diretrizes v5 foram geradas em '$EntryFileRel'; revise ou remova o arquivo antigo se não for mais usado."
    }

    # 7. Gerar .agents/mcp.json (MCPs pesados estritamente opt-in)
    $McpCatalog = Get-McpCatalog
    $SelectedMcps = [ordered]@{}
    $SelectedMcpKeys = @()
    foreach ($m in $SelectedProfile.mcps_default) {
        if ($McpCatalog.ContainsKey($m) -and ($SelectedMcpKeys -notcontains $m)) {
            $SelectedMcps[$m] = $McpCatalog[$m]
            $SelectedMcpKeys += $m
        }
    }
    if ($WithOptionalMcps) {
        foreach ($m in $SelectedProfile.mcps_optional) {
            if ($McpCatalog.ContainsKey($m) -and ($SelectedMcpKeys -notcontains $m)) {
                $SelectedMcps[$m] = $McpCatalog[$m]
                $SelectedMcpKeys += $m
            }
        }
    }
    $McpJsonObj = @{ mcpServers = $SelectedMcps }
    $McpJsonContent = $McpJsonObj | ConvertTo-Json -Depth 6
    $McpJsonPath = Join-Path $AgentsDir "mcp.json"
    Write-Utf8NoBom -Path $McpJsonPath -Content $McpJsonContent
    $ManagedFiles += @{ path = ".agents/mcp.json"; sha256 = (Get-FileSha256 $McpJsonPath) }

    # Padrão oficial Google Antigravity (mcp_config.json) mantido em paridade
    $McpConfigPath = Join-Path $AgentsDir "mcp_config.json"
    Write-Utf8NoBom -Path $McpConfigPath -Content $McpJsonContent
    $ManagedFiles += @{ path = ".agents/mcp_config.json"; sha256 = (Get-FileSha256 $McpConfigPath) }

    # 7.1 Gerar/sincronizar .agents/harness.yaml (preservando workflow e workspaces customizados)
    $HarnessYamlPath = Join-Path $AgentsDir "harness.yaml"
    $WorkflowBlock = Extract-WorkflowBlock -YamlPath $HarnessYamlPath
    if ([string]::IsNullOrWhiteSpace($WorkflowBlock)) {
        $WorkflowBlock = @"
workflow:
  stop_gate: "always"        # always | medium_and_large | off
  require_plan: true
  require_tasks: true
  independent_qa: true
  qa_device_check: "auto"    # auto | always | never
  specs_dir: "_specs"        # ou "docs/specs" (fallback unificado)
"@.TrimEnd()
    }

    $WorkspacesBlock = Extract-WorkspacesBlock -YamlPath $HarnessYamlPath
    if ([string]::IsNullOrWhiteSpace($WorkspacesBlock)) {
        if ($ProfileName -eq "flutter") {
            $WsPath = if ($ResolvedAppDir -eq ".") { "./" } else { $ResolvedAppDir }
            $AppAbsPath = if ($ResolvedAppDir -eq ".") { $TargetDir } else { Join-Path $TargetDir $ResolvedAppDir }
            $DetectedUiDirs = @()
            foreach ($candidateDir in @("lib/features", "lib/pages", "lib/components", "lib/widgets")) {
                $candidateAbs = Join-Path $AppAbsPath ($candidateDir -replace '/', '\')
                if (Test-Path $candidateAbs) {
                    $DetectedUiDirs += "`"$candidateDir`""
                }
            }
            if ($DetectedUiDirs.Count -eq 0) {
                $DetectedUiDirs = @('"lib/features"')
            }
            $DsDirsInline = "[" + ($DetectedUiDirs -join ", ") + "]"
            $WorkspacesBlock = @"
workspaces:
  mobile:
    path: "$WsPath"
    design_system_dirs: $DsDirsInline
    design_system_ignore: []
    specs_dir: "_specs"
    state_management: "auto"
"@.TrimEnd()
        }
        elseif ($ProfileName -eq "react-native") {
            $WorkspacesBlock = @"
workspaces:
  mobile:
    path: "./"
    specs_dir: "_specs"
"@.TrimEnd()
        }
        else {
            $WorkspacesBlock = @"
workspaces:
  web:
    path: "./"
    specs_dir: "_specs"
"@.TrimEnd()
        }
    }

    $McpYamlSection = if ($SelectedMcpKeys.Count -eq 0) {
        "mcp_servers: []"
    } else {
        "mcp_servers:`n" + (($SelectedMcpKeys | ForEach-Object { "  - $_" }) -join "`n")
    }
    $SortedManagedSkills = @($ManagedSkills | Sort-Object)
    $SkillsYamlSection = if ($SortedManagedSkills.Count -eq 0) {
        "skills: []"
    } else {
        "skills:`n" + (($SortedManagedSkills | ForEach-Object { "  - $_" }) -join "`n")
    }
    $SortedSkillsLibrary = @($SkillsLibrary | Sort-Object)
    $SkillsLibraryYamlSection = if ($SortedSkillsLibrary.Count -eq 0) {
        "skills_library: []"
    } else {
        "skills_library:`n" + (($SortedSkillsLibrary | ForEach-Object { "  - $_" }) -join "`n")
    }

    $HarnessYamlContent = @"
version: "$HarnessVersion"
profile: "$ProfileName"
$WorkflowBlock
$WorkspacesBlock
$McpYamlSection
$SkillsYamlSection
$SkillsLibraryYamlSection
"@
    Write-Utf8NoBom -Path $HarnessYamlPath -Content $HarnessYamlContent
    $ManagedFiles += @{ path = ".agents/harness.yaml"; sha256 = (Get-FileSha256 $HarnessYamlPath) }

    # 8. Copiar harness-studio.html, COMANDOS.md e inicializar templates somente se não existirem
    $StudioSource = Join-Path $HarnessRoot "harness-studio.html"
    if (Test-Path $StudioSource) {
        $StudioDest = Join-Path $TargetDir "harness-studio.html"
        Copy-Item -Path $StudioSource -Destination $StudioDest -Force
        $ManagedFiles += @{ path = "harness-studio.html"; sha256 = (Get-FileSha256 $StudioDest) }
    }

    $ComandosSource = Join-Path $HarnessRoot "COMANDOS.md"
    if (Test-Path $ComandosSource) {
        $ComandosDest = Join-Path $AgentsDir "COMANDOS.md"
        Copy-Item -Path $ComandosSource -Destination $ComandosDest -Force
        $ManagedFiles += @{ path = ".agents/COMANDOS.md"; sha256 = (Get-FileSha256 $ComandosDest) }
    }

    $ScriptsSourceDir = Join-Path $CoreDir "scripts"
    if (Test-Path $ScriptsSourceDir) {
        $ScriptsDestDir = Join-Path $AgentsDir "scripts"
        New-Item -ItemType Directory -Path $ScriptsDestDir -Force | Out-Null
        foreach ($scriptName in @("verify.ps1", "verify.sh", "worktree.ps1", "worktree.sh")) {
            $scriptSrc = Join-Path $ScriptsSourceDir $scriptName
            if (Test-Path $scriptSrc) {
                $scriptDest = Join-Path $ScriptsDestDir $scriptName
                Copy-Item -Path $scriptSrc -Destination $scriptDest -Force
                $ManagedFiles += @{ path = ".agents/scripts/$scriptName"; sha256 = (Get-FileSha256 $scriptDest) }
            }
        }
    }

    $RuntimeTemplate = Join-Path $CoreDir "templates\runtime.json"
    $TargetRuntime = Join-Path $AgentsDir "runtime.json"
    if ((Test-Path $RuntimeTemplate) -and -not (Test-Path $TargetRuntime)) {
        Copy-Item -Path $RuntimeTemplate -Destination $TargetRuntime -Force
    }

    # Garantir .worktrees/ no .gitignore (exceção pontual da Esteira AI Squad, sem alterar outras regras)
    $TargetGitignore = Join-Path $TargetDir ".gitignore"
    if (Test-Path $TargetGitignore) {
        $giContent = [System.IO.File]::ReadAllText($TargetGitignore, $Utf8NoBom)
        if ($giContent -notmatch '(?m)^\.worktrees/?\r?$') {
            $prefix = if ($giContent.Length -gt 0 -and -not $giContent.EndsWith("`n")) { "`n" } else { "" }
            $entry = "${prefix}# Esteira AI Squad (Git Worktrees)`n.worktrees/`n"
            [System.IO.File]::WriteAllText($TargetGitignore, ($giContent + $entry), $Utf8NoBom)
        }
    }
    else {
        Write-Utf8NoBom -Path $TargetGitignore -Content "# Esteira AI Squad (Git Worktrees)`n.worktrees/`n"
    }

    $BoardTemplate = Join-Path $CoreDir "templates\board.json"
    $TargetBoard = Join-Path $SpecsDir "board.json"
    if ((Test-Path $BoardTemplate) -and -not (Test-Path $TargetBoard)) {
        Copy-Item -Path $BoardTemplate -Destination $TargetBoard -Force
    }

    $PrdTemplate = Join-Path $CoreDir "templates\prd-template.md"
    $TargetPrdTemplate = Join-Path $SpecsDir "PRD.template.md"
    if ((Test-Path $PrdTemplate) -and -not (Test-Path $TargetPrdTemplate)) {
        Copy-Item -Path $PrdTemplate -Destination $TargetPrdTemplate -Force
    }

    $LegacyTaskBoardMd = Join-Path $SpecsDir "task-board.md"
    if (Test-Path $LegacyTaskBoardMd) {
        Write-Warning "Detectado '_specs/task-board.md' legado (preservado). A governança v5 usa '_specs/board.json'; recomenda-se arquivar o arquivo antigo para evitar ambiguidade."
    }

    $BrainTemplate = Join-Path $CoreDir "templates\PROJECT_BRAIN.md"
    $TargetBrain = Join-Path $AgentsDir "PROJECT_BRAIN.md"
    if ((Test-Path $BrainTemplate) -and -not (Test-Path $TargetBrain)) {
        Copy-Item -Path $BrainTemplate -Destination $TargetBrain -Force
    }

    $AssistantTemplate = Join-Path $CoreDir "templates\assistant.md"
    $TargetAssistant = Join-Path $AgentsDir "assistant.md"
    if ((Test-Path $AssistantTemplate) -and -not (Test-Path $TargetAssistant)) {
        Copy-Item -Path $AssistantTemplate -Destination $TargetAssistant -Force
    }

    $FeedbackTemplate = Join-Path $CoreDir "templates\HARNESS_FEEDBACK.md"
    $TargetFeedback = Join-Path $AgentsDir "HARNESS_FEEDBACK.md"
    if ((Test-Path $FeedbackTemplate) -and -not (Test-Path $TargetFeedback)) {
        Copy-Item -Path $FeedbackTemplate -Destination $TargetFeedback -Force
    }

    $ExperienceDir = Join-Path $AgentsDir "experience"
    New-Item -ItemType Directory -Path $ExperienceDir -Force | Out-Null
    $ExperienceTemplate = Join-Path $CoreDir "templates\EXPERIENCE.md"
    $TargetExperienceTemplate = Join-Path $ExperienceDir "EXPERIENCE.template.md"
    if ((Test-Path $ExperienceTemplate) -and -not (Test-Path $TargetExperienceTemplate)) {
        Copy-Item -Path $ExperienceTemplate -Destination $TargetExperienceTemplate -Force
    }

    $RefBrandDir = Join-Path $TargetDir "_references\brand"
    $RefScreensDir = Join-Path $TargetDir "_references\screens"
    New-Item -ItemType Directory -Path $RefBrandDir, $RefScreensDir -Force | Out-Null
    $DesignTemplate = Join-Path $CoreDir "templates\DESIGN_SYSTEM.md"
    $TargetDesignSystem = Join-Path $RefBrandDir "DESIGN_SYSTEM.md"
    if ((Test-Path $DesignTemplate) -and -not (Test-Path $TargetDesignSystem)) {
        Copy-Item -Path $DesignTemplate -Destination $TargetDesignSystem -Force
    }

    # 8.1 Scaffolding inicial do app Flutter (-InitApp)
    if ($InitApp -and $ProfileName -eq "flutter") {
        $TargetAppPath = if ([string]::IsNullOrWhiteSpace($AppDir)) { $TargetDir } else { Join-Path $TargetDir $AppDir }
        if (-not (Test-Path $TargetAppPath)) {
            New-Item -ItemType Directory -Path $TargetAppPath -Force | Out-Null
        }

        if (-not (Test-Path (Join-Path $TargetAppPath "pubspec.yaml"))) {
            $RawName = if ([string]::IsNullOrWhiteSpace($ProjectName)) { Split-Path -Leaf $TargetAppPath } else { $ProjectName }
            $ResolvedProjectName = (($RawName.ToLowerInvariant() -replace '[^a-z0-9]+', '_') -replace '^_+|_+$', '')
            if ([string]::IsNullOrWhiteSpace($ResolvedProjectName) -or ($ResolvedProjectName -match '^[0-9]')) {
                $ResolvedProjectName = "flutter_app"
            }

            if (Get-Command flutter -ErrorAction SilentlyContinue) {
                Write-Host "📱 Executando flutter create ($ResolvedProjectName)..." -ForegroundColor Green
                flutter create --org $Org --project-name $ResolvedProjectName $TargetAppPath
                if ($LASTEXITCODE -ne 0) {
                    Write-Warning "flutter create retornou código $LASTEXITCODE; prosseguindo com criação das pastas."
                }
            } else {
                Write-Warning "Comando 'flutter' não encontrado no PATH; criando apenas estrutura de pastas."
            }
        }

        $FlutterFolders = @(
            "lib\core\database", "lib\core\errors", "lib\core\network", "lib\core\theme",
            "lib\features", "test\core", "test\features", "integration_test"
        )
        foreach ($folder in $FlutterFolders) {
            New-Item -ItemType Directory -Path (Join-Path $TargetAppPath $folder) -Force | Out-Null
        }
        New-Item -ItemType Directory -Path (Join-Path $TargetDir "_references\brand"), (Join-Path $TargetDir "_references\screens") -Force | Out-Null
    }

    # 9. Gravar manifesto .agents/.harness-manifest.json
    $ManifestObj = [ordered]@{
        schemaVersion       = 1
        harnessVersion      = $HarnessVersion
        profile             = $ProfileName
        entryFile           = $EntryFileRel
        source              = [ordered]@{
            type   = $SourceType
            repo   = $Repo
            branch = $Branch
        }
        installedAt         = $InstalledAt
        updatedAt           = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
        optionalMcpsEnabled = [bool]$WithOptionalMcps
        managedFiles        = $ManagedFiles
        managedSkills       = $SortedManagedSkills
        skillsLibrary       = $SortedSkillsLibrary
    }
    Write-Utf8NoBom -Path $ManifestPath -Content ($ManifestObj | ConvertTo-Json -Depth 6)

    Write-Host "`n✅ Antigravity Harness v5 configurado com sucesso!" -ForegroundColor Cyan
    Write-Host "   - Perfil ativo: $ProfileName" -ForegroundColor White
    Write-Host "   - Diretrizes:   $TargetEntryFile" -ForegroundColor White
    Write-Host "   - Manifesto:    $ManifestPath" -ForegroundColor White
    Write-Host "   - MCPs opt-in:  $([bool]$WithOptionalMcps)`n" -ForegroundColor White
}
finally {
    if ($TempCloneDir -and (Test-Path $TempCloneDir)) {
        Remove-Item -Path $TempCloneDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
