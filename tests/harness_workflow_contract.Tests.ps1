$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$GeminiBasePath = Join-Path $RepoRoot "core\GEMINI.base.md"
$GeminiFlutterPath = Join-Path $RepoRoot "profiles\flutter\GEMINI.flutter.md"
$OrchSkillPath = Join-Path $RepoRoot "core\skills\antigravity-skill-orchestrator\SKILL.md"
$SpecDiscoveryPath = Join-Path $RepoRoot "core\skills\spec-discovery\SKILL.md"
$CodeQualityPath = Join-Path $RepoRoot "profiles\flutter\skills\code-quality-tests\SKILL.md"
$PlanWorkflowPath = Join-Path $RepoRoot "core\workflows\plan.md"
$OrchestrateWorkflowPath = Join-Path $RepoRoot "core\workflows\orchestrate.md"
$StudioPath = Join-Path $RepoRoot "harness-studio.html"

Describe "Test-UniversalStopGateRules" {
    It "define Stop Gate universal em GEMINI.base.md sem restringir a solicitacao ampla" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8

        $base | Should Not Match "solicita[cç][aã]o ampla"
        $base | Should Match "Stop Gate"
        $base | Should Match "edit_file"
        $base | Should Match "write_file"
        $base | Should Match "Micro-Plano"
        $base | Should Match "Guardrails Negativos"
        $base | Should Match "RED"
        $base | Should Match "GREEN"
        $base | Should Match "QA Independente"
        $base | Should Match "aprova[cç][aã]o expl[ií]cita"
    }

    It "remove instrucao de edicao direta sem confirmacao em antigravity-skill-orchestrator" {
        $orch = Get-Content -Path $OrchSkillPath -Raw -Encoding UTF8

        $orch | Should Not Match 'Execute diretamente com `edit_file`'
        $orch | Should Match "Micro-Plano"
        $orch | Should Match "Stop Gate"
    }
}

Describe "Test-ReadOnlyAndExplicitBypass" {
    It "diferencia leitura pura de bypass explicito restrito a ajuste mecanico/trivial" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8

        $base | Should Match "leitura"
        $base | Should Match "bypass|dispense|dispensa"
        $base | Should Match "mec[aâ]nico|trivial"
        $base | Should Match "stop_gate"
    }
}

Describe "Test-MandatoryTasksAndReviewColumn" {
    It "exige checklist vivo e TASK-XX em board.json passando por review antes de done" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $orchWf = Get-Content -Path $OrchestrateWorkflowPath -Raw -Encoding UTF8

        foreach ($doc in @($base, $orchWf)) {
            $doc | Should Match "TASK-XX|TASK-01"
            $doc | Should Match "board\.json"
            $doc | Should Match "owner"
            $doc | Should Match "qaStatus"
            $doc | Should Match "qaEvidence"
            $doc | Should Match "updatedAt"
            $doc | Should Match "review"
            $doc | Should Match "checklist"
        }
    }
}

Describe "Test-IndependentQaContract" {
    It "exige subagente QA Independente com Workspace inherit, proibicao de editar lib/ e laudo estruturado" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $orchWf = Get-Content -Path $OrchestrateWorkflowPath -Raw -Encoding UTF8
        $codeQuality = Get-Content -Path $CodeQualityPath -Raw -Encoding UTF8

        foreach ($doc in @($base, $orchWf, $codeQuality)) {
            $doc | Should Match "QA Independente"
            $doc | Should Match "lib/"
            $doc | Should Match "verify\.ps1"
            $doc | Should Match "verify\.sh"
            $doc | Should Match "Laudo QA Independente"
            $doc | Should Match "APROVADO"
            $doc | Should Match "REPROVADO"
            $doc | Should Match "N[ií]vel 2"
        }

        $base | Should Match "invoke_subagent"
        $base | Should Match 'inherit'
        $orchWf | Should Match "invoke_subagent"
        $orchWf | Should Match 'inherit'
        $orchWf | Should Match "qa_device_check"
        $orchWf | Should Match "pubspec\.yaml"
        $codeQuality | Should Match "pubspec\.yaml"
        $codeQuality | Should Match "N[ií]vel 2 n[aã]o executado"
    }

    It "nao assume Patrol como obrigatorio em GEMINI.flutter.md" {
        $flutterMd = Get-Content -Path $GeminiFlutterPath -Raw -Encoding UTF8

        $flutterMd | Should Not Match 'flutter-add-integration-test` \(Patrol\)'
        $flutterMd | Should Match "integration_test"
        $flutterMd | Should Match "pubspec\.yaml"
        $flutterMd | Should Match "QA Independente"
    }

    It "parametriza specs_dir em spec-discovery e plan.md" {
        $sd = Get-Content -Path $SpecDiscoveryPath -Raw -Encoding UTF8
        $plan = Get-Content -Path $PlanWorkflowPath -Raw -Encoding UTF8

        $sd | Should Match "<specs_dir>"
        $plan | Should Match "workflow\.specs_dir"
        $plan | Should Match "Micro-Plano"
    }
}

Describe "Test-QaMaxRetryEscalation" {
    It "define retorno de review para red/green e escalonamento apos 2 reprovacoes consecutivas" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $orchWf = Get-Content -Path $OrchestrateWorkflowPath -Raw -Encoding UTF8

        foreach ($doc in @($base, $orchWf)) {
            $doc | Should Match "2 reprova[cç][oõ]es"
            $doc | Should Match "escal"
        }
    }
}

Describe "Test-HarnessStudioRetrocompat" {
    It "mantem validateBoardSchema retrocompativel e suporta owner, qaStatus e qaEvidence opcionalmente" {
        $html = Get-Content -Path $StudioPath -Raw -Encoding UTF8

        $html | Should Match "validateBoardSchema"
        $html | Should Match "qaStatus"
        $html | Should Match "qaEvidence"
        $html | Should Match "owner"
        $html | Should Match "updatedAt"

        # Garante que validateBoardSchema nao bloqueia board.json legado sem campos de QA
        $fnStart = $html.IndexOf("function validateBoardSchema")
        $fnEnd = $html.IndexOf("function normalizeSkills")
        ($fnStart -ge 0 -and $fnEnd -gt $fnStart) | Should Be $true
        $validateBody = $html.Substring($fnStart, $fnEnd - $fnStart)
        $validateBody | Should Not Match "if \(!t\.qaStatus\)"
        $validateBody | Should Not Match "if \(!t\.qaEvidence\)"
        $validateBody | Should Not Match "if \(!t\.owner\)"
    }
}
