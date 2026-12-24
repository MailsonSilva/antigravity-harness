$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

Describe "Test-SingleV4GovernanceAndMaxTwoSkills" {
    It "nao possui referencias legadas a _specs/task-board.md, _specs/tasks/ ou dev-cycle.yaml nos workflows e GEMINI" {
        $docFiles = @(
            (Join-Path $RepoRoot "core\AGENTS.base.md"),
            (Join-Path $RepoRoot "profiles\flutter\PROFILE.md"),
            (Join-Path $RepoRoot "profiles\react-native\PROFILE.md"),
            (Join-Path $RepoRoot "profiles\web-sites\PROFILE.md")
        )
        $workflowFiles = Get-ChildItem -Path (Join-Path $RepoRoot "core\workflows") -File | Select-Object -ExpandProperty FullName
        $allTargets = $docFiles + $workflowFiles

        foreach ($file in $allTargets) {
            $content = Get-Content -Path $file -Raw -Encoding UTF8
            $content | Should Not Match "_specs/task-board\.md"
            $content | Should Not Match "_specs/tasks/"
            $content | Should Not Match "dev-cycle\.yaml"
        }
    }

    It "limita toda linha da tabela de roteamento em antigravity-skill-orchestrator a no maximo 2 skills" {
        $orchPath = Join-Path $RepoRoot "core\skills\antigravity-skill-orchestrator\SKILL.md"
        $lines = Get-Content -Path $orchPath -Encoding UTF8

        $inTable = $false
        $checkedRows = 0
        foreach ($line in $lines) {
            if ($line -match '^\| Tarefa \|') {
                $inTable = $true
                continue
            }
            if ($inTable) {
                if ($line -match '^\|---') { continue }
                if ($line -notmatch '^\|') { break }

                $cols = $line.Split('|')
                $skillsCol = $cols[4].Trim()
                $skillMatches = [regex]::Matches($skillsCol, '`([a-z0-9-]+)`')
                ($skillMatches.Count -le 2) | Should Be $true
                $checkedRows++
            }
        }

        ($checkedRows -gt 5) | Should Be $true
    }

    It "inclui triagem por pubspec.yaml e rota para apps Flutter legados em antigravity-skill-orchestrator" {
        $orchPath = Join-Path $RepoRoot "core\skills\antigravity-skill-orchestrator\SKILL.md"
        $content = Get-Content -Path $orchPath -Raw -Encoding UTF8

        $content | Should Match "pubspec\.yaml"
        $content | Should Match "Provider"
        $content | Should Match "local-first-data"
    }
}
