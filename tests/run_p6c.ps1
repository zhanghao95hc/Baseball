param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [switch]$Record,
    [switch]$IncludeEarlier
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Engine)) { throw 'Provide the Godot 4.7.1 console path with -Engine.' }

function Invoke-CampaignContentCheck([string]$Label, [string[]]$Arguments, [string]$Expected) {
    $log = Join-Path '.p6c-captures' "$Label.log"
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
    New-Item -ItemType Directory -Path '.p6c-captures' -Force | Out-Null
    $headless = @('--headless','--path','.')
    if ($IncludeEarlier) {
        & (Join-Path $PSScriptRoot 'run_p6b.ps1') -Engine $Engine -IncludeEarlier
    } else {
        Invoke-CampaignContentCheck 'import' ($headless+@('--editor','--import')) '4.7.1'
    }
    Invoke-CampaignContentCheck 'simulation' ($headless+@('--script','res://tests/p6c_simulation.gd')) 'P6C_TEST .*"errors":\[\]'
    Invoke-CampaignContentCheck 'runtime' @('--path','.','--resolution','1920x1080','--position','20,30','--quit-after','4800','--','--p6c-qa') 'P6C_RUNTIME .*"errors":\[\]'
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p6c' -Force | Out-Null
        $evidence = @('runtime.json','simulation.json','home.jpg','industry.jpg','regional.jpg','national.jpg','batter.jpg',
            'request.jpg','letters.jpg','answer.jpg','loaded.jpg','letter1.jpg','letter2.jpg','notes.jpg','letter3.jpg',
            'letter4.jpg','film.jpg','film_follow.jpg','letter5.jpg','loss.jpg','honors.jpg','snapshot.jpg','inherit.jpg',
            'rematch.jpg','sample_title.jpg','sample_crown.jpg','sample_bullpen.jpg','sample_bench.jpg')
        foreach ($item in $evidence) {
            Copy-Item -LiteralPath (Join-Path '.p6c-captures' $item) -Destination (Join-Path 'docs/p6c' $item)
        }
    }
} finally { Pop-Location }
