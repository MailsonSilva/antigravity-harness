$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$GeminiBasePath = Join-Path $RepoRoot "core\AGENTS.base.md"
$GeminiFlutterPath = Join-Path $RepoRoot "profiles\flutter\PROFILE.md"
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

        $base | Should Match "subagente"
        $base | Should Match 'inherit'
        $orchWf | Should Match "subagente"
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
    It "define retorno de review para red/green e escalonamento apos 5 reprovacoes consecutivas (BLOCKED_ESCALATION)" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $orchWf = Get-Content -Path $OrchestrateWorkflowPath -Raw -Encoding UTF8
        $orchAgent = Get-Content -Path (Join-Path $RepoRoot "core\sub_agents\orchestrator\AGENT.md") -Raw -Encoding UTF8

        foreach ($doc in @($base, $orchWf, $orchAgent)) {
            $doc | Should Match "5 reprova[cç][oõ]es"
            $doc | Should Match "BLOCKED_ESCALATION"
            $doc | Should Match "escal"
        }
    }
}

Describe "Test-AiSquadPipelineContract" {
    It "define core/templates/runtime.json valido com limites WIP, teto 5 e model inherit" {
        $runtimePath = Join-Path $RepoRoot "core\templates\runtime.json"
        $runtimePath | Should Exist

        $rt = Get-Content -Path $runtimePath -Raw -Encoding UTF8 | ConvertFrom-Json
        $rt.max_concurrent_agents | Should Be 10
        $rt.wip_limits.worker | Should Be 3
        $rt.wip_limits."qa-independent" | Should Be 2
        $rt.wip_limits.reviewer | Should Be 2
        $rt.max_consecutive_rejections | Should Be 5
        $rt.board_source | Should Be "_specs/board.json"
        $rt.worktree_root | Should Be ".worktrees"
        $rt.gates.verify_ps1 | Should Be ".agents/scripts/verify.ps1"
        $rt.gates.verify_sh | Should Be ".agents/scripts/verify.sh"

        foreach ($role in @("orchestrator", "architect", "worker", "qa-independent", "reviewer")) {
            $rt.roles.$role.model | Should Be "inherit"
        }
    }

    It "define core/sub_agents/reviewer/AGENT.md com revisao de seguranca, falsos positivos e veredito por commit_sha" {
        $reviewerPath = Join-Path $RepoRoot "core\sub_agents\reviewer\AGENT.md"
        $reviewerPath | Should Exist

        $reviewer = Get-Content -Path $reviewerPath -Raw -Encoding UTF8
        $reviewer | Should Match "REVIEW_APPROVED"
        $reviewer | Should Match "REVIEW_REJECTED"
        $reviewer | Should Match "commit_sha"
        $reviewer | Should Match "seguran[cç]a"
        $reviewer | Should Match "falsos positivos"
        $reviewer | Should Match "PROIBIDO"
    }

    It "mantem board.json retrocompativel e declara campos da Esteira AI Squad em taskTemplate" {
        $boardPath = Join-Path $RepoRoot "core\templates\board.json"
        $board = Get-Content -Path $boardPath -Raw -Encoding UTF8 | ConvertFrom-Json

        $board.schemaVersion | Should Be 1
        @($board.tasks).Count | Should Be 0
        foreach ($field in @("state", "difficulty", "priority", "branch", "worktree", "commit_sha", "qa_status", "qa_sha", "review_status", "review_sha", "retry_count")) {
            $board.taskTemplate.PSObject.Properties.Name -contains $field | Should Be $true
        }
    }

    It "documenta maquina de estados AI Squad e invalidacao por commit_sha no orquestrador e GEMINI.base.md" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $orchWf = Get-Content -Path $OrchestrateWorkflowPath -Raw -Encoding UTF8
        $orchAgent = Get-Content -Path (Join-Path $RepoRoot "core\sub_agents\orchestrator\AGENT.md") -Raw -Encoding UTF8

        foreach ($doc in @($base, $orchWf, $orchAgent)) {
            foreach ($state in @("TODO", "REFINING", "IN_DEV", "DEV_READY", "IN_VALIDATION", "PR_READY", "BLOCKED_ESCALATION")) {
                $doc | Should Match $state
            }
            $doc | Should Match "worker != qa-independent != reviewer"
            $doc | Should Match "commit_sha"
            $doc | Should Match "qa_status"
            $doc | Should Match "qa_sha"
            $doc | Should Match "review_status"
            $doc | Should Match "review_sha"
            $doc | Should Match "retry_count"
            $doc | Should Match "reviewer"
            $doc | Should Match "worktree"
        }
    }

    It "cria, consulta status e remove git worktree via core/scripts/worktree.ps1" {
        $wtPs1 = Join-Path $RepoRoot "core\scripts\worktree.ps1"
        $wtSh = Join-Path $RepoRoot "core\scripts\worktree.sh"
        $wtPs1 | Should Exist
        $wtSh | Should Exist

        $tmpRepo = Join-Path $env:TEMP ("harness-wt-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpRepo -Force | Out-Null
        Push-Location $tmpRepo
        try {
            git init -q
            git config user.email "test@example.com"
            git config user.name "Test User"
            [System.IO.File]::WriteAllText((Join-Path $tmpRepo "README.md"), "# Temp`n", [System.Text.UTF8Encoding]::new($false))
            git add README.md
            git commit -q -m "init"

            $createOut = (& $wtPs1 create "CARD-01" 2>&1) -join "`n"
            $LASTEXITCODE | Should Be 0
            (Join-Path $tmpRepo ".worktrees\CARD-01") | Should Exist
            $createOut | Should Match "CARD-01"

            $statusOut = (& $wtPs1 status "CARD-01" 2>&1) -join "`n"
            $LASTEXITCODE | Should Be 0
            $headSha = (git rev-parse HEAD).Trim()
            $statusOut | Should Match $headSha
            $statusOut | Should Match "squad/CARD-01"

            & $wtPs1 remove "CARD-01" | Out-Null
            $LASTEXITCODE | Should Be 0
            (Join-Path $tmpRepo ".worktrees\CARD-01") | Should Not Exist
        }
        finally {
            Pop-Location
            if (Test-Path $tmpRepo) { Remove-Item -Path $tmpRepo -Recurse -Force -ErrorAction SilentlyContinue }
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

Describe "Test-RefinedPlanningAndTaskTriageContract" {
    It "exige leitura de experience/INDEX.md e PRD, Pedido Refinado, difficulty/priority e escolha de ordem no Stop Gate" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $plan = Get-Content -Path $PlanWorkflowPath -Raw -Encoding UTF8
        $sd = Get-Content -Path $SpecDiscoveryPath -Raw -Encoding UTF8
        $orch = Get-Content -Path $OrchestrateWorkflowPath -Raw -Encoding UTF8

        foreach ($doc in @($plan, $sd)) {
            $doc | Should Match "experience/INDEX\.md"
            $doc | Should Match "PRD"
            $doc | Should Match "Pedido Refinado"
            $doc | Should Match "Dificuldade"
            $doc | Should Match "Prioridade"
            $doc | Should Match "low"
            $doc | Should Match "medium"
            $doc | Should Match "high"
        }

        $base | Should Match "Pedido Refinado"
        $base | Should Match "difficulty"
        $base | Should Match "priority"
        $base | Should Match "escolher por qual come[cç]ar"
        $plan | Should Match "escolher por quais come[cç]ar"
        $orch | Should Match "difficulty"
        $orch | Should Match "priority"
        $orch | Should Match "Ordem escolhida no Stop Gate"
    }

    It "possui workflow prd.md e template multi-stack com estrategia visual, prototipo e MCP opcional" {
        $prdWf = Get-Content -Path (Join-Path $RepoRoot "core\workflows\prd.md") -Raw -Encoding UTF8
        $prdTpl = Get-Content -Path (Join-Path $RepoRoot "core\templates\prd-template.md") -Raw -Encoding UTF8
        $plan = Get-Content -Path $PlanWorkflowPath -Raw -Encoding UTF8
        $sd = Get-Content -Path $SpecDiscoveryPath -Raw -Encoding UTF8

        $prdTpl | Should Not Match "apps/mobile"
        $prdTpl | Should Match "P[uú]blico-Alvo"
        $prdTpl | Should Match "North Star Metric"
        $prdTpl | Should Match "_references/screens/"
        $prdTpl | Should Match "DESIGN_SYSTEM\.md"
        $prdTpl | Should Match "mermaid"

        foreach ($doc in @($prdWf, $prdTpl, $plan, $sd)) {
            $doc | Should Match "_references/screens/"
            $doc | Should Match "Stitch"
            $doc | Should Match "Figma"
            $doc | Should Match "Canva"
            $doc | Should Match "prot[oó]tipo"
        }

        $prdWf | Should Match "Stop Gate"
        $prdWf | Should Match "post_prd"
    }

    It "possui assistente Tech Lead configuravel (.agents/assistant.md + lead.md) preservado no upgrade" {
        $base = Get-Content -Path $GeminiBasePath -Raw -Encoding UTF8
        $leadWf = Get-Content -Path (Join-Path $RepoRoot "core\workflows\lead.md") -Raw -Encoding UTF8
        $assistantTpl = Get-Content -Path (Join-Path $RepoRoot "core\templates\assistant.md") -Raw -Encoding UTF8

        $assistantTpl | Should Match '(?m)^name:\s*"Lead"'
        $assistantTpl | Should Match '(?m)^command:\s*"/lead"'
        $assistantTpl | Should Match '(?m)^configured:\s*false'
        $leadWf | Should Match "\.agents/assistant\.md"
        $leadWf | Should Match "configured:\s*true"
        $base | Should Match "\.agents/assistant\.md"
        $base | Should Match "workflows/lead\.md"

        $tmpDir = Join-Path $env:TEMP ("harness-lead-test-" + [Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            $setup = Join-Path $RepoRoot "setup.ps1"
            & $setup -Profile flutter -TargetDir $tmpDir | Out-Null
            $assistantDest = Join-Path $tmpDir ".agents\assistant.md"
            $assistantDest | Should Exist

            $custom = "---`nname: `"Atlas`"`ncommand: `"/atlas`"`nconfigured: true`n---`n# Custom`n"
            [System.IO.File]::WriteAllText($assistantDest, $custom, [System.Text.UTF8Encoding]::new($false))

            & $setup -Profile flutter -TargetDir $tmpDir | Out-Null
            [System.IO.File]::ReadAllText($assistantDest, [System.Text.UTF8Encoding]::new($false)) | Should Be $custom
        }
        finally {
            Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
