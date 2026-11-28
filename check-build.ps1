# Fails if the tool could send anything anywhere, store anything, or load from another site.
# Run:  powershell -ExecutionPolicy Bypass -File check-build.ps1
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$tools = @('index.html')
$rules = [ordered]@{
  'a network call (fetch)'        = '\bfetch\s*\('
  'a network call (XMLHttpRequest)' = 'XMLHttpRequest'
  'a network call (sendBeacon)'   = 'sendBeacon'
  'a network call (WebSocket)'    = 'WebSocket'
  'an outside address'            = 'https?://(?!www\.w3\.org/2000/svg)'
  'saved data (localStorage)'     = 'localStorage'
  'saved data (sessionStorage)'   = 'sessionStorage'
  'saved data (indexedDB)'        = 'indexedDB'
  'saved data (cookies)'          = 'document\.cookie'
  'an outside stylesheet'         = '<link[^>]+href='
  'an outside script'             = '<script[^>]+src='
  'a CSS import'                  = '@import'
}
$failed = 0
foreach ($tool in $tools) {
  $src = [IO.File]::ReadAllText((Join-Path $root $tool))
  foreach ($name in $rules.Keys) {
    $m = [regex]::Matches($src, $rules[$name])
    if ($m.Count -gt 0) {
      $failed++
      Write-Host "FAIL: $tool has $name ($($m.Count) found)" -ForegroundColor Red
    }
  }
}
foreach ($f in @('fonts/AtkinsonHyperlegible-400.woff2', 'fonts/AtkinsonHyperlegible-700.woff2', 'fonts/OFL-atkinsonhyperlegible.txt', 'checks.html', 'LICENSE', 'README.md')) {
  if (-not (Test-Path (Join-Path $root $f))) { $failed++; Write-Host "FAIL: missing $f" -ForegroundColor Red }
}
if ($failed -gt 0) { Write-Host "$failed problem(s) found."; exit 1 }
Write-Host 'PASS: no network calls, no saved data, no outside files. Fonts, checks page, license and README present.' -ForegroundColor Green
exit 0
