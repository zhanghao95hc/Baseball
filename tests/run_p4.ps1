param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record, [switch]$IncludeEarlier, [switch]$Soak
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-QuickGameCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p4-captures' "$Label.log"
    & $Engine @Arguments 2>&1 | Out-File -LiteralPath $log -Encoding utf8
    $code = $LASTEXITCODE
    $result = Get-Content -Raw -LiteralPath $log -Encoding utf8
    if ($code -ne 0 -or $result -match 'ERROR:|SCRIPT ERROR|WARNING:' -or $result -notmatch $Expected) {
        throw "Failed $Label. See $log"
    }
    Write-Output "$Label OK"
}

Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    New-Item -ItemType Directory -Path '.p4-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    $window = @('--path','.','--resolution','1920x1080','--position','20,30')
    if ($IncludeEarlier) {
        & (Join-Path $PSScriptRoot 'run_p3.ps1') -Engine $Engine
        Invoke-QuickGameCheck 'p0' ($headless+@('--','--qa')) 'P0 geometry OK'
        Invoke-QuickGameCheck 'p1simulation' ($headless+@('--script','res://tests/p1_simulation.gd')) '"failures":\[\]'
        Invoke-QuickGameCheck 'p1runtime' ($window+@('--quit-after','3500','--','--p1-qa')) 'P1 RUNTIME OK'
        Invoke-QuickGameCheck 'p2' ($headless+@('--script','res://tests/p2_rules.gd')) '22 cases / \d+ checks / 0 failures'
        Invoke-QuickGameCheck 'p2series' ($headless+@('--script','res://tests/p2_series.gd')) 'failures \[\]'
        Invoke-QuickGameCheck 'p2viewer' ($window+@('--quit-after','500','--','--p2-qa')) '"failures":\[\]'
    } else {
        Invoke-QuickGameCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    }
    Invoke-QuickGameCheck 'simulation' ($headless+@('--script','res://tests/p4_simulation.gd')) 'P4_TEST .*"failures":\[\]'
    Invoke-QuickGameCheck 'runtime' ($window+@('--quit-after','5000','--','--p4-qa')) 'P4_RUNTIME .*"errors":\[\]'
    $recordings = @('runtime.json','simulation.json','title.jpg','card.jpg','target0.jpg','target1.jpg','bat0.jpg','bat1.jpg','change.jpg','box.jpg','point.jpg','rehearse.jpg','inplay.jpg','stats.jpg','settings.jpg','finish.jpg','finish_win.jpg','box_win.jpg','large.jpg')
    if ($Soak) {
        Invoke-QuickGameCheck 'endurance' ($window+@('--audio-driver','Dummy','--','--p4-soak')) 'P4_ENDURANCE .*"errors":\[\]'
        $recordings += @('endurance.json','frames.csv')
    }
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p4' -Force | Out-Null
        foreach ($item in $recordings) {
            Copy-Item -LiteralPath (Join-Path '.p4-captures' $item) -Destination (Join-Path 'docs/p4' $item)
        }
    }
} finally { Pop-Location }
