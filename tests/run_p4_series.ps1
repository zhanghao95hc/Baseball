param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [ValidateRange(1,100000)][int]$Games = 1000, [ValidateRange(1,64)][int]$Workers = 10, [switch]$Record, [switch]$CollectOnly
)
$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    $jobs = @()
    $seen = @{}
    New-Item -ItemType Directory -Force -Path '.p4-captures' | Out-Null
    for ($i=0; (-not $CollectOnly) -and ($i -lt $Workers); $i++) {
        $log = ".p4-captures\series-$i.log"
        $jobs += Start-Process -WindowStyle Hidden -PassThru -FilePath $Engine -WorkingDirectory (Get-Location).Path -ArgumentList @('--headless','--path','.','--script','res://tests/p4_series.gd','--',$i,$Workers,$Games) -RedirectStandardOutput $log -RedirectStandardError "$log.err"
        $jobs[$i].PriorityClass = "BelowNormal"
    }
    foreach ($job in $jobs) { $job.WaitForExit() }
    $rows = [System.Collections.Generic.List[object]]::new()
    for ($i=0; $i -lt $Workers; $i++) {
        $log = ".p4-captures\series-$i.log"
        $ended = Get-Content -LiteralPath $log -Tail 1
        if ((-not $CollectOnly -and $null -ne $jobs[$i].ExitCode -and $jobs[$i].ExitCode -ne 0) -or $ended -notmatch "^P4_SERIES $i \d+ \[\] milliseconds" -or (Get-Item -LiteralPath "$log.err").Length -gt 0) { throw "See $log and $log.err" }
        $batch = Get-Content -Raw -LiteralPath ".p4-captures\series-$i.json" | ConvertFrom-Json
        if ($batch.failures.Count -ne 0) { throw "See $log" }
        foreach ($row in $batch.games) {
            $index = ([int]$row[0] - 240031) / 53
            $pair = "$($row[0])/$($row[1])"
            if ($index -lt 0 -or $index -ge $Games -or [math]::Floor($index) -ne $index -or $index % $Workers -ne $i -or $row[1] -notin @(0,1) -or $row[2] -ne $index%2 -or $seen.ContainsKey($pair)) {
                throw "Bad seed, duplicate match or wrong side in $log"
            }
            $seen[$pair] = $true
            $rows.Add($row)
        }
    }
    if ($rows.Count -ne 2*$Games) { throw 'Unexpected match count' }
    $csv = '.p4-captures\series.csv'
    $lines = @('seed,mirror,qingxiSide,winner,away,home,pitches,pa,contact,fouls,chase,outside,longestLive')
    $lines += foreach ($row in $rows) { $row -join ',' }
    $lines | Set-Content -Encoding ascii -LiteralPath $csv
    $summary = foreach ($mirror in 0,1) {
        $selected = Import-Csv -LiteralPath $csv | Where-Object { [int]$_.mirror -eq $mirror }
        $ties = @($selected | Where-Object winner -eq '-1').Count
        $away = @($selected | Where-Object winner -eq '0').Count
        $pitches = ($selected | Measure-Object pitches -Sum).Sum
        $pa = ($selected | Measure-Object pa -Sum).Sum
        $bad = ($selected | Measure-Object outside -Sum).Sum
        [ordered]@{
            mirror=$mirror; games=$selected.Count; ties=$ties; awayWins=$away; homeWins=$Games-$away-$ties
            awayPctExcludingTies=if ($ties -lt $Games) { [math]::Round(100*$away/($Games-$ties),2) } else { $null }
            pitches=$pitches; pa=$pa; pitchesPerPA=[math]::Round($pitches/$pa,3)
            foulPct=[math]::Round(100*($selected | Measure-Object fouls -Sum).Sum/$pitches,2)
            chasePct=[math]::Round(100*($selected | Measure-Object chase -Sum).Sum/[math]::Max(1,$bad),2)
            failures=0
        }
    }
    $summary | ConvertTo-Json | Set-Content -Encoding ascii -LiteralPath '.p4-captures\series.json'
    if ($Record) {
        New-Item -ItemType Directory -Force -Path 'docs/p4' | Out-Null
        Copy-Item -LiteralPath $csv,'.p4-captures\series.json' -Destination 'docs/p4'
    }
    $summary | ConvertTo-Json
} finally { Pop-Location }
