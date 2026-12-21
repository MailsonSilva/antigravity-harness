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

        foreach ($agent in @("architect-carbon", "orchestrator-argon", "worker-hydrogen", "qa-independent")) {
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
    It "instala perfil react-native (alias expo) com 9 skills e sem MCPs obrigatorios" {
        $tmpDir = Join-Path $env:TEMP ("harness-rn-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            & $SetupScript -Profile expo -TargetDir $tmpDir | Out-Null
            $manifest = Get-Content -Path (Join-Path $tmpDir ".agents\.harness-manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
            $manifest.profile | Should Be "react-native"
            @($manifest.managedSkills).Count | Should Be 9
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
