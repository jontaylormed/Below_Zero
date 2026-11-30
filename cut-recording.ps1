# Cuts one long recording of the booth script (audio/RECORDING-SCRIPT.md) into one MP3 per clip.
# The clips, their order and their words are in audio/clips.tsv, which matches the tool's SAY list.
#
# Run:  powershell -ExecutionPolicy Bypass -File cut-recording.ps1 -Raw "<path>\Below Zero raw - full run.wav" -Model "<path>\ggml-base.en.bin"
#   -Model <path>  match each stretch of speech to its clip by its words, using a whisper.cpp model such as
#                  ggml-base.en.bin (runs on this computer; nothing is uploaded). Strongly recommended:
#                  it copes with a spoken "cancel" after a fumble, re-reads, and lines split by a pause.
#   -DryRun        report only, write nothing
#   -Force         overwrite MP3s already in audio/
#   -Noise -42     silence threshold in dB (raise toward -35 for a noisy room, lower toward -50 for a quiet one)
#   -LineGap 0.65  shortest silence that ends a stretch; for a fast read use 0.15 (each piece is matched, and
#                  pieces of one line are joined back up)
#   -Quiet -38     a sound that never peaks above this (dB) is treated as a breath or noise; lower it for
#                  softly read lines, keeping it above background noise such as a neighbor (-28 by default)
#   -DropAt 61.2   drop the stretch that starts near this time (seconds); comma-separated for several
#   -JoinAt 88.0   join the stretch that starts near this time to the one after it
#   -SplitAt 293.7 split the stretch around this time at its nearest pause (two lines read too close together)
#   -TailScale 2   more room tone at the ends of clips (the tool adds its own pauses at punctuation)
#   -Gain 10.8     turn every clip up by the same amount in dB (plain volume only, no EQ or compression),
#                  so clips stay matched; refused if it would push the recording's peak above -1 dB
#
# How the recording is read (see the booth script): one line at a time with a breath between lines; a fumble:
# say "cancel" and read the line again. Nothing is processed: no EQ, compression or normalizing.
param(
  [Parameter(Mandatory = $true)][string]$Raw,
  [string]$Model = '',
  [double]$Noise = -42,
  [double]$LineGap = 0.65,
  [double]$Quiet = -28,
  [string[]]$Only = @(),
  [double[]]$DropAt = @(),
  [double[]]$JoinAt = @(),
  [double[]]$SplitAt = @(),
  [double]$TailScale = 1.0,
  [double]$Gain = 0,
  [switch]$DryRun,
  [switch]$Force,
  [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutDir) { $OutDir = Join-Path $root 'audio' }
if (-not (Test-Path $Raw)) { throw "Recording not found: $Raw" }
$Raw = (Resolve-Path $Raw).Path
$ffmpeg = (Get-Command ffmpeg -ErrorAction Stop).Source
$ffprobe = (Get-Command ffprobe -ErrorAction Stop).Source

# ---- Cut rules -------------------------------------------------------------
$LINE_GAP = $LineGap
$INNER_MIN = [math]::Min(0.25, $LineGap)  # shortest silence counted at all
$CLAP_MAX = 0.2     # a sound this short is a click
$CLAP_PEAK = -20    # a short sound peaking above this is a clap; quieter ones are clicks and are ignored
$QUIET_PEAK = $Quiet  # a sound that never peaks above this is a breath or a noise, not speech (-Quiet)
$HEAD = 0.03        # room kept before the first sound
$TAIL = 0.06 * $TailScale  # room kept after the last sound; the tool adds pauses at punctuation itself

# ---- The clips, in recording order ----------------------------------------------
$tsv = Join-Path $root 'audio\clips.tsv'
$items = @(); $WORDS = @{}
foreach ($l in ([IO.File]::ReadAllLines($tsv, [Text.Encoding]::UTF8) | Select-Object -Skip 1)) {
  if (-not $l.Trim()) { continue }
  $c = $l -split "`t"
  $items += [pscustomobject]@{ id = $c[0]; kind = $c[1] }
  $WORDS[$c[0]] = $c[2]
}
# The list must match the tool exactly: its SAY lines plus the number and math clips.
$src = [IO.File]::ReadAllText((Join-Path $root 'index.html'))
$sayBlock = [regex]::Match($src, '(?s)const SAY = \{(.*?)\n\};').Groups[1].Value
$toolIds = @([regex]::Matches($sayBlock, '(?m)^\s*"([a-z0-9-]+)":') | ForEach-Object { $_.Groups[1].Value })
$toolIds += (0..99 | ForEach-Object { "n$_" }) + (1..9 | ForEach-Object { "h$_" }) + @('k1', 'neg', 'deg', 'deg1', 'op-minus', 'op-plus', 'op-equals')
$off = @($toolIds | Where-Object { -not $WORDS.ContainsKey($_) }) + @($items.id | Where-Object { $toolIds -notcontains $_ })
if ($off.Count) { throw "audio/clips.tsv and the tool's clips don't match: $($off -join ', ')." }
# A pickup recording of just a few lines: look only for those, in the order -Only lists them (the pickup sheet's order).
if ($Only.Count) {
  $Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
  $bad = @($Only | Where-Object { -not $WORDS.ContainsKey($_) })
  if ($bad.Count) { throw "-Only names clips that don't exist: $($bad -join ', ')" }
  $byId = @{}; foreach ($it in $items) { $byId[$it.id] = $it }
  $items = @($Only | Select-Object -Unique | ForEach-Object { $byId[$_] })
}

Add-Type -TypeDefinition @'
using System;
using System.Text;
public static class BZAlign {
  static readonly string[] Ones = { "zero","one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve","thirteen","fourteen","fifteen","sixteen","seventeen","eighteen","nineteen" };
  static readonly string[] Tens = { "", "", "twenty","thirty","forty","fifty","sixty","seventy","eighty","ninety" };
  static string Words(long v) {
    if (v < 20) return Ones[v];
    if (v < 100) return Tens[v / 10] + (v % 10 > 0 ? " " + Ones[v % 10] : "");
    if (v < 1000) return Ones[v / 100] + " hundred" + (v % 100 > 0 ? " " + Words(v % 100) : "");
    if (v < 10000) return Words(v / 1000) + " thousand" + (v % 1000 > 0 ? " " + Words(v % 1000) : "");
    return "";
  }
  public static string Norm(string s) {
    /* Sound labels from the transcriber, like "(clears throat)" or "*sigh*", are not words. */
    s = System.Text.RegularExpressions.Regex.Replace(s ?? "", @"\([^)]*\)|\[[^\]]*\]|\*[^*]*\*", " ");
    s = s.ToLowerInvariant().Replace(",", "");
    var sb = new StringBuilder();
    int i = 0;
    while (i < s.Length) {
      if (char.IsDigit(s[i])) { int j = i; while (j < s.Length && char.IsDigit(s[j])) j++; long v; if (long.TryParse(s.Substring(i, j - i), out v) && v < 10000) sb.Append(" " + Words(v) + " "); else sb.Append(' '); i = j; continue; }
      char c = s[i];
      sb.Append((c >= 'a' && c <= 'z') || c == '\'' ? c : ' ');
      i++;
    }
    return string.Join(" ", sb.ToString().Replace("'", "").Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries));
  }
  static int Lev(string a, string b) {
    var d = new int[b.Length + 1];
    for (int j = 0; j <= b.Length; j++) d[j] = j;
    for (int i = 1; i <= a.Length; i++) {
      int prev = d[0]; d[0] = i;
      for (int j = 1; j <= b.Length; j++) { int t = d[j]; d[j] = Math.Min(Math.Min(d[j] + 1, d[j - 1] + 1), prev + (a[i - 1] == b[j - 1] ? 0 : 1)); prev = t; }
    }
    return d[b.Length];
  }
  public static double Sim(string a, string b) {
    a = Norm(a); b = Norm(b);
    if (a.Length == 0 && b.Length == 0) return 1;
    if (a.Length == 0 || b.Length == 0) return 0;
    return 1.0 - (double)Lev(a, b) / Math.Max(a.Length, b.Length);
  }
  static double SimNorm(string a, string b) {
    if (a.Length == 0 && b.Length == 0) return 1;
    if (a.Length == 0 || b.Length == 0) return 0;
    return 1.0 - (double)Lev(a, b) / Math.Max(a.Length, b.Length);
  }
  // For each item, the first segment and how many segments (1-12; a line read with pauses comes in
  // several pieces) it uses; -1, 0 when not found.
  public static int[] Align(string[] segsRaw, string[] itemsRaw, int band) {
    int n = segsRaw.Length, m = itemsRaw.Length;
    var segs = new string[n]; var items = new string[m];
    for (int j = 0; j < n; j++) segs[j] = Norm(segsRaw[j]);
    for (int i = 0; i < m; i++) items[i] = Norm(itemsRaw[i]);
    double NEG = -1e18;
    var dp = new double[n + 1, m + 1]; var how = new int[n + 1, m + 1];
    for (int j = 0; j <= n; j++) for (int i = 0; i <= m; i++) dp[j, i] = NEG;
    dp[0, 0] = 0;
    for (int j = 0; j <= n; j++) for (int i = 0; i <= m; i++) {
      double v = dp[j, i]; if (v == NEG) continue;
      /* Skipping a piece costs a little, unless nothing was heard in it (then it is free). */
      double skip = j < n && segs[j].Length == 0 ? 0.0 : 0.15;
      if (j < n && v - skip > dp[j + 1, i]) { dp[j + 1, i] = v - skip; how[j + 1, i] = 0; }
      if (i < m && v - 0.7 > dp[j, i + 1]) { dp[j, i + 1] = v - 0.7; how[j, i + 1] = -1; }
      if (i < m && Math.Abs(j * (double)m / Math.Max(1, n) - i) <= band) {
        string joined = "";
        int limit = (int)(items[i].Length * 1.6) + 10;
        for (int k = 1; k <= 12 && j + k <= n; k++) {
          string add = segs[j + k - 1];
          joined = joined.Length == 0 ? add : (add.Length == 0 ? joined : joined + " " + add);
          if (k > 1 && joined.Length > limit) break;
          double s = SimNorm(items[i], joined);
          double w = v + (s - 0.45) - 0.03 * (k - 1) + 1e-4 * j;
          if (w > dp[j + k, i + 1]) { dp[j + k, i + 1] = w; how[j + k, i + 1] = k; }
        }
      }
    }
    var res = new int[2 * m];
    for (int i = 0; i < m; i++) { res[2 * i] = -1; res[2 * i + 1] = 0; }
    int jj = n, ii = m;
    while (jj > 0 || ii > 0) {
      int h = how[jj, ii];
      if (h == 0) jj--;
      else if (h == -1) ii--;
      else { res[2 * (ii - 1)] = jj - h; res[2 * (ii - 1) + 1] = h; jj -= h; ii--; }
    }
    return res;
  }
}
'@

