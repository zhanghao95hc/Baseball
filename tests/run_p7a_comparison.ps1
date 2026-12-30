param(
    [string]$Engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe',
    [ValidateRange(1,10000)][int]$Games = 60,
    [ValidateRange(1,32)][int]$Workers = 10,
    [switch]$CollectOnly, [switch]$Record
)
$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
try {
    $dir = '.p7a-captures'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $jobs = @()
    if (-not $CollectOnly) {
        for ($i=0; $i -lt $Workers; $i++) {
            $log = "$dir/pairs-$i.log"
            $jobs += Start-Process -WindowStyle Hidden -PassThru -FilePath $Engine -WorkingDirectory (Get-Location).Path -ArgumentList @('--headless','--path','.','--script','res://tests/p7a_comparison.gd','--',$i,$Workers,$Games) -RedirectStandardOutput $log -RedirectStandardError "$log.err"
            $jobs[$i].PriorityClass = 'BelowNormal'
        }
        foreach ($job in $jobs) { $job.WaitForExit() }
    }
    $samples = @{}
    $rows = [System.Collections.Generic.List[string]]::new()
    for ($i=0; $i -lt $Workers; $i++) {
        $log = "$dir/pairs-$i.log"
        if ((Get-Content -LiteralPath $log -Tail 1) -ne "P7A_PAIRS $i []" -or (Get-Item -LiteralPath "$log.err").Length -gt 0) { throw "Check $log and $log.err" }
        $source = "$dir/pairs-$i.csv"
        if ($i -eq 0) { $rows.Add((Get-Content -LiteralPath $source -TotalCount 1)) }
        $rows.AddRange([string[]]@(Get-Content -LiteralPath $source | Select-Object -Skip 1))
        foreach ($r in Import-Csv -LiteralPath $source) {
            $n = ([int]$r.seed - 240031) / 53
            $key = "$($r.seed)/$($r.raised_mm)"
            if ($n -lt 0 -or $n -ge $Games -or $n % $Workers -ne $i -or [int]$r.qingxi_side -ne $n%2 -or $r.raised_mm -notin @('0','12')) { throw "Bad sample $key" }
            if (-not $samples.ContainsKey($key)) {
                $samples[$key] = [ordered]@{ seed=[int]$r.seed; raised_mm=[int]$r.raised_mm; away=0; home=0; pitches=0; pa=0; contact=0; high=0; highCaught=0; hits=0; hitAndOut=0; rispPA=0; rispHits=0; rispRuns=0 }
            }
            $m = $samples[$key]
            $m.pitches++
            if ($m.pitches -ne [int]$r.pitch) { throw "Missing or duplicate pitch $key/$($r.pitch)" }
            if ($r.side -eq '0') { $m.away += [int]$r.scored } else { $m.home += [int]$r.scored }
            $m.pa += [int]$r.pa
            $m.hits += [int]$r.hit
            if ($r.hit -eq '1' -and [int]$r.outs -gt 0) { $m.hitAndOut++ }
            $m.contact += [int]$r.contact
            if ($r.contact -eq '1' -and [double]$r.angle -ge 35) {
                $m.high++
                if ($r.call -eq 'catch') { $m.highCaught++ }
            }
            if (([int]$r.bases_before -band 6) -ne 0) {
                $m.rispPA += [int]$r.pa
                $m.rispHits += [int]$r.hit
                $m.rispRuns += [int]$r.scored
            }
        }
    }
    if ($samples.Count -ne 2*$Games) { throw 'Missing game or variant' }
    $rows | Set-Content -LiteralPath "$dir/pitches.csv" -Encoding ascii
    $data = $samples.Values | ForEach-Object { [pscustomobject]$_ } | Sort-Object seed,raised_mm
    $summary = foreach ($offset in 0,12) {
        $group = @($data | Where-Object raised_mm -eq $offset)
        $stats = [ordered]@{ raised_mm=$offset; games=$group.Count; ties=@($group | Where-Object { $_.away -eq $_.home }).Count }
        foreach ($field in 'away','home','pitches','pa','contact','high','highCaught','hits','hitAndOut','rispPA','rispHits','rispRuns') {
            $stats[$field] = ($group | Measure-Object $field -Sum).Sum
        }
        $stats
    }
    $summary | ConvertTo-Json | Set-Content -Encoding ascii -LiteralPath "$dir/comparison.json"
    if ($Record) {
        New-Item -ItemType Directory -Path 'docs/p7a' -Force | Out-Null
        Copy-Item -LiteralPath "$dir/pitches.csv","$dir/comparison.json" -Destination 'docs/p7a'
    }
    $summary | ConvertTo-Json
} finally { Pop-Location }
