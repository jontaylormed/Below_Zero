# Combines several cut-recording.ps1 runs of the same recording: for each clip, takes the run whose words
# matched it best, makes sure no two chosen clips overlap, then cuts the MP3s.
#
# Run:  powershell -ExecutionPolicy Bypass -File combine-runs.ps1 -Raw "<path>\Below Zero raw - full run.wav" [-Gain 4] [-DryRun] [-Force]
# It reads every matches-*.csv that cut-recording.ps1 left in "Below Zero cut check" next to the recording.
#   -Prefer "Below Zero PickUps 4.wav"  a re-take whose clips replace the older reads of the same lines,
#                  however well the older words matched (a new character voice, a corrected word)
#   -EQ "<ffmpeg filters>" -EQFor "Below Zero PickUps 4.wav"  a filter for the clips from the named takes only,
#                  applied before the volume. Only when Jon asks for it: his voice is the product, and every
#                  other clip is plain volume. Used once, for a neighbor's 120 Hz machine hum (see RECORDING-SCRIPT.md).
param(
  [Parameter(Mandatory = $true)][string]$Raw,
  [double]$Gain = 0,
  [double]$LiftNumbers = 0,
  [double]$MinMatch = 0.6,
  [string[]]$Prefer = @(),
  [string]$EQ = '',
  [string[]]$EQFor = @(),
  [switch]$DryRun,
  [switch]$Force,
  [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutDir) { $OutDir = Join-Path $root 'audio' }
$Raw = (Resolve-Path $Raw).Path
$checkDir = Join-Path (Split-Path -Parent $Raw) 'Below Zero cut check'
$ffmpeg = (Get-Command ffmpeg -ErrorAction Stop).Source

# Clips in recording order, with their words and kind.
$items = @(); $WORDS = @{}; $GROUP = @{}
foreach ($l in ([IO.File]::ReadAllLines((Join-Path $root 'audio\clips.tsv'), [Text.Encoding]::UTF8) | Select-Object -Skip 1)) {
  if (-not $l.Trim()) { continue }
  $c = $l -split "`t"; $items += $c[0]; $WORDS[$c[0]] = $c[2]; $GROUP[$c[0]] = $(if ($c[1] -eq 'math') { 'number' } else { $c[1] })
}

# Every run's matches.
$files = Get-ChildItem $checkDir -Filter 'matches-*.csv'
if (-not $files) { throw "No matches-*.csv in $checkDir. Run cut-recording.ps1 (with -DryRun) first." }
$cands = @{}
foreach ($f in $files) {
  $run = $f.BaseName -replace '^matches-', ''
  foreach ($r in (Import-Csv $f.FullName -Encoding UTF8)) {
    $m = [double]::Parse($r.match, $inv)
    if ($m -lt $MinMatch) { continue }
    if (-not $cands.ContainsKey($r.id)) { $cands[$r.id] = @() }
    $src = if ($r.PSObject.Properties['raw'] -and $r.raw) { $r.raw } else { $Raw }
    $cands[$r.id] += [pscustomobject]@{ id = $r.id; s = [double]::Parse($r.start, $inv); e = [double]::Parse($r.end, $inv); m = $m; heard = $r.heard; run = $run; age = $f.LastWriteTime; raw = $src }
  }
}
"Runs: " + (($files | ForEach-Object { $_.BaseName -replace '^matches-', '' }) -join ', ')

# Best match for each clip. On a tie, the shorter take (a longer one with the same words may hold a
# second read or a neighbor's word), then the newer run. Hand fixes (matches-fix.csv) always win, then
# clips from a -Prefer re-take.
$Prefer = @($Prefer | ForEach-Object { $_ -split ',' } | ForEach-Object { [IO.Path]::GetFileName($_.Trim()) } | Where-Object { $_ })
$best = @{}
foreach ($id in $items) {
  if (-not $cands.ContainsKey($id)) { continue }
  $best[$id] = $cands[$id] | Sort-Object @{ e = { if ($_.run -eq 'fix') { 1 } else { 0 } }; Descending = $true }, @{ e = { if ($Prefer -contains [IO.Path]::GetFileName($_.raw)) { 1 } else { 0 } }; Descending = $true }, @{ e = { [math]::Round($_.m, 2) }; Descending = $true }, @{ e = { $_.e - $_.s } }, @{ e = { $_.age }; Descending = $true } | Select-Object -First 1
}

# No two clips may share audio. Where two chosen cuts overlap, the better match keeps its cut and the
# other clip tries its next-best match from another run.
$changed = $true; $guard = 0
while ($changed -and $guard++ -lt 50) {
  $changed = $false
  $chosen = @($best.Values | Sort-Object raw, s)
  for ($i = 0; $i -lt $chosen.Count - 1; $i++) {
    $a = $chosen[$i]; $b = $chosen[$i + 1]
    if ($a.raw -eq $b.raw -and $b.s -lt $a.e - 0.02) {
      $loser = if ($a.m -ge $b.m) { $b } else { $a }
      $alts = @($cands[$loser.id] | Where-Object { $_ -ne $loser -and $_.run -ne $loser.run } | Sort-Object m -Descending)
      $ok = $alts | Where-Object { $x = $_; -not ($best.Values | Where-Object { $_.id -ne $x.id -and $_.raw -eq $x.raw -and $x.s -lt $_.e - 0.02 -and $_.s -lt $x.e - 0.02 }) } | Select-Object -First 1
      if ($ok) { $best[$loser.id] = $ok } else { $best.Remove($loser.id) }
      $changed = $true; break
    }
  }
}

$missing = @($items | Where-Object { -not $best.ContainsKey($_) })
$byRun = $best.Values | Group-Object run | ForEach-Object { "$($_.Name): $($_.Count)" }
"Chosen: $($best.Count) of $($items.Count) clips. From each run: $($byRun -join '; ')"
if ($missing.Count) { "Still missing ($($missing.Count)): $($missing -join ', ')" }
$out = @('id,start,end,match,run,heard,raw') + @($items | Where-Object { $best.ContainsKey($_) } | ForEach-Object { $c = $best[$_]; '{0},{1:0.000},{2:0.000},{3:0.000},{4},"{5}","{6}"' -f $c.id, $c.s, $c.e, $c.m, $c.run, $c.heard, $c.raw })
[IO.File]::WriteAllLines((Join-Path $checkDir 'combined.csv'), $out, (New-Object Text.UTF8Encoding $false))
"Combined list: $(Join-Path $checkDir 'combined.csv')"
if ($DryRun) { exit 0 }

# ---- Volume: plain gain per clip, nothing else ----
# Every main-take clip gets -Gain (number and math clips also get -LiftNumbers). A pickup clip is set to the
# typical level of main-take clips of the same kind, so it sits level with its neighbors. No clip may peak
# above -1 dB.
$EQFor = @($EQFor | ForEach-Object { $_ -split ',' } | ForEach-Object { [IO.Path]::GetFileName($_.Trim()) } | Where-Object { $_ })
if ($EQ -and -not $EQFor.Count) { throw "-EQ needs -EQFor: the takes it is for." }
function EqOf($c) { if ($EQ -and $EQFor -contains [IO.Path]::GetFileName($c.raw)) { $EQ + ',' } else { '' } }
function Get-Vol($c) {
  $err = [IO.Path]::GetTempFileName()
  [void](Start-Process -FilePath $ffmpeg -ArgumentList @('-hide_banner', '-nostats', '-ss', $c.s.ToString('0.000', $inv), '-t', ($c.e - $c.s).ToString('0.000', $inv), '-i', "`"$($c.raw)`"", '-af', ((EqOf $c) + 'volumedetect'), '-f', 'null', 'NUL') -NoNewWindow -Wait -PassThru -RedirectStandardError $err)
  $t = [IO.File]::ReadAllText($err); Remove-Item $err
  [pscustomobject]@{ mean = [double]::Parse([regex]::Match($t, 'mean_volume: (-?[\d.]+)').Groups[1].Value, $inv); max = [double]::Parse([regex]::Match($t, 'max_volume: (-?[\d.]+)').Groups[1].Value, $inv) }
}
$vol = @{}; foreach ($id in $best.Keys) { $vol[$id] = Get-Vol $best[$id] }
$median = { param($xs) $s = @($xs | Sort-Object); if (-not $s.Count) { return $null }; $s[[math]::Floor(($s.Count - 1) / 2)] }
$mainMean = @{}
foreach ($g in ($GROUP.Values | Sort-Object -Unique)) { $mainMean[$g] = & $median @($best.Keys | Where-Object { $GROUP[$_] -eq $g -and $best[$_].raw -eq $Raw } | ForEach-Object { $vol[$_].mean }) }
$clipGain = @{}; $notes = @()
foreach ($id in $best.Keys) {
  $g = $GROUP[$id]
  $want = $Gain + $(if ($g -eq 'number') { $LiftNumbers } else { 0 })
  if ($best[$id].raw -ne $Raw -and $null -ne $mainMean[$g]) {
    $want += [math]::Max(-15, [math]::Min(15, $mainMean[$g] - $vol[$id].mean))
    $notes += ('{0} (pickup): {1:+0.0;-0.0} dB to match the main take''s {2}s' -f $id, $want, $g)
  }
  if ($vol[$id].max + $want -gt -1) { $want = -1 - $vol[$id].max }
  $clipGain[$id] = $want
}
"Typical level of main-take clips by kind: " + (($mainMean.Keys | Sort-Object | ForEach-Object { '{0} {1:0.0} dB' -f $_, $mainMean[$_] }) -join '; ')
$notes | Select-Object -First 30 | ForEach-Object { "  $_" }
New-Item -ItemType Directory -Force $OutDir | Out-Null
$clash = @($best.Keys | Where-Object { Test-Path (Join-Path $OutDir "$_.mp3") })
if ($clash.Count -and -not $Force) { throw "$($clash.Count) MP3s already exist in $OutDir. Run with -Force to replace them." }
foreach ($id in $items) {
  if (-not $best.ContainsKey($id)) { continue }
  $c = $best[$id]
  $err = [IO.Path]::GetTempFileName()
  $af = (EqOf $c) + "volume=$($clipGain[$id].ToString('0.00', $inv))dB"
  $gainArgs = @('-af', $af)
  $args2 = @('-hide_banner', '-y', '-ss', $c.s.ToString('0.000', $inv), '-t', ($c.e - $c.s).ToString('0.000', $inv), '-i', "`"$($c.raw)`"") + $gainArgs + @('-ac', '1', '-c:a', 'libmp3lame', '-b:a', '160k', "`"$(Join-Path $OutDir "$id.mp3")`"")
  $p = Start-Process -FilePath $ffmpeg -ArgumentList $args2 -NoNewWindow -Wait -PassThru -RedirectStandardError $err
  Remove-Item $err
  if ($p.ExitCode -ne 0) { throw "ffmpeg failed on $id" }
}
$rows = ($items | Where-Object { $best.ContainsKey($_) } | ForEach-Object {
  $u = ([Uri](Join-Path $OutDir "$_.mp3")).AbsoluteUri
  "<tr><td><code>$_</code></td><td>$([Net.WebUtility]::HtmlEncode($WORDS[$_]))</td><td><audio controls preload=""none"" src=""$u""></audio></td></tr>"
}) -join "`n"
[IO.File]::WriteAllText((Join-Path $checkDir 'listen.html'), "<!doctype html><meta charset=""utf-8""><title>Below Zero cut check</title><style>body{font:16px system-ui;margin:16px}td{padding:4px 8px;border-bottom:1px solid #ddd}code{font-size:13px}</style><h1>Below Zero cut check</h1><p>$($best.Count) clips. Play through and note any that sound wrong.</p><table>$rows</table>", (New-Object Text.UTF8Encoding $false))
"Wrote $($best.Count) MP3s to $OutDir"