# ---- Find the sounds ----------------------------------------------------------
function Invoke-FF([string[]]$ffArgs) {
  $err = [IO.Path]::GetTempFileName()
  $p = Start-Process -FilePath $ffmpeg -ArgumentList $ffArgs -NoNewWindow -Wait -PassThru -RedirectStandardError $err
  $t = [IO.File]::ReadAllText($err); Remove-Item $err
  if ($p.ExitCode -ne 0) { throw "ffmpeg failed: $t" }
  return $t
}
function Get-Peak([double]$a, [double]$d) {
  $t = Invoke-FF @('-hide_banner', '-ss', $a.ToString($inv), '-t', $d.ToString($inv), '-i', "`"$Raw`"", '-af', 'volumedetect', '-f', 'null', '-')
  $m = [regex]::Match($t, 'max_volume: (-?[\d.]+|-inf) dB')
  if (-not $m.Success -or $m.Groups[1].Value -eq '-inf') { return -99 }
  return [double]::Parse($m.Groups[1].Value, $inv)
}
$dur = [double]::Parse((& $ffprobe -v error -show_entries format=duration -of csv=p=0 "$Raw").Trim(), $inv)
$top = Get-Peak 0 $dur
$CLAP_PEAK = [math]::Min($CLAP_PEAK, $top - 6)
$QUIET_PEAK = [math]::Min($QUIET_PEAK, $top - 16)
$log = Invoke-FF @('-hide_banner', '-nostats', '-i', "`"$Raw`"", '-af', "silencedetect=noise=$($Noise.ToString($inv))dB:d=$($INNER_MIN.ToString($inv))", '-f', 'null', '-')
$sil = @(); $open = $null
foreach ($line in ($log -split "`n")) {
  $m = [regex]::Match($line, 'silence_start: (-?[\d.]+)'); if ($m.Success) { $open = [math]::Max(0.0, [double]::Parse($m.Groups[1].Value, $inv)) }
  $m = [regex]::Match($line, 'silence_end: ([\d.]+)'); if ($m.Success) { $sil += , @($open, [double]::Parse($m.Groups[1].Value, $inv)); $open = $null }
}
if ($null -ne $open) { $sil += , @($open, $dur) }
$sounds = @(); $t = 0.0
foreach ($s in $sil) { if ($s[0] - $t -gt 0.01) { $sounds += [pscustomobject]@{ a = $t; b = $s[0] } }; $t = $s[1] }
if ($dur - $t -gt 0.01) { $sounds += [pscustomobject]@{ a = $t; b = $dur } }
if (-not $sounds.Count) { throw "No sound found above $Noise dB. Try a lower -Noise." }

$segs = New-Object System.Collections.ArrayList
$cur = $null
foreach ($s in $sounds) {
  if ($null -eq $cur -or ($s.a - $cur.parts[$cur.parts.Count - 1].b) -ge $LINE_GAP) {
    $cur = [pscustomobject]@{ parts = New-Object System.Collections.ArrayList; note = '' }; [void]$segs.Add($cur)
  }
  [void]$cur.parts.Add($s)
}
function SegA($g) { $g.parts[0].a }
function SegB($g) { $g.parts[$g.parts.Count - 1].b }

foreach ($j in ($JoinAt | Sort-Object -Descending)) {
  $i = 0..($segs.Count - 2) | Where-Object { [math]::Abs((SegA $segs[$_]) - $j) -lt 0.6 } | Select-Object -First 1
  if ($null -eq $i) { throw "-JoinAt $j matches no line start." }
  foreach ($p in $segs[$i + 1].parts) { [void]$segs[$i].parts.Add($p) }; $segs.RemoveAt($i + 1)
}
foreach ($t0 in $SplitAt) {
  $i = 0..($segs.Count - 1) | Where-Object { (SegA $segs[$_]) -le $t0 -and (SegB $segs[$_]) -ge $t0 } | Select-Object -First 1
  if ($null -eq $i -or $segs[$i].parts.Count -lt 2) { throw "-SplitAt $t0 is not inside a line with a pause in it." }
  $ps = $segs[$i].parts; $best = 1
  for ($k = 1; $k -lt $ps.Count; $k++) { if ([math]::Abs(($ps[$k - 1].b + $ps[$k].a) / 2 - $t0) -lt [math]::Abs(($ps[$best - 1].b + $ps[$best].a) / 2 - $t0)) { $best = $k } }
  $splitSeg = [pscustomobject]@{ parts = New-Object System.Collections.ArrayList; note = '' }
  for ($k = $best; $k -lt $ps.Count; $k++) { [void]$splitSeg.parts.Add($ps[$k]) }
  $ps.RemoveRange($best, $ps.Count - $best)
  $segs.Insert($i + 1, $splitSeg)
}
foreach ($d in $DropAt) {
  $i = 0..($segs.Count - 1) | Where-Object { [math]::Abs((SegA $segs[$_]) - $d) -lt 0.6 } | Select-Object -First 1
  if ($null -eq $i) { throw "-DropAt $d matches no line start." }
  $segs[$i].note = 'dropped (-DropAt)'
}

# Breaths, clicks and claps.
$events = @()
for ($i = 0; $i -lt $segs.Count; $i++) {
  $g = $segs[$i]; if ($g.note) { continue }
  if ((Get-Peak (SegA $g) ((SegB $g) - (SegA $g) + 0.01)) -lt $QUIET_PEAK) {
    $g.note = 'quiet sound (breath or noise), ignored'; $events += "quiet sound at $((SegA $g).ToString('0.0', $inv)) s: ignored"; continue
  }
  while ($g.parts.Count -gt 1) {
    $did = $false
    foreach ($edge in @(($g.parts.Count - 1), 0)) {
      $p = $g.parts[$edge]; $pd = $p.b - $p.a; $pk = Get-Peak $p.a ([math]::Max($pd, 0.05))
      if ($pk -lt $QUIET_PEAK -or ($pd -le $CLAP_MAX -and $pk -lt $CLAP_PEAK)) {
        $g.parts.RemoveAt($edge); $did = $true
        $events += "quiet sound at $($p.a.ToString('0.0', $inv)) s: trimmed off the edge of a line"
        break
      }
    }
    if (-not $did) { break }
  }
  if ($Model) { continue }
  $last = $g.parts[$g.parts.Count - 1]; $ld = $last.b - $last.a
  if ($ld -gt $CLAP_MAX) { continue }
  $loud = (Get-Peak $last.a ([math]::Max($ld, 0.05))) -ge $CLAP_PEAK
  $at = (SegA $g).ToString('0.0', $inv)
  if ($g.parts.Count -eq 1) {
    if ($loud) {
      $g.note = 'clap'
      for ($k = $i - 1; $k -ge 0; $k--) { if (-not $segs[$k].note) { $segs[$k].note = 'fumble (before a clap)'; break } }
      $events += "clap at $at s: threw out the read before it"
    } else { $g.note = 'click (ignored)'; $events += "quiet click at $at s: ignored" }
  } elseif ($loud) {
    $g.note = 'fumble (clap right after)'; $events += "read ending in a clap at $at s: threw it out"
  }
}
$kept = @($segs | Where-Object { -not $_.note })

$rawDir = Split-Path -Parent $Raw
$checkDir = Join-Path $rawDir 'Below Zero cut check'
New-Item -ItemType Directory -Force $checkDir | Out-Null
$report = New-Object System.Collections.Generic.List[string]
$report.Add("Recording: $Raw ($($dur.ToString('0.0', $inv)) s), threshold $Noise dB, line gap $LINE_GAP s, peak $top dB")
$report.Add("Stretches of speech: $($kept.Count) for $($items.Count) clips. Segments in all: $($segs.Count).")
$events | ForEach-Object { $report.Add($_) }
$report.Add('')
$reportPath = Join-Path $checkDir 'cut-report.txt'

$assign = New-Object object[] $items.Count
$missingIds = @()
if ($Model) {
  if (-not (Test-Path $Model)) { throw "Model not found: $Model" }
  $modelDir = Split-Path -Parent (Resolve-Path $Model).Path; $modelName = Split-Path -Leaf $Model
  # One cache per recording: the keys are times, so two recordings must never share one.
  $cacheFile = Join-Path $checkDir ('transcripts-' + ([IO.Path]::GetFileNameWithoutExtension($Raw) -replace '[^A-Za-z0-9]+', '_') + '.txt')
  $cache = @{}
  if (Test-Path $cacheFile) { foreach ($l in [IO.File]::ReadAllLines($cacheFile, [Text.Encoding]::UTF8)) { $k, $v = $l -split '\|', 2; $cache[$k] = $v } }
  $texts = @()
  for ($j = 0; $j -lt $kept.Count; $j++) {
    $a = SegA $kept[$j]; $b = SegB $kept[$j]
    $key = '{0:0.00}-{1:0.00}' -f $a, $b
    if (-not $cache.ContainsKey($key)) {
      $dest = Join-Path $modelDir 'bz-seg.txt'; if (Test-Path $dest) { Remove-Item $dest }
      $err = [IO.Path]::GetTempFileName()
      $st = [math]::Max(0.0, $a - 0.15)
      $pr = Start-Process -FilePath $ffmpeg -WorkingDirectory $modelDir -NoNewWindow -Wait -PassThru -RedirectStandardError $err -ArgumentList @(
        '-hide_banner', '-nostats', '-ss', $st.ToString('0.000', $inv), '-t', ($b - $st + 0.3).ToString('0.000', $inv), '-i', "`"$Raw`"",
        '-af', "whisper=model=${modelName}:language=en:queue=30:destination=bz-seg.txt:format=text", '-f', 'null', 'NUL')
      Remove-Item $err
      $txt = if (Test-Path $dest) { ((Get-Content $dest -Encoding UTF8) -join ' ').Trim() } else { '' }
      $cache[$key] = $txt -replace '\|', ' '
      Add-Content -Path $cacheFile -Value "$key|$($cache[$key])" -Encoding utf8
      Write-Host ("  heard {0,6:0.0} s: {1}" -f $a, $cache[$key])
    }
    $texts += $cache[$key]
  }
  # A spoken "cancel" (or "clap") throws out the stretch just before it, and is dropped itself. (Going back
  # further, to the last long pause, ate whole groups of quick lines; a fumble read in several phrases gets
  # a hand fix in matches-fix.csv instead.)
  $keep = New-Object System.Collections.ArrayList; $ktext = New-Object System.Collections.ArrayList
  for ($j = 0; $j -lt $kept.Count; $j++) {
    if ($texts[$j] -match '(?i)\b(cancel|clap)\b') {
      $at = (SegA $kept[$j]).ToString('0.0', $inv)
      # "cancel" said in the same breath as the fumble: that stretch is the fumble, so only it goes.
      $rest = @(($texts[$j] -replace '(?i)\b(cancel|clap)\b', ' ') -split '[^A-Za-z0-9]+' | Where-Object { $_ })
      if ($rest.Count -ge 3) { $report.Add("""$($texts[$j])"" at $at s: a fumble and its cancel in one breath, thrown out") }
      elseif ($j -gt 0 -and $keep.Count -and [object]::ReferenceEquals($keep[$keep.Count - 1], $kept[$j - 1])) {
        $kept[$j - 1].note = 'fumble (cancelled)'
        $report.Add("""$($texts[$j])"" at $at s: threw out the read before it (""$($ktext[$ktext.Count - 1])"")")
        $keep.RemoveAt($keep.Count - 1); $ktext.RemoveAt($ktext.Count - 1)
      } else { $report.Add("""$($texts[$j])"" at $at s: dropped") }
      $kept[$j].note = 'cancel'
      continue
    }
    [void]$keep.Add($kept[$j]); [void]$ktext.Add($texts[$j])
  }
  $kept = @($keep); $texts = [string[]]@($ktext)
  $want = [string[]]@($items | ForEach-Object { $WORDS[$_.id] })
  $map = [BZAlign]::Align([string[]]$texts, $want, 90)
  $report.Add('clip                                     start   heard                                   match')
  for ($i = 0; $i -lt $items.Count; $i++) {
    $j0 = $map[2 * $i]; $k = $map[2 * $i + 1]; $id = $items[$i].id
    if ($j0 -lt 0) { $missingIds += $id; $report.Add(('{0,-40}  (not found) expected "{1}"' -f $id, $WORDS[$id])); continue }
    $parts = New-Object System.Collections.ArrayList
    for ($q = $j0; $q -lt $j0 + $k; $q++) { foreach ($p in $kept[$q].parts) { [void]$parts.Add($p) } }
    $heard = ($texts[$j0..($j0 + $k - 1)] -join ' ')
    $sim = [BZAlign]::Sim($WORDS[$id], $heard)
    $assign[$i] = [pscustomobject]@{ parts = $parts; heard = $heard; sim = $sim }
    $flag = if ($sim -lt 0.6) { '  <- CHECK' } else { '' }
    $report.Add(('{0,-40}  {1,6:0.0}  {2,-38}  {3:0.00}{4}' -f $id, $parts[0].a, $heard, $sim, $flag))
  }
  $used = @{}; for ($i = 0; $i -lt $items.Count; $i++) { if ($map[2 * $i] -ge 0) { for ($q = $map[2 * $i]; $q -lt $map[2 * $i] + $map[2 * $i + 1]; $q++) { $used[$q] = 1 } } }
  $report.Add('')
  for ($j = 0; $j -lt $kept.Count; $j++) { if (-not $used.ContainsKey($j)) { $report.Add(('not used: {0,6:0.0} s "{1}" (a re-read or extra speech)' -f (SegA $kept[$j]), $texts[$j])) } }
  [IO.File]::WriteAllLines($reportPath, $report)
  if ($missingIds.Count) { Write-Host "Not found: $($missingIds -join ', '). These can be re-recorded on their own." -ForegroundColor Yellow }
} else {
  $report.Add('start    length  parts  -> clip')
  $ki = 0
  foreach ($g in $segs) {
    $a = SegA $g; $len = (SegB $g) - $a
    $who = if ($g.note) { "($($g.note))" } elseif ($ki -lt $items.Count) { $items[$ki].id + ': ' + $WORDS[$items[$ki].id] } else { '(extra: no clip left)' }
    if (-not $g.note) { $ki++ }
    $report.Add(('{0,7:0.0}  {1,6:0.00}  {2,5}  -> {3}' -f $a, $len, $g.parts.Count, $who))
  }
  [IO.File]::WriteAllLines($reportPath, $report)
  if ($kept.Count -ne $items.Count) {
    Write-Host "Found $($kept.Count) lines, expected $($items.Count). Nothing written." -ForegroundColor Red
    Write-Host "See $reportPath. Match by words with -Model, or fix with -DropAt / -JoinAt, then run again."
    exit 1
  }
  for ($i = 0; $i -lt $kept.Count; $i++) { $assign[$i] = [pscustomobject]@{ parts = $kept[$i].parts; heard = ''; sim = 1 } }
}

# ---- Cut points: each clip from its first sound to its last, cut close ------------
$plan = @(); $warn = @()
for ($i = 0; $i -lt $items.Count; $i++) {
  if ($null -eq $assign[$i]) { continue }
  $it = $items[$i]; $p = $assign[$i].parts; $n = $p.Count
  $first = $p[0].a; $lastB = $p[$n - 1].b
  if ($Model -and $assign[$i].sim -lt 0.6) { $warn += ("{0}: heard ""{1}"", expected ""{2}""" -f $it.id, $assign[$i].heard, $WORDS[$it.id]) }
  $s = [math]::Max(0.0, $first - $HEAD); $e = [math]::Min($dur, $lastB + $TAIL)
  $next = $sounds | Where-Object { $_.a -gt $lastB + 0.01 } | Select-Object -First 1
  if ($next -and $e -gt $next.a - 0.03) { $e = [math]::Max($lastB, $next.a - 0.03) }
  $wc = ($WORDS[$it.id] -split '[\s-]+').Count
  $expect = [math]::Max(0.3, 0.3 * $wc)
  $ratio = ($e - $s) / $expect
  if ($ratio -lt 0.3 -or $ratio -gt 3.5) { $warn += ("{0}: {1:0.00} s is a surprising length for ""{2}""" -f $it.id, ($e - $s), $WORDS[$it.id]) }
  $plan += [pscustomobject]@{ id = $it.id; s = $s; e = $e }
}
$warn | ForEach-Object { Write-Host "CHECK: $_" -ForegroundColor Yellow; $report.Add("CHECK: $_") }
[IO.File]::WriteAllLines($reportPath, $report)

# Save this run's matches, so combine-runs.ps1 can take each clip from whichever run matched it best.
$runName = '{0}-gap{1}-quiet{2}-noise{3}' -f ([IO.Path]::GetFileNameWithoutExtension($Raw) -replace '[^A-Za-z0-9]+', '_'), $LineGap.ToString($inv), $Quiet.ToString($inv), $Noise.ToString($inv)
if ($Only.Count) { $runName += '-only' + $Only.Count }
$csv = @('id,start,end,match,heard,raw')
for ($i = 0; $i -lt $items.Count; $i++) {
  if ($null -eq $assign[$i]) { continue }
  $c = $plan | Where-Object { $_.id -eq $items[$i].id } | Select-Object -First 1
  $csv += ('{0},{1},{2},{3},"{4}","{5}"' -f $c.id, $c.s.ToString('0.000', $inv), $c.e.ToString('0.000', $inv), $assign[$i].sim.ToString('0.000', $inv), ($assign[$i].heard -replace '"', "'"), $Raw)
}
[IO.File]::WriteAllLines((Join-Path $checkDir "matches-$runName.csv"), $csv, (New-Object Text.UTF8Encoding $false))

if ($DryRun) { Write-Host "Dry run: $($plan.Count) of $($items.Count) clips ready to cut. Report: $reportPath" -ForegroundColor Green; exit 0 }

if ($Gain -gt 0 -and $top + $Gain -gt -1) { throw "-Gain $Gain would push the loudest moment ($top dB) to $($top + $Gain) dB. Use $([math]::Floor((-3 - $top) * 10) / 10) or less." }
$gainArgs = if ($Gain -ne 0) { @('-af', "volume=$($Gain.ToString($inv))dB") } else { @() }
New-Item -ItemType Directory -Force $OutDir | Out-Null
$clash = @($plan | Where-Object { Test-Path (Join-Path $OutDir "$($_.id).mp3") })
if ($clash.Count -and -not $Force) { throw "$($clash.Count) MP3s already exist in $OutDir (first: $($clash[0].id).mp3). Run with -Force to replace them." }
foreach ($c in $plan) {
  $out = Join-Path $OutDir "$($c.id).mp3"
  $ffArgs = @('-hide_banner', '-y', '-ss', $c.s.ToString('0.000', $inv), '-t', ($c.e - $c.s).ToString('0.000', $inv), '-i', "`"$Raw`"") + $gainArgs + @('-ac', '1', '-c:a', 'libmp3lame', '-b:a', '160k', "`"$out`"")
  [void](Invoke-FF $ffArgs)
}

$rows = ($plan | ForEach-Object {
  $u = ([Uri](Join-Path $OutDir "$($_.id).mp3")).AbsoluteUri
  $w = [Net.WebUtility]::HtmlEncode($WORDS[$_.id])
  "<tr><td><code>$($_.id)</code></td><td>$w</td><td><audio controls preload=""none"" src=""$u""></audio></td></tr>"
}) -join "`n"
$html = "<!doctype html><meta charset=""utf-8""><title>Below Zero cut check</title><style>body{font:16px system-ui;margin:16px}td{padding:4px 8px;border-bottom:1px solid #ddd}code{font-size:13px}</style><h1>Below Zero cut check</h1><p>$($plan.Count) clips. Play through and note any that sound wrong.</p><table>$rows</table>"
[IO.File]::WriteAllText((Join-Path $checkDir 'listen.html'), $html, (New-Object Text.UTF8Encoding $false))
Write-Host "Wrote $($plan.Count) MP3s to $OutDir" -ForegroundColor Green
Write-Host "Listen through: $(Join-Path $checkDir 'listen.html')"
exit 0
