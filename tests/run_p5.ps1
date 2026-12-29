param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record,
    [switch]$IncludeEarlier
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-ShowcaseCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p5-captures' "$Label.log"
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
    New-Item -ItemType Directory -Path '.p5-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    if ($IncludeEarlier) {
        & (Join-Path $PSScriptRoot 'run_p4.ps1') -Engine $Engine -IncludeEarlier
    } else {
        Invoke-ShowcaseCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    }
    Invoke-ShowcaseCheck 'simulation' ($headless+@('--script','res://tests/p5_simulation.gd')) 'P5_TEST .*"errors":\[\]'
    Invoke-ShowcaseCheck 'runtime' @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','1600','--','--p5-qa') 'P5_RUNTIME .*"errors":\[\]'
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p5' -Force | Out-Null
        $evidence = @('runtime.json','simulation.json','title.jpg','progress.jpg','summer.jpg','awakening.jpg','slam.jpg','stage.jpg',
            'walk.jpg','failure.jpg','traits.jpg','training.jpg','replay.jpg','jump_replay.jpg','dive_replay.jpg','steal.jpg',
            'rank.jpg','machine.jpg','features.jpg','box.jpg','stage3.jpg')
        foreach ($item in $evidence) {
            Copy-Item -LiteralPath (Join-Path '.p5-captures' $item) -Destination (Join-Path 'docs/p5' $item)
        }
    }
} finally { Pop-Location }
