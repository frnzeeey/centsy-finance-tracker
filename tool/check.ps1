# Centsy quality gate: run before every commit / milestone sign-off.
# Usage: powershell -ExecutionPolicy Bypass -File tool/check.ps1
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

function Invoke-Step($name, [scriptblock]$cmd) {
    Write-Host "==> $name" -ForegroundColor Cyan
    & $cmd
    if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: $name" -ForegroundColor Red; exit 1 }
}

Invoke-Step 'pub get'          { flutter pub get }
Invoke-Step 'format'           { dart format --output=none --set-exit-if-changed lib test integration_test packages }
Invoke-Step 'analyze (app)'    { flutter analyze --fatal-infos }
Invoke-Step 'analyze (engine)' { Push-Location packages/centsy_engine; dart analyze --fatal-infos; $c = $LASTEXITCODE; Pop-Location; $global:LASTEXITCODE = $c }
Invoke-Step 'test (engine) + coverage' { Push-Location packages/centsy_engine; dart run coverage:test_with_coverage --out coverage; $c = $LASTEXITCODE; Pop-Location; $global:LASTEXITCODE = $c }

# Engine line coverage must stay >= 95% (docs/TESTING_STRATEGY.md section 8).
$lf = 0; $lh = 0
Get-Content packages/centsy_engine/coverage/lcov.info | ForEach-Object {
    if ($_ -match '^LF:(\d+)') { $lf += [int]$Matches[1] }
    elseif ($_ -match '^LH:(\d+)') { $lh += [int]$Matches[1] }
}
if ($lf -eq 0) { Write-Host 'FAILED: no coverage data' -ForegroundColor Red; exit 1 }
$pct = [math]::Round(100 * $lh / $lf, 1)
Write-Host "Engine coverage: $pct% ($lh/$lf lines)"
if ($pct -lt 95) { Write-Host 'FAILED: engine coverage below 95%' -ForegroundColor Red; exit 1 }

Invoke-Step 'test (app) + coverage' { flutter test --coverage --exclude-tags benchmark --exclude-tags cloud }

# App line coverage must stay >= 85%: lib/ only, excluding generated code
# (*.g.dart and Drift's generated migration steps, *.steps.dart),
# the Drift table DSL (read by the code generator, never executed),
# main.dart, and the engine (measured above).
$lf = 0; $lh = 0; $skip = $false
Get-Content coverage/lcov.info | ForEach-Object {
    if ($_ -match '^SF:(.*)') { $skip = ($Matches[1] -match '\.g\.dart$|\.steps\.dart$|main\.dart$|tables\.dart$|packages') }
    elseif (-not $skip -and $_ -match '^LF:(\d+)') { $lf += [int]$Matches[1] }
    elseif (-not $skip -and $_ -match '^LH:(\d+)') { $lh += [int]$Matches[1] }
}
if ($lf -eq 0) { Write-Host 'FAILED: no app coverage data' -ForegroundColor Red; exit 1 }
$pct = [math]::Round(100 * $lh / $lf, 1)
Write-Host "App coverage: $pct% ($lh/$lf lines)"
if ($pct -lt 85) { Write-Host 'FAILED: app coverage below 85%' -ForegroundColor Red; exit 1 }

# Timed tests run alone, so other tests sharing the CPU can't skew them.
Invoke-Step 'benchmarks (app, alone)' { flutter test --tags benchmark --concurrency=1 }

# The engine must never use floating point for money.
$hits = Get-ChildItem packages/centsy_engine/lib -Recurse -Filter *.dart |
        Select-String -Pattern '\bdouble\b|toDouble\(|\bnum\b' |
        Where-Object { $_.Line -notmatch '^\s*///' }
if ($hits) { $hits; Write-Host 'FAILED: floating point in engine' -ForegroundColor Red; exit 1 }

Write-Host 'All checks passed.' -ForegroundColor Green
