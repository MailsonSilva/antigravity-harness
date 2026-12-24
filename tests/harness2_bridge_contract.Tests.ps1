$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$SetupScript = Join-Path $RepoRoot "setup.ps1"

Describe "Test-Harness2SubmoduleAndStructure" {
    It "declara submodule oficial google-research/harness2 em upstream/harness2" {
        $gitmodulesPath = Join-Path $RepoRoot ".gitmodules"
        $gitmodulesPath | Should Exist
        $gitmodules = Get-Content -Path $gitmodulesPath -Raw -Encoding UTF8
        $gitmodules | Should Match "upstream/harness2"
        $gitmodules | Should Match "https://github\.com/google-research/harness2\.git"
        (Join-Path $RepoRoot "upstream\harness2\pyproject.toml") | Should Exist
    }

    It "possui template EXPERIENCE.md, 4 subagentes canonicos e harness-evolver atualizado" {
        $expTemplate = Join-Path $RepoRoot "core\templates\EXPERIENCE.md"
        $expTemplate | Should Exist
        $expContent = Get-Content -Path $expTemplate -Raw -Encoding UTF8
        $expContent | Should Match "\*\*cue\*\*"
        $expContent | Should Match "\*\*lesson\*\*"
        $expContent | Should Match "\*\*evidence\*\*"

        foreach ($agent in @("architect", "orchestrator", "worker", "qa-independent")) {
            $agentFile = Join-Path $RepoRoot "core\sub_agents\$agent\AGENT.md"
            $agentFile | Should Exist
            $agentText = Get-Content -Path $agentFile -Raw -Encoding UTF8
            $agentText | Should Match "(?m)^mode:\s*subagent"
            $agentText | Should Match "(?m)^description:\s*\S"
        }

        $evolverText = Get-Content -Path (Join-Path $RepoRoot "core\skills\harness-evolver\SKILL.md") -Raw -Encoding UTF8
        $evolverText | Should Match "Task-Level Recursion"
        $evolverText | Should Match "Harnessing-Level Recursion"
        $evolverText | Should Match "EXPERIENCE\.md"
    }

    It "faz parse sem erros de scripts/sync-upstream.ps1 no PowerShell 5.1" {
        $syncScript = Join-Path $RepoRoot "scripts\sync-upstream.ps1"
        $syncScript | Should Exist
        $tokens = $null
        $errors = $null
        [System.Management.Automation.Language.Parser]::ParseFile($syncScript, [ref]$tokens, [ref]$errors) | Out-Null
        $errors.Count | Should Be 0
    }
}

Describe "Test-ExperienceLibrarySetupAndPreservation" {
    It "cria .agents/experience/EXPERIENCE.template.md no setup e preserva experiencias locais no upgrade" {
        $tmpDir = Join-Path $env:TEMP ("harness2-setup-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            & $SetupScript -Profile flutter -TargetDir $tmpDir | Out-Null

            $expDir = Join-Path $tmpDir ".agents\experience"
            $tplDest = Join-Path $expDir "EXPERIENCE.template.md"
            $tplDest | Should Exist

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

Describe "Test-Harness2BridgeValidateCli" {
    It "valida todos os perfis e superficies via bridge/harness2_bridge.py com exit code 0" {
        $bridgeScript = Join-Path $RepoRoot "bridge\harness2_bridge.py"
        $bridgeScript | Should Exist
        $pyCmd = if (Get-Command py -ErrorAction SilentlyContinue) { "py" } elseif (Get-Command python3 -ErrorAction SilentlyContinue) { "python3" } else { "python" }
        & $pyCmd $bridgeScript validate --profile all --surface both --jinja-safe | Out-Null
        $LASTEXITCODE | Should Be 0
    }
}

Describe "Test-ReactNativeProfileAndInteractiveSetup" {
    It "instala perfil react-native (alias expo) com 4 skills core em .agents/skills e 5 em .agents/skills_library" {
        $tmpDir = Join-Path $env:TEMP ("harness-rn-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            & $SetupScript -Profile expo -TargetDir $tmpDir | Out-Null
            $manifest = Get-Content -Path (Join-Path $tmpDir ".agents\.harness-manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
            $manifest.profile | Should Be "react-native"
            @($manifest.managedSkills).Count | Should Be 4
            @($manifest.skillsLibrary).Count | Should Be 5
            (Get-Content -Path (Join-Path $tmpDir "GEMINI.md") -Raw -Encoding UTF8) | Should Match "Expo Router"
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
}

Describe "Test-AntigravityStandardRemodel" {
    It "remove referencias legadas de modelos fixos em GEMINI.base.md, plan.md e orchestrate.md" {
        foreach ($rel in @("core\GEMINI.base.md", "core\workflows\plan.md", "core\workflows\orchestrate.md")) {
            $content = Get-Content -Path (Join-Path $RepoRoot $rel) -Raw -Encoding UTF8
            $content | Should Not Match "\b(Carbon|Argon|Hydrogen)\b|Gemini 4"
        }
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
            $verifyScript = Join-Path $RepoRoot ".agents\scripts\verify.ps1"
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
