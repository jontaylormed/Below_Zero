# Fills clips that combine-runs.ps1 couldn't place, using the good clips on either side as anchors.
# For each run of missing clips between two placed neighbors in the same recording, it splits the audio
# between them at pauses (trying finer pauses until the piece count equals the number of missing clips),
# transcribes the whole gap at once (short words are heard far better in a row), and accepts the pieces
# only if that transcript matches the expected words. Writes matches-fill.csv for combine-runs.ps1.
#
# Run:  powershell -ExecutionPolicy Bypass -File fill-gaps.ps1 -Raw "<path>\Below Zero.wav" -Model "<path>\ggml-base.en.bin"
param(
  [Parameter(Mandatory = $true)][string]$Raw,
  [Parameter(Mandatory = $true)][string]$Model,
  [double]$Noise = -42,
  [double]$Quiet = -38,
  [double]$MinMatch = 0.6
)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Raw = (Resolve-Path $Raw).Path
$checkDir = Join-Path (Split-Path -Parent $Raw) 'Below Zero cut check'
$ffmpeg = (Get-Command ffmpeg -ErrorAction Stop).Source
$modelDir = Split-Path -Parent (Resolve-Path $Model).Path; $modelName = Split-Path -Leaf $Model

# The matcher from cut-recording.ps1 (BZAlign.Sim), loaded from there so the two never differ.
$cutSrc = [IO.File]::ReadAllText((Join-Path $root 'cut-recording.ps1'))
$cs = [regex]::Match($cutSrc, "(?s)Add-Type -TypeDefinition @'\r?\n(.*?)\r?\n'@").Groups[1].Value
if (-not ('BZAlign' -as [type])) { Add-Type -TypeDefinition $cs }

$items = @(); $WORDS = @{}
foreach ($l in ([IO.File]::ReadAllLines((Join-Path $root 'audio\clips.tsv'), [Text.Encoding]::UTF8) | Select-Object -Skip 1)) { if ($l.Trim()) { $c = $l -split "`t"; $items += $c[0]; $WORDS[$c[0]] = $c[2] } }
$chosen = @{}
foreach ($r in (Import-Csv (Join-Path $checkDir 'combined.csv') -Encoding UTF8)) { $chosen[$r.id] = [pscustomobject]@{ s = [double]::Parse($r.start, $inv); e = [double]::Parse($r.end, $inv); raw = $r.raw } }

