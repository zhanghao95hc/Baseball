param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record,
    [switch]$IncludeEarlier
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-CareerCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p6b-captures' "$Label.log"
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
    New-Item -ItemType Directory -Path '.p6b-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    if ($IncludeEarlier) {
        & (Join-Path $PSScriptRoot 'run_p6a.ps1') -Engine $Engine -IncludeEarlier
    } else {
        Invoke-CareerCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    }
    Invoke-CareerCheck 'simulation' ($headless+@('--script','res://tests/p6b_simulation.gd')) 'P6B_TEST .*"errors":\[\]'
    Invoke-CareerCheck 'runtime' @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','4500','--','--p6b-qa') 'P6B_RUNTIME .*"errors":\[\]'
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p6b' -Force | Out-Null
        $evidence = @('runtime.json','simulation.json','home.jpg','overwrite.jpg','confirm_load.jpg','restored.jpg',
            'slots1.jpg','mail.jpg','pitch_log.jpg','exercise.jpg','graduation1.jpg','shelter.jpg','newcomers.jpg',
            'carry.jpg','promise.jpg','rescued2.jpg','rescued3.jpg','graduation3.jpg','photo.jpg','page0.jpg',
            'page1.jpg','page2.jpg','history.jpg','alumnus.jpg','old_game.jpg')
        foreach ($item in $evidence) {
            Copy-Item -LiteralPath (Join-Path '.p6b-captures' $item) -Destination (Join-Path 'docs/p6b' $item)
        }
    }
} finally { Pop-Location }
