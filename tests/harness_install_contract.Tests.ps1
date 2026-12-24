$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$SetupScript = Join-Path $RepoRoot "setup.ps1"

function Parse-HarnessYamlContract {
    param([string]$Path)

    $result = @{
        version     = ""
        profile     = ""
        mcp_servers    = @()
        skills         = @()
        skills_library = @()
        workspaces     = @{}
        workflow       = @{}
        raw            = (Get-Content -Path $Path -Raw -Encoding UTF8)
    }

    $section = ""
    $subSection = ""
    foreach ($rawLine in (Get-Content -Path $Path -Encoding UTF8)) {
        $line = $rawLine -replace '\s+#.*$', ''
        if ([string]::IsNullOrWhiteSpace($line)) { continue }

        if ($line -match '^([a-zA-Z0-9_]+):\s*(.*)$') {
            $key = $Matches[1]
            $val = $Matches[2].Trim().Trim('"').Trim("'")
            $section = $key
            $subSection = ""
            if ($key -in @("version", "profile") -and $val -ne "") {
                $result[$key] = $val
            }
        }
        elseif ($line -match '^\s{2}([a-zA-Z0-9_]+):\s*(.*)$') {
            $subSection = $Matches[1]
            $subVal = $Matches[2].Trim()
            if ($section -eq "workspaces" -and -not $result.workspaces.ContainsKey($subSection)) {
                $result.workspaces[$subSection] = @{}
            }
            elseif ($section -eq "workflow") {
                $result.workflow[$subSection] = $subVal
            }
        }
        elseif ($line -match '^\s{4}([a-zA-Z0-9_]+):\s*(.*)$' -and $section -eq "workspaces" -and $subSection) {
            $wsKey = $Matches[1]
            $wsVal = $Matches[2].Trim()
            $result.workspaces[$subSection][$wsKey] = $wsVal
        }
        elseif ($line -match '^\s+-\s+(.+)$') {
            $item = $Matches[1].Trim().Trim('"').Trim("'")
            if ($section -eq "mcp_servers") {
                $result.mcp_servers += $item
            }
            elseif ($section -eq "skills") {
                $result.skills += $item
            }
            elseif ($section -eq "skills_library") {
                $result.skills_library += $item
            }
        }
    }

    return $result
}

