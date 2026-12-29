param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record,
    [switch]$IncludeEarlier
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Pass -Engine with the Godot 4.7.1 console binary path.' }

function Invoke-LivePlayCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p3-captures' "$Label.log"
    & $Engine @Arguments 2>&1 | Out-File -LiteralPath $log -Encoding utf8
    $code = $LASTEXITCODE
    $result = Get-Content -Raw -LiteralPath $log -Encoding utf8
    if ($code -ne 0 -or $result -match 'ERROR:|SCRIPT ERROR|WARNING:' -or $result -notmatch $Expected) {
        throw "Failed $Label. See $log"
    }
    Get-Content -LiteralPath $log -Tail 1 -Encoding utf8
}

Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    New-Item -ItemType Directory -Path '.p3-captures' -Force | Out-Null
    if ($IncludeEarlier) {
        & (Join-Path $PSScriptRoot 'run_p2.ps1') -Engine $Engine
    } else {
        Invoke-LivePlayCheck -Label 'import' -Arguments @('--headless','--path','.','--editor','--import') -Expected '4.7.1'
    }
    $sim = @('--headless','--path','.','--script','res://tests/p3_simulation.gd')
    if ($Record) { $sim += @('--','--record') }
    Invoke-LivePlayCheck -Label 'simulation' -Arguments $sim -Expected 'P3_SIMULATION checks=\d+ errors=\[\]'
    $window = @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','4800')
    Invoke-LivePlayCheck -Label 'runtime' -Arguments ($window + @('--audio-driver','Dummy','res://live.tscn','--','--p3-qa')) -Expected 'P3_RUNTIME checks=\d+ errors=\[\]'
    Invoke-LivePlayCheck -Label 'navigation' -Arguments ($window + @('--script','res://tests/p3_navigation.gd')) -Expected 'P3_NAVIGATION .*"errors":\[\]'
    if ($Record) {
        foreach ($item in @('runtime.json','navigation.json','ready.jpg','field.jpg','glove.jpg','tie.jpg','late.jpg','double.jpg','walkoff.jpg','pitch.jpg','continue.jpg')) {
            Copy-Item -LiteralPath (Join-Path '.p3-captures' $item) -Destination (Join-Path 'docs/p3' $item)
        }
    }
} finally {
    Pop-Location
}