function Invoke-FF([string[]]$a) { $err = [IO.Path]::GetTempFileName(); $p = Start-Process -FilePath $ffmpeg -ArgumentList $a -NoNewWindow -Wait -PassThru -RedirectStandardError $err; $t = [IO.File]::ReadAllText($err); Remove-Item $err; return $t }
function Get-Peak([double]$a, [double]$d) { $t = Invoke-FF @('-hide_banner', '-ss', $a.ToString($inv), '-t', $d.ToString($inv), '-i', "`"$Raw`"", '-af', 'volumedetect', '-f', 'null', '-'); $m = [regex]::Match($t, 'max_volume: (-?[\d.]+) dB'); if ($m.Success) { [double]::Parse($m.Groups[1].Value, $inv) } else { -99 } }
function Get-Pieces([double]$a, [double]$b, [double]$d) {
  $t = Invoke-FF @('-hide_banner', '-nostats', '-ss', $a.ToString($inv), '-t', ($b - $a).ToString($inv), '-i', "`"$Raw`"", '-af', "silencedetect=noise=$($Noise.ToString($inv))dB:d=$($d.ToString($inv))", '-f', 'null', '-')
  $sil = @(); $open = $null
  foreach ($line in ($t -split "`n")) {
    $m = [regex]::Match($line, 'silence_start: (-?[\d.]+)'); if ($m.Success) { $open = [math]::Max(0.0, [double]::Parse($m.Groups[1].Value, $inv)) }
    $m = [regex]::Match($line, 'silence_end: ([\d.]+)'); if ($m.Success) { $sil += , @($open, [double]::Parse($m.Groups[1].Value, $inv)); $open = $null }
  }
  if ($null -ne $open) { $sil += , @($open, ($b - $a)) }
  $out = @(); $p = 0.0
  foreach ($s in $sil) { if ($s[0] - $p -gt 0.06) { $out += [pscustomobject]@{ a = $a + $p; b = $a + $s[0] } }; $p = $s[1] }
  if (($b - $a) - $p -gt 0.06) { $out += [pscustomobject]@{ a = $a + $p; b = $b } }
  return @($out | Where-Object { (Get-Peak $_.a ([math]::Max(0.05, $_.b - $_.a))) -ge $Quiet })
}
function Get-Text([double]$a, [double]$b) {
  $dest = Join-Path $modelDir 'bz-fill.txt'; if (Test-Path $dest) { Remove-Item $dest }
  [void](Start-Process -FilePath $ffmpeg -WorkingDirectory $modelDir -NoNewWindow -Wait -PassThru -RedirectStandardError ([IO.Path]::GetTempFileName()) -ArgumentList @('-hide_banner', '-nostats', '-ss', $a.ToString($inv), '-t', ($b - $a).ToString($inv), '-i', "`"$Raw`"", '-af', "whisper=model=${modelName}:language=en:queue=30:destination=bz-fill.txt:format=text", '-f', 'null', 'NUL'))
  if (Test-Path $dest) { ((Get-Content $dest -Encoding UTF8) -join ' ').Trim() } else { '' }
}

$rows = @('id,start,end,match,heard,raw'); $filled = 0; $left = @()
$i = 0
while ($i -lt $items.Count) {
  if ($chosen.ContainsKey($items[$i])) { $i++; continue }
  $j = $i; while ($j -lt $items.Count -and -not $chosen.ContainsKey($items[$j])) { $j++ }
  $run = @($items[$i..($j - 1)])
  $prev = if ($i -gt 0) { $chosen[$items[$i - 1]] } else { $null }
  $next = if ($j -lt $items.Count) { $chosen[$items[$j]] } else { $null }
  $i = $j
  if (-not $prev -or -not $next -or $prev.raw -ne $Raw -or $next.raw -ne $Raw -or $next.s -le $prev.e -or ($next.s - $prev.e) -gt 20) { $left += $run; continue }
  $a = $prev.e + 0.01; $b = $next.s - 0.01
  $pieces = @()
  foreach ($d in 0.15, 0.1, 0.07, 0.05) { $pieces = @(Get-Pieces $a $b $d); if ($pieces.Count -ge $run.Count) { break } }
  $heard = Get-Text ([math]::Max(0, $a - 0.1)) ($b + 0.1)
  $want = ($run | ForEach-Object { $WORDS[$_] }) -join ' '
  $sim = [BZAlign]::Sim($want, $heard)
  "{0,-38} {1} pieces for {2} clips  heard ""{3}""  match {4:0.00}" -f ($run -join ' '), $pieces.Count, $run.Count, $heard, $sim
  # A number one word off is a different number, so a run with a number in it must match exactly.
  $need = if ($run | Where-Object { $_ -match '^(n\d+|h\d|k1)$' }) { 0.97 } else { $MinMatch }
  if ($pieces.Count -ne $run.Count -or $sim -lt $need) { $left += $run; continue }
  for ($k = 0; $k -lt $run.Count; $k++) {
    $rows += ('{0},{1:0.000},{2:0.000},{3:0.000},"{4}","{5}"' -f $run[$k], [math]::Max($a, $pieces[$k].a - 0.03), [math]::Min($b, $pieces[$k].b + 0.06), $sim, ($heard -replace '"', "'"), $Raw)
    $filled++
  }
}
[IO.File]::WriteAllLines((Join-Path $checkDir 'matches-fill.csv'), $rows, (New-Object Text.UTF8Encoding $false))
"Filled $filled clips. Still to record ($($left.Count)): $($left -join ', ')"
