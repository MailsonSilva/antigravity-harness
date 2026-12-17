$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$VerifyPs1 = Join-Path $RepoRoot ".agents\scripts\verify.ps1"

function New-TempDartFixture {
    param(
        [string]$DartContent,
        [string]$RelativeDartPath = "lib\pages\home_page.dart",
        [string]$HarnessYamlContent = ""
    )

    $dir = Join-Path $env:TEMP ("verify-gate-test-" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)

    $pubspec = @"
name: legacy_fixture
publish_to: none
environment:
  sdk: ">=3.0.0 <4.0.0"
"@
    [System.IO.File]::WriteAllText((Join-Path $dir "pubspec.yaml"), $pubspec, $utf8NoBom)

    $dartPath = Join-Path $dir $RelativeDartPath
    $dartParent = Split-Path -Parent $dartPath
    New-Item -ItemType Directory -Path $dartParent -Force | Out-Null
    [System.IO.File]::WriteAllText($dartPath, $DartContent, $utf8NoBom)

    if (-not [string]::IsNullOrWhiteSpace($HarnessYamlContent)) {
        $agentsDir = Join-Path $dir ".agents"
        New-Item -ItemType Directory -Path $agentsDir -Force | Out-Null
        [System.IO.File]::WriteAllText((Join-Path $agentsDir "harness.yaml"), $HarnessYamlContent, $utf8NoBom)
    }

    return $dir
}

function Invoke-VerifyPs1 {
    param([string[]]$Arguments)
    $allArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $VerifyPs1) + $Arguments
    $outputLines = & powershell @allArgs 2>&1
    $exitCode = $LASTEXITCODE
    return @{
        ExitCode = $exitCode
        Output   = ($outputLines -join "`n")
    }
}

Describe "Test-LegacyDirColorDetection" {
    It "falha com exit code 1 e arquivo:linha quando lib/features nao existe mas lib/pages tem cor hardcoded (auto-deteccao)" {
        $dartCode = @"
class HomePage {
  int colorValue() => const Color(0xFF123456).value;
}

class Color {
  const Color(this.value);
  final int value;
}
"@
        $tmpDir = New-TempDartFixture -DartContent $dartCode -RelativeDartPath "lib\pages\home_page.dart"
        try {
            $res = Invoke-VerifyPs1 -Arguments @("-SkipTests", "-SkipFormat", "-AppPath", $tmpDir)
            $res.ExitCode | Should Be 1
            $res.Output | Should Match "lib/pages/home_page\.dart:2:"
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    It "respeita design_system_dirs configurado em .agents/harness.yaml" {
        $dartCode = @"
class LegacyColors {
  static const red = Colors.red;
}

class Colors {
  static const int red = 1;
}
"@
        $yaml = @"
version: "4.0.0"
profile: "flutter"
workspaces:
  mobile:
    path: "./"
    design_system_dirs: ["lib/pages"]
    design_system_ignore: []
"@
        $tmpDir = New-TempDartFixture -DartContent $dartCode -RelativeDartPath "lib\pages\home_page.dart" -HarnessYamlContent $yaml
        try {
            $res = Invoke-VerifyPs1 -Arguments @("-SkipTests", "-SkipFormat", "-AppPath", $tmpDir)
            $res.ExitCode | Should Be 1
            $res.Output | Should Match "lib/pages/home_page\.dart:2:"
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    It "aprova quando o arquivo esta em design_system_ignore" {
        $dartCode = @"
class HomePage {
  int colorValue() => const Color(0xFF123456).value;
}

class Color {
  const Color(this.value);
  final int value;
}
"@
        $yaml = @"
version: "4.0.0"
profile: "flutter"
workspaces:
  mobile:
    path: "./"
    design_system_dirs: ["lib/pages"]
    design_system_ignore: ["lib/pages/home_page.dart"]
"@
        $tmpDir = New-TempDartFixture -DartContent $dartCode -RelativeDartPath "lib\pages\home_page.dart" -HarnessYamlContent $yaml
        try {
            $res = Invoke-VerifyPs1 -Arguments @("-SkipTests", "-SkipFormat", "-AppPath", $tmpDir)
            $res.ExitCode | Should Be 0
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    It "aprova Colors.transparent e tokens sem cor hardcoded" {
        $dartCode = @"
class HomePage {
  int colorValue() => Colors.transparent;
}

class Colors {
  static const int transparent = 0;
}
"@
        $tmpDir = New-TempDartFixture -DartContent $dartCode -RelativeDartPath "lib\pages\home_page.dart"
        try {
            $res = Invoke-VerifyPs1 -Arguments @("-SkipTests", "-SkipFormat", "-AppPath", $tmpDir)
            $res.ExitCode | Should Be 0
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    It "falha no gate dart format quando mal formatado e aprova com -SkipFormat" {
        $unformattedDart = "class   HomePage  {   int   x()  =>   1 ;  }`n"
        $tmpDir = New-TempDartFixture -DartContent $unformattedDart -RelativeDartPath "lib\pages\home_page.dart"
        try {
            $resFail = Invoke-VerifyPs1 -Arguments @("-SkipTests", "-AppPath", $tmpDir)
            ($resFail.ExitCode -ne 0) | Should Be $true

            $resSkip = Invoke-VerifyPs1 -Arguments @("-SkipTests", "-SkipFormat", "-AppPath", $tmpDir)
            $resSkip.ExitCode | Should Be 0
        }
        finally {
            if (Test-Path $tmpDir) { Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
}
