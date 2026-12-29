param([string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe')

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw "Pass -Engine with the Godot 4.7.1 console binary path." }

function Invoke-BaseballTest([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $logPath = Join-Path '.p2-captures' "$Label.log"
    & $Engine @Arguments 2>&1 | Out-File -LiteralPath $logPath -Encoding utf8
    $code = $LASTEXITCODE
    $output = Get-Content -Raw -Encoding utf8 -LiteralPath $logPath
    if ($code -ne 0 -or $output -match 'SCRIPT ERROR|ERROR:|WARNING:' -or $output -notmatch $Expected) {
        throw "Failed $Label. See $logPath"
    }
    Write-Output "$Label OK"
}

Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    New-Item -ItemType Directory -Path '.p2-captures' -Force | Out-Null
    Invoke-BaseballTest -Label 'import' -Arguments @('--headless','--path','.','--editor','--import') -Expected '4.7.1'
    Invoke-BaseballTest -Label 'p2' -Arguments @('--headless','--path','.','--script','res://tests/p2_rules.gd','--','--record') -Expected '22 cases / \d+ checks / 0 failures'
    Invoke-BaseballTest -Label 'series' -Arguments @('--headless','--path','.','--script','res://tests/p2_series.gd','--','--record') -Expected 'failures \[\]'
    Invoke-BaseballTest -Label 'p0' -Arguments @('--headless','--path','.','--','--qa') -Expected 'P0 geometry OK'
    Invoke-BaseballTest -Label 'p1simulation' -Arguments @('--headless','--path','.','--script','res://tests/p1_simulation.gd','--','--record') -Expected '"failures":\[\]'
    Invoke-BaseballTest -Label 'p1runtime' -Arguments @('--path','.','--resolution','1920x1080','--position','50,60','--quit-after','3500','--','--p1-qa') -Expected 'P1 RUNTIME OK'
    Invoke-BaseballTest -Label 'viewer' -Arguments @('--path','.','--resolution','1920x1080','--position','50,60','--quit-after','500','--','--p2-qa') -Expected '"failures":\[\]'
    Get-Content .p2-captures/p2.log,.p2-captures/series.log,.p2-captures/viewer.log -Tail 1
} finally {
    Pop-Location
}
