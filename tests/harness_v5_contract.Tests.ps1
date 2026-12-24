$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$SetupScript = Join-Path $RepoRoot "setup.ps1"

Describe "Test-V5ModelAndToolAgnosticCore" {
    It "nao contem hardcodes de modelos ou ferramentas especificas nos arquivos ativos e usa inherit" {
        $activeFiles = Get-ChildItem -Path (Join-Path $RepoRoot "core"), (Join-Path $RepoRoot "profiles") -Recurse -File -Include *.md,*.json,*.yaml |
            Select-Object -ExpandProperty FullName

        foreach ($file in $activeFiles) {
            $content = Get-Content -Path $file -Raw -Encoding UTF8
            $content | Should Not Match '\b(Carbon|Argon|Hydrogen|Gemini 4|gemini-[0-9]|claude-[0-9]|gpt-[0-9]|o[13]-|OpenCode|Codex|upstream/harness2)\b'
        }

        $rt = Get-Content -Path (Join-Path $RepoRoot "core\templates\runtime.json") -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($role in @("executive", "architect", "orchestrator", "frontend", "backend", "worker", "qa-independent", "reviewer", "security", "memory")) {
            $rt.roles.PSObject.Properties.Name -contains $role | Should Be $true
            $rt.roles.$role.model | Should Be "inherit"
        }

        foreach ($agent in @("executive", "architect", "orchestrator", "frontend", "backend", "worker", "qa-independent", "reviewer", "security", "memory")) {
            $agentMd = Join-Path $RepoRoot "core\sub_agents\$agent\AGENT.md"
            $agentMd | Should Exist
            $text = Get-Content -Path $agentMd -Raw -Encoding UTF8
            $text | Should Match "(?m)^mode:\s*subagent"
            $text | Should Match "(?m)^description:\s*\S"
            $text | Should Match "inherit"
        }
    }

    It "valida frontmatter de todas as skills (name igual ao diretorio e description nos primeiros 600 chars)" {
        $skillFiles = @(
            Get-ChildItem -Path (Join-Path $RepoRoot "core\skills") -Filter "SKILL.md" -Recurse
            Get-ChildItem -Path (Join-Path $RepoRoot "profiles") -Filter "SKILL.md" -Recurse
        )
        ($skillFiles.Count -ge 36) | Should Be $true

        foreach ($sf in $skillFiles) {
            $raw = Get-Content -Path $sf.FullName -Raw -Encoding UTF8
            $headLen = [Math]::Min(600, $raw.Length)
            $head = $raw.Substring(0, $headLen)
            $dirName = $sf.Directory.Name

            $head | Should Match "(?m)^name:\s*$([regex]::Escape($dirName))\s*$"
            $head | Should Match "(?m)^description:\s*\S"
        }
    }

    It "nao possui sobras do submodule upstream/harness2, bridge ou scripts de sync" {
        (Join-Path $RepoRoot ".gitmodules") | Should Not Exist
        (Join-Path $RepoRoot "upstream") | Should Not Exist
        (Join-Path $RepoRoot "bridge") | Should Not Exist
        (Join-Path $RepoRoot "scripts") | Should Not Exist
    }
}

Describe "Test-V5ExecutiveAndSpecialists" {
    It "define agente diretor executive (CEO/CTO Virtual) com PRD, memoria, metas e delegacao" {
        $exec = Get-Content -Path (Join-Path $RepoRoot "core\sub_agents\executive\AGENT.md") -Raw -Encoding UTF8
        $exec | Should Match "PRD"
        $exec | Should Match "PROJECT_BRAIN|mem[oó]ria"
        $exec | Should Match "meta"
        $exec | Should Match "deleg"
        $exec | Should Match "harness-evolver"
    }

    It "define especialistas frontend e backend lendo skills sob demanda de skills_library" {
        foreach ($agent in @("frontend", "backend")) {
            $text = Get-Content -Path (Join-Path $RepoRoot "core\sub_agents\$agent\AGENT.md") -Raw -Encoding UTF8
            $text | Should Match "skills_library"
            $text | Should Match "sob demanda"
            $text | Should Match "2 skills|no m[aá]ximo 2"
        }
    }
}

