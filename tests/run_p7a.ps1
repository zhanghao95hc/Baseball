param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-ReviewCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p7a-captures' "$Label.log"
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
    New-Item -ItemType Directory -Path '.p7a-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    Invoke-ReviewCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    Invoke-ReviewCheck 'simulation' ($headless+@('--script','res://tests/p7a_simulation.gd')) 'P7A_TEST .*"errors":\[\]'
    Invoke-ReviewCheck 'trial' ($headless+@('--quit-after','560','--script','res://tests/p7a_trial_smoke.gd','--','--p7a-trial')) 'P7A_TRIAL isolated'
    $window = @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','10000','--','--p7a-qa')
    $pass = 'P7A_RUNTIME .*"errors":\[\]'
    Invoke-ReviewCheck 'runtime' $window $pass
    if ($Record) {
        $keep = @('simulation.json','runtime.json','card.jpg','running.jpg','take.jpg','opponent.jpg','mine_result.jpg','large.jpg')
        New-Item -ItemType Directory -Path 'docs/p7a' -Force | Out-Null
        foreach ($name in $keep) { Copy-Item -LiteralPath ".p7a-captures/$name" -Destination 'docs/p7a' }
    }
} finally { Pop-Location }