function New-TempHarnessTarget {
    $dir = Join-Path $env:TEMP ("harness-install-test-" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    return $dir
}

Describe "Test-FlutterProfileParity" {
    It "instala perfil flutter com paridade 100% entre harness.yaml, manifest, skills e mcp.json (default)" {
        $tmpDir = New-TempHarnessTarget
        try {
            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null

            $harnessYamlPath = Join-Path $tmpDir ".agents\harness.yaml"
            $manifestPath = Join-Path $tmpDir ".agents\.harness-manifest.json"
            $mcpJsonPath = Join-Path $tmpDir ".agents\mcp.json"
            $skillsDir = Join-Path $tmpDir ".agents\skills"
            $entryPath = Join-Path $tmpDir "AGENTS.md"
            $legacyWebRule = Join-Path $tmpDir ".agents\rules\web.md"

            $legacyWebRule | Should Not Exist
            $harnessYamlPath | Should Exist
            $manifestPath | Should Exist
            $mcpJsonPath | Should Exist
            $entryPath | Should Exist

            (Get-Content -Path $entryPath -Raw -Encoding UTF8) | Should Not Match "web_performance_seo"

            $manifest = Get-Content -Path $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $yaml = Parse-HarnessYamlContract -Path $harnessYamlPath

            $yaml.version | Should Be "5.0.0"
            $manifest.harnessVersion | Should Be "5.0.0"
            $yaml.profile | Should Be "flutter"
            $manifest.profile | Should Be "flutter"
            $manifest.entryFile | Should Be "AGENTS.md"

            $diskSkills = @(Get-ChildItem -Path $skillsDir -Directory | Select-Object -ExpandProperty Name | Sort-Object)
            $manifestSkills = @($manifest.managedSkills | Sort-Object)
            $yamlSkills = @($yaml.skills | Sort-Object)

            $diskSkills.Count | Should Be 4
            ($yamlSkills -join ",") | Should Be ($manifestSkills -join ",")
            ($diskSkills -join ",") | Should Be ($manifestSkills -join ",")

            $skillsLibDir = Join-Path $tmpDir ".agents\skills_library"
            $skillsLibDir | Should Exist
            $diskLibSkills = @(Get-ChildItem -Path $skillsLibDir -Directory | Select-Object -ExpandProperty Name | Sort-Object)
            $manifestLibSkills = @($manifest.skillsLibrary | Sort-Object)
            $yamlLibSkills = @($yaml.skills_library | Sort-Object)

            $diskLibSkills.Count | Should Be 24
            ($yamlLibSkills -join ",") | Should Be ($manifestLibSkills -join ",")
            ($diskLibSkills -join ",") | Should Be ($manifestLibSkills -join ",")

            $mcpJson = Get-Content -Path $mcpJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $mcpKeys = @($mcpJson.mcpServers.PSObject.Properties.Name | Sort-Object)
            $yamlMcps = @($yaml.mcp_servers | Sort-Object)
            ($yamlMcps -join ",") | Should Be ($mcpKeys -join ",")

            $yaml.workspaces.ContainsKey("mobile") | Should Be $true
            $yaml.workspaces["mobile"].ContainsKey("design_system_dirs") | Should Be $true
            $yaml.workspaces["mobile"].ContainsKey("design_system_ignore") | Should Be $true
            $yaml.workspaces["mobile"].ContainsKey("specs_dir") | Should Be $true
            $yaml.workspaces["mobile"].ContainsKey("state_management") | Should Be $true

            $yaml.workflow["stop_gate"] | Should Be '"always"'
            $yaml.workflow["require_plan"] | Should Be "true"
            $yaml.workflow["require_tasks"] | Should Be "true"
            $yaml.workflow["independent_qa"] | Should Be "true"
            $yaml.workflow["qa_device_check"] | Should Be '"auto"'
            $yaml.workflow["specs_dir"] | Should Be '"_specs"'

            (Join-Path $tmpDir ".agents\runtime.json") | Should Exist
            (Join-Path $tmpDir ".agents\scripts\worktree.ps1") | Should Exist
            (Join-Path $tmpDir ".agents\scripts\worktree.sh") | Should Exist
            foreach ($agent in @("executive", "architect", "orchestrator", "frontend", "backend", "worker", "qa-independent", "reviewer", "security", "memory")) {
                (Join-Path $tmpDir ".agents\sub_agents\$agent\AGENT.md") | Should Exist
            }
            foreach ($wf in @("lead.md", "prd.md", "plan.md", "orchestrate.md", "auth-login.md", "project-setup.md", "ci-cd-pipeline.md")) {
                (Join-Path $tmpDir ".agents\workflows\$wf") | Should Exist
            }
            (Join-Path $tmpDir "_specs\PRD.template.md") | Should Exist
            (Join-Path $tmpDir ".agents\assistant.md") | Should Exist
            (Join-Path $tmpDir ".gitignore") | Should Exist
            (Get-Content -Path (Join-Path $tmpDir ".gitignore") -Raw -Encoding UTF8) | Should Match '(?m)^\.worktrees/?$'
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    It "sincroniza mcp_servers com mcp.json quando -WithOptionalMcps esta ativo" {
        $tmpDir = New-TempHarnessTarget
        try {
            & $SetupScript -Profile flutter -TargetDir $tmpDir -WithOptionalMcps | Out-Null

            $harnessYamlPath = Join-Path $tmpDir ".agents\harness.yaml"
            $mcpJsonPath = Join-Path $tmpDir ".agents\mcp.json"

            $yaml = Parse-HarnessYamlContract -Path $harnessYamlPath
            $mcpJson = Get-Content -Path $mcpJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

            $mcpKeys = @($mcpJson.mcpServers.PSObject.Properties.Name | Sort-Object)
            $yamlMcps = @($yaml.mcp_servers | Sort-Object)

            ($mcpKeys.Count -gt 1) | Should Be $true
            ($yamlMcps -join ",") | Should Be ($mcpKeys -join ",")
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}

Describe "Test-UpgradePreservesLocalState" {
    It "preserva estado local, design_system_dirs customizado e remove sobras legadas v3 no upgrade" {
        $tmpDir = New-TempHarnessTarget
        try {
            $utf8NoBom = [System.Text.UTF8Encoding]::new($false)

            $localFiles = @{
                "_specs\board.json"                          = '{"schemaVersion":1,"lastModified":"2026-12-01T00:00:00Z","columns":{"backlog":[{"id":"LOCAL-1"}]}}'
                "_specs\SPEC.md"                             = "# SPEC Local Customizada`nNao sobrescrever."
                ".agents\PROJECT_BRAIN.md"                   = "# PROJECT BRAIN LOCAL`nInvariante customizada."
                ".agents\HARNESS_FEEDBACK.md"                = "# FEEDBACK LOCAL`nEntrada pendente."
                "_references\brand\DESIGN_SYSTEM.md"         = "# DESIGN SYSTEM LOCAL`nCor primaria: #112233."
                ".agents\skills\custom-local-skill\SKILL.md" = "---`nname: custom-local-skill`n---`nSkill local."
            }

            foreach ($rel in $localFiles.Keys) {
                $full = Join-Path $tmpDir $rel
                $parent = Split-Path -Parent $full
                if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
                [System.IO.File]::WriteAllText($full, $localFiles[$rel], $utf8NoBom)
            }

            $customHarnessYaml = @"
version: "3.3-google-antigravity"
profile: "flutter"
workspaces:
  mobile:
    path: "./"
    design_system_dirs: ["lib/pages"]
    design_system_ignore: ["lib/pages/legacy.dart"]
    specs_dir: "docs/specs"
    state_management: "provider"
mcp_servers:
  - google_stitch
skills:
  - web_performance_seo
"@
            [System.IO.File]::WriteAllText((Join-Path $tmpDir ".agents\harness.yaml"), $customHarnessYaml, $utf8NoBom)

            $legacyFiles = @(
                ".agents\rules\global.md",
                ".agents\rules\mobile.md",
                ".agents\rules\web.md",
                ".agents\workflows\dev-cycle.yaml"
            )
            foreach ($rel in $legacyFiles) {
                $full = Join-Path $tmpDir $rel
                $parent = Split-Path -Parent $full
                if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
                [System.IO.File]::WriteAllText($full, "legacy v3", $utf8NoBom)
            }

            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null

            foreach ($rel in $localFiles.Keys) {
                $full = Join-Path $tmpDir $rel
                $full | Should Exist
                [System.IO.File]::ReadAllText($full, $utf8NoBom) | Should Be $localFiles[$rel]
            }

            foreach ($rel in $legacyFiles) {
                (Join-Path $tmpDir $rel) | Should Not Exist
            }

            $updatedYaml = Get-Content -Path (Join-Path $tmpDir ".agents\harness.yaml") -Raw -Encoding UTF8
            $updatedYaml | Should Match 'version:\s*"5\.0\.0"'
            $updatedYaml | Should Match 'design_system_dirs:\s*\["lib/pages"\]'
            $updatedYaml | Should Match 'specs_dir:\s*"docs/specs"'
            $updatedYaml | Should Match 'state_management:\s*"provider"'
            $updatedYaml | Should Not Match 'web_performance_seo'
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}

Describe "Test-UpgradePreservesWorkflowConfig" {
    It "preserva secao workflow customizada, board.json e task-board.md legado no upgrade" {
        $tmpDir = New-TempHarnessTarget
        try {
            $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
            New-Item -ItemType Directory -Path (Join-Path $tmpDir "_specs") -Force | Out-Null
            New-Item -ItemType Directory -Path (Join-Path $tmpDir ".agents") -Force | Out-Null

            $boardContent = '{"schemaVersion":1,"lastModified":"2026-12-10T00:00:00Z","tasks":[{"id":"TASK-01","title":"Existente","column":"review"}]}'
            $legacyBoardMd = "# Task Board Legado`nHistorico preservado."
            $customRuntime = '{"max_concurrent_agents":4,"max_consecutive_rejections":3}'
            $customGitignore = "node_modules/`n.env`n"
            [System.IO.File]::WriteAllText((Join-Path $tmpDir "_specs\board.json"), $boardContent, $utf8NoBom)
            [System.IO.File]::WriteAllText((Join-Path $tmpDir "_specs\task-board.md"), $legacyBoardMd, $utf8NoBom)
            [System.IO.File]::WriteAllText((Join-Path $tmpDir ".agents\runtime.json"), $customRuntime, $utf8NoBom)
            [System.IO.File]::WriteAllText((Join-Path $tmpDir ".gitignore"), $customGitignore, $utf8NoBom)

            $customYaml = @"
version: "4.0.0"
profile: "flutter"
workflow:
  stop_gate: "medium_and_large"
  require_plan: true
  require_tasks: true
  independent_qa: true
  qa_device_check: "never"
  specs_dir: "docs/specs"
workspaces:
  mobile:
    path: "./"
    design_system_dirs: ["lib/features"]
    design_system_ignore: []
    specs_dir: "docs/specs"
    state_management: "auto"
mcp_servers:
  - dart_mcp
skills: []
"@
            [System.IO.File]::WriteAllText((Join-Path $tmpDir ".agents\harness.yaml"), $customYaml, $utf8NoBom)

            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null

            $updatedYaml = Get-Content -Path (Join-Path $tmpDir ".agents\harness.yaml") -Raw -Encoding UTF8
            $updatedYaml | Should Match 'version:\s*"5\.0\.0"'
            $updatedYaml | Should Match 'stop_gate:\s*"medium_and_large"'
            $updatedYaml | Should Match 'qa_device_check:\s*"never"'
            $updatedYaml | Should Match 'specs_dir:\s*"docs/specs"'

            [System.IO.File]::ReadAllText((Join-Path $tmpDir "_specs\board.json"), $utf8NoBom) | Should Be $boardContent
            (Join-Path $tmpDir "_specs\task-board.md") | Should Exist
            [System.IO.File]::ReadAllText((Join-Path $tmpDir "_specs\task-board.md"), $utf8NoBom) | Should Be $legacyBoardMd
            [System.IO.File]::ReadAllText((Join-Path $tmpDir ".agents\runtime.json"), $utf8NoBom) | Should Be $customRuntime

            $gi = [System.IO.File]::ReadAllText((Join-Path $tmpDir ".gitignore"), $utf8NoBom)
            $gi | Should Match "node_modules/"
            $gi | Should Match "\.env"
            $gi | Should Match '(?m)^\.worktrees/?\r?$'

            # Idempotencia: segunda execucao nao duplica .worktrees/
            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null
            $gi2 = [System.IO.File]::ReadAllText((Join-Path $tmpDir ".gitignore"), $utf8NoBom)
            ([regex]::Matches($gi2, '(?m)^\.worktrees/?\r?$')).Count | Should Be 1
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}

Describe "Test-PowerShellScriptsEncodingAndParse" {
    It "mantem UTF-8 BOM em setup.ps1, verify.ps1 e worktree.ps1 e zero erros de parse PS 5.1 nos scripts" {
        foreach ($rel in @("setup.ps1", "core\scripts\verify.ps1", "core\scripts\worktree.ps1")) {
            $full = Join-Path $RepoRoot $rel
            $bytes = [System.IO.File]::ReadAllBytes($full)
            ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should Be $true
        }

        $psScripts = Get-ChildItem -Path $RepoRoot -Filter "*.ps1" -Recurse | Where-Object { $_.FullName -notmatch '\\upstream\\|\\\.git\\' }
        foreach ($script in $psScripts) {
            $tokens = $null
            $errors = $null
            [System.Management.Automation.Language.Parser]::ParseFile($script.FullName, [ref]$tokens, [ref]$errors) | Out-Null
            $errors.Count | Should Be 0
        }
    }
}
