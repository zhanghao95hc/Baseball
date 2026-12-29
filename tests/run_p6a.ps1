param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record,
    [switch]$IncludeEarlier
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-SchoolYearCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p6a-captures' "$Label.log"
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
    New-Item -ItemType Directory -Path '.p6a-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    if ($IncludeEarlier) {
        & (Join-Path $PSScriptRoot 'run_p5.ps1') -Engine $Engine -IncludeEarlier
    } else {
        Invoke-SchoolYearCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    }
    Invoke-SchoolYearCheck 'simulation' ($headless+@('--script','res://tests/p6a_simulation.gd')) 'P6A_TEST .*"errors":\[\]'
    Invoke-SchoolYearCheck 'runtime' @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','4500','--','--p6a-qa') 'P6A_RUNTIME .*"errors":\[\]'
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p6a' -Force | Out-Null
        $evidence = @('runtime.json','simulation.json','title.jpg','recruit.jpg','home.jpg','line.jpg',
            'train.jpg','tired.jpg','critical.jpg','before.jpg','auto.jpg','manual.jpg','release.jpg',
            'record.jpg','report.jpg','review.jpg','handover.jpg','closed.jpg','album.jpg','saved.jpg','calendar.jpg','meeting.jpg')
        foreach ($item in $evidence) {
            Copy-Item -LiteralPath (Join-Path '.p6a-captures' $item) -Destination (Join-Path 'docs/p6a' $item)
        }
    }
} finally { Pop-Location }
