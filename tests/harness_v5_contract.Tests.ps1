$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

Describe "Test-V5ModelAgnosticCore" {
    It "nao contem hardcodes de modelos de IA nos arquivos ativos e usa inherit em runtime.json e subagentes" {
        $activeFiles = Get-ChildItem -Path (Join-Path $RepoRoot "core"), (Join-Path $RepoRoot "profiles") -Recurse -File -Include *.md,*.json,*.yaml |
            Select-Object -ExpandProperty FullName

        foreach ($file in $activeFiles) {
            $content = Get-Content -Path $file -Raw -Encoding UTF8
            $content | Should Not Match '\b(Carbon|Argon|Hydrogen|Gemini 4|gemini-[0-9]|claude-[0-9]|gpt-[0-9]|o[13]-)\b'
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
    It "configura gatilhos de auto-revisao pos-PRD e pos-PR_READY em plan, orchestrate, harness-evolver, GEMINI.base e runtime.json" {
        $plan = Get-Content -Path (Join-Path $RepoRoot "core\workflows\plan.md") -Raw -Encoding UTF8
        $orch = Get-Content -Path (Join-Path $RepoRoot "core\workflows\orchestrate.md") -Raw -Encoding UTF8
        $evolver = Get-Content -Path (Join-Path $RepoRoot "core\skills\harness-evolver\SKILL.md") -Raw -Encoding UTF8
        $base = Get-Content -Path (Join-Path $RepoRoot "core\GEMINI.base.md") -Raw -Encoding UTF8
        $rt = Get-Content -Path (Join-Path $RepoRoot "core\templates\runtime.json") -Raw -Encoding UTF8 | ConvertFrom-Json

        $plan | Should Match "harness-evolver"
        $plan | Should Match "p[oó]s-PRD|p[oó]s-SPEC"
        $orch | Should Match "harness-evolver"
        $orch | Should Match "PR_READY"
        $evolver | Should Match "PRD"
        $evolver | Should Match "PR_READY"
        $base | Should Match "auto-revis[aã]o|auto-evolu[cç][aã]o"
        $base | Should Match "PRD"
        $base | Should Match "PR_READY"
        @($rt.auto_evolve_triggers) -contains "post_prd" | Should Be $true
        @($rt.auto_evolve_triggers) -contains "post_pr_ready" | Should Be $true
    }
}