Describe "Test-V5SecurityAndMemoryModules" {
    It "define modulos continuos de seguranca e memoria anti-alucinacao inter-ambientes" {
        $sec = Get-Content -Path (Join-Path $RepoRoot "core\sub_agents\security\AGENT.md") -Raw -Encoding UTF8
        $sec | Should Match "segredos|secret"
        $sec | Should Match "injection|XSS|OWASP"
        $sec | Should Match "PROIBIDO"

        $mem = Get-Content -Path (Join-Path $RepoRoot "core\sub_agents\memory\AGENT.md") -Raw -Encoding UTF8
        $mem | Should Match "alucina"
        $mem | Should Match "inter-ambientes"
        $mem | Should Match "PROJECT_BRAIN"
        $mem | Should Match "EXPERIENCE"
    }
}

Describe "Test-V5HighRepetitionWorkflows" {
    It "possui workflows pre-configurados de auth-login, project-setup e ci-cd-pipeline" {
        foreach ($wf in @("auth-login.md", "project-setup.md", "ci-cd-pipeline.md")) {
            $wfPath = Join-Path $RepoRoot "core\workflows\$wf"
            $wfPath | Should Exist
            $text = Get-Content -Path $wfPath -Raw -Encoding UTF8
            $text | Should Match "Stop Gate"
            $text | Should Match "verify\.ps1|verify\.sh"
        }
    }
}

Describe "Test-V5AutoEvolutionTriggers" {
    It "configura gatilhos de auto-revisao pos-PRD e pos-PR_READY em plan, orchestrate, harness-evolver, AGENTS.base e runtime.json" {
        $plan = Get-Content -Path (Join-Path $RepoRoot "core\workflows\plan.md") -Raw -Encoding UTF8
        $orch = Get-Content -Path (Join-Path $RepoRoot "core\workflows\orchestrate.md") -Raw -Encoding UTF8
        $evolver = Get-Content -Path (Join-Path $RepoRoot "core\skills\harness-evolver\SKILL.md") -Raw -Encoding UTF8
        $base = Get-Content -Path (Join-Path $RepoRoot "core\AGENTS.base.md") -Raw -Encoding UTF8
        $rt = Get-Content -Path (Join-Path $RepoRoot "core\templates\runtime.json") -Raw -Encoding UTF8 | ConvertFrom-Json

        $plan | Should Match "harness-evolver"
        $plan | Should Match "p[oó]s-PRD|p[oó]s-SPEC"
        $orch | Should Match "harness-evolver"
        $orch | Should Match "PR_READY"
        $evolver | Should Match "PRD"
        $evolver | Should Match "PR_READY"
        $evolver | Should Match "Task-Level Recursion"
        $evolver | Should Match "Harnessing-Level Recursion"
        $evolver | Should Match "EXPERIENCE\.md"
        $base | Should Match "auto-revis[aã]o|auto-evolu[cç][aã]o"
        $base | Should Match "PRD"
        $base | Should Match "PR_READY"
        @($rt.auto_evolve_triggers) -contains "post_prd" | Should Be $true
        @($rt.auto_evolve_triggers) -contains "post_pr_ready" | Should Be $true
    }
}

