param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-ExpeditionCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p6d-captures' "$Label.log"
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
    New-Item -ItemType Directory -Path '.p6d-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    Invoke-ExpeditionCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    Invoke-ExpeditionCheck 'simulation' ($headless+@('--script','res://tests/p6d_simulation.gd')) 'P6D_TEST .*"errors":\[\]'
    $window = @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','10000','--','--p6d-qa')
    $pass = 'P6D_RUNTIME .*"errors":\[\]'
    $session = "--sample=$([DateTime]::UtcNow.Ticks)"
    Invoke-ExpeditionCheck 'before_restart' ($window+@('--p6d-write',$session)) $pass
    Invoke-ExpeditionCheck 'restart' ($window+@('--p6d-read',$session)) $pass
    function Get-ExpeditionRewardPage([string]$Report) {
        $result = Get-Content -Raw -Encoding UTF8 -LiteralPath ".p6d-captures/$Report.json" | ConvertFrom-Json
        return ($result.proof.prize_page | ConvertTo-Json -Compress -Depth 5)
    }
    if ((Get-ExpeditionRewardPage 'before_restart') -ne (Get-ExpeditionRewardPage 'restart')) {
        throw 'Reward page changed across processes.'
    }
    Invoke-ExpeditionCheck 'runtime' $window $pass
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p6d' -Force | Out-Null
        $evidence = @('runtime.json','simulation.json','before_restart.json','restart.json',
            'title.jpg','captains.jpg','first.jpg','line.jpg','field.jpg','switch.jpg','reward.jpg','coach.jpg',
            'fork.jpg','loss.jpg','fresh.jpg','video.jpg','video_alt.jpg','relief.jpg','extra.jpg','semi.jpg',
            'final.jpg','crown.jpg','book.jpg')
        foreach ($item in $evidence) {
            Copy-Item -LiteralPath (Join-Path '.p6d-captures' $item) -Destination (Join-Path 'docs/p6d' $item)
        }
    }
} finally { Pop-Location }