Describe "Test-ExperienceLibrarySetupAndPreservation" {
    It "cria .agents/experience/EXPERIENCE.template.md no setup e preserva experiencias locais no upgrade" {
        $tmpDir = Join-Path $env:TEMP ("harness-exp-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null

            $expDir = Join-Path $tmpDir ".agents\experience"
            (Join-Path $expDir "EXPERIENCE.template.md") | Should Exist

            $localExpDir = Join-Path $expDir "flutter\harnesses\TASK-01"
            New-Item -ItemType Directory -Path $localExpDir -Force | Out-Null
            $localExpFile = Join-Path $localExpDir "EXPERIENCE.md"
            $marker = "# TASK-01`n- **cue**: Teste de preservacao local"
            [System.IO.File]::WriteAllText($localExpFile, $marker, [System.Text.UTF8Encoding]::new($false))

            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null
            $localExpFile | Should Exist
            [System.IO.File]::ReadAllText($localExpFile, [System.Text.UTF8Encoding]::new($false)) | Should Be $marker
        }
        finally {
            Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

Describe "Test-ReactNativeProfileAndEntryFile" {
    It "instala perfil react-native (alias expo) com EntryFile padrao neutro AGENTS.md e suporta -EntryFile customizado" {
        $tmpDir = Join-Path $env:TEMP ("harness-rn-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            & $SetupScript -Profile expo -TargetDir $tmpDir | Out-Null
            $manifest = Get-Content -Path (Join-Path $tmpDir ".agents\.harness-manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
            $manifest.profile | Should Be "react-native"
            $manifest.entryFile | Should Be "AGENTS.md"
            @($manifest.managedSkills).Count | Should Be 4
            @($manifest.skillsLibrary).Count | Should Be 5
            (Get-Content -Path (Join-Path $tmpDir "AGENTS.md") -Raw -Encoding UTF8) | Should Match "Expo Router"

            & $SetupScript -Profile expo -TargetDir $tmpDir -EntryFile "CLAUDE.md" | Out-Null
            $manifest2 = Get-Content -Path (Join-Path $tmpDir ".agents\.harness-manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
            $manifest2.entryFile | Should Be "CLAUDE.md"
            (Join-Path $tmpDir "CLAUDE.md") | Should Exist
            (Get-Content -Path (Join-Path $tmpDir "CLAUDE.md") -Raw -Encoding UTF8) | Should Match "Expo Router"
        }
        finally {
            Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It "define -Profile opcional em setup.ps1 para selecao interativa em novos projetos" {
        $setupText = Get-Content -Path $SetupScript -Raw -Encoding UTF8
        $setupText | Should Match 'Mandatory = \$false'
        $setupText | Should Match 'Selecione o perfil para este projeto:'
        $setupText | Should Match 'Read-Host'
    }

    It "gera .agents/mcp_config.json, .agents/mcp.json e copia .agents/sub_agents/ no setup" {
        $tmpDir = Join-Path $env:TEMP ("harness-std-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null
            (Join-Path $tmpDir ".agents\mcp_config.json") | Should Exist
            (Join-Path $tmpDir ".agents\mcp.json") | Should Exist
            foreach ($agent in @("executive", "architect", "orchestrator", "frontend", "backend", "worker", "qa-independent", "reviewer", "security", "memory")) {
                (Join-Path $tmpDir ".agents\sub_agents\$agent\AGENT.md") | Should Exist
            }
        }
        finally {
            Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It "detecta projeto Node/Web em verify.ps1 sem exigir pubspec.yaml" {
        $tmpDir = Join-Path $env:TEMP ("harness-node-verify-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            [System.IO.File]::WriteAllText((Join-Path $tmpDir "package.json"), '{"name":"demo-web","scripts":{"build":"echo ok"}}', [System.Text.UTF8Encoding]::new($false))
            $verifyScript = Join-Path $RepoRoot "core\scripts\verify.ps1"
            & $verifyScript -AppPath $tmpDir -SkipLint -SkipTests | Out-Null
            $LASTEXITCODE | Should Be 0
        }
        finally {
            Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It "contem correcoes e novas abas no harness-studio.html" {
        $html = Get-Content -Path (Join-Path $RepoRoot "harness-studio.html") -Raw -Encoding UTF8
        $html | Should Match "isDragging"
        $html | Should Match "function nextTaskId"
        $html | Should Match "function getNestedDirectoryHandle"
        $html | Should Match "tab-skills"
        $html | Should Match "tab-memory"
        $html | Should Match "function importBoardFile"
        $html | Should Match "function exportBoardJson"
        $html | Should Match "function reconnectSavedDirectory"
    }
}
