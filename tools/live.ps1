<#
.SYNOPSIS
  Keep one report open in Power BI Desktop and capture its pages after every edit: the design review loop.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\live.ps1 -Dir out\deepdive-navy-en              # open if needed, reload, capture all pages
  powershell -ExecutionPolicy Bypass -File tools\live.ps1 -Dir out\deepdive-navy-en -Pages 2,Bridge
  powershell -ExecutionPolicy Bypass -File tools\live.ps1 -Dir out\deepdive-navy-en -Pages 1 -Region 0,560,192,160   # 3x zoom on the rail foot
  powershell -ExecutionPolicy Bypass -File tools\live.ps1 -Dir out\deepdive-navy-en -Action close

.NOTES
  Why: render_check.ps1 opens and closes Desktop for every report (about a minute each). Editing a design needs a
  look after every change, so this keeps the window open and uses the Desktop Bridge (powerbi-desktop CLI):
  - report files changed (pages, visuals, theme): `reload`, about 2 seconds, the loaded data stays.
  - model files changed (TMDL: measures, tables): reload does not pick those up (a new measure shows as a broken
    field), so the window is closed and the report opened again, about a minute.

  Output: out\live\<report>\NN-<page>.png, the page alone at its own size (1280x720 for every pilot), and
  NN-<page>-zoom.png for -Region (page coordinates, captured at 3x). The previous round moves to out\live\<report>\prev\
  so a change can be compared with what it replaced.

  Needs the Microsoft Store Desktop 2.157+ (the installer build 2.147 has no Bridge) and
  npm i -g @microsoft/powerbi-desktop-bridge-cli. Never save in Desktop while this runs: the PBIR files are the source,
  and the next generation overwrites them anyway. Only the Desktop window this script opened is closed.
#>
param(
  [Parameter(Mandatory = $true)] [string]$Dir,
  [ValidateSet("shot", "open", "close", "status")] [string]$Action = "shot",
  [string[]]$Pages = @(),   # page numbers (1-based, page order) or display names; empty = every page
  [string]$Region = "",     # "x,y,w,h" in page coordinates (0..1280, 0..720): a zoomed crop
  [int]$TimeoutSeconds = 180
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "desktop_ui.ps1")
$repo = Split-Path -Parent $PSScriptRoot
$dirPath = (Resolve-Path $Dir).Path
$pbip = Get-ChildItem $dirPath -Filter *.pbip | Select-Object -First 1
if (-not $pbip) { throw "no .pbip in $dirPath" }
$name = $pbip.BaseName
$dest = Join-Path $repo "out\live\$name"
$stateFile = Join-Path $dest "state.json"
New-Item -ItemType Directory -Force $dest | Out-Null
if (-not (Get-Command powerbi-desktop -ErrorAction SilentlyContinue)) {
  throw "powerbi-desktop not found: npm i -g @microsoft/powerbi-desktop-bridge-cli"
}

function Invoke-Bridge([string[]]$argv) {
  $raw = & powerbi-desktop @argv 2>&1 | Out-String
  $start = $raw.IndexOf("{")
  if ($start -lt 0) { throw "powerbi-desktop $($argv -join ' '): $raw" }
  $raw.Substring($start) | ConvertFrom-Json
}

# One hash over the model's TMDL files: when it changes, Desktop must open the report again
function Get-ModelHash {
  $def = Join-Path $dirPath "$name.SemanticModel\definition"
  if (-not (Test-Path $def)) { return "" }
  $parts = Get-ChildItem $def -Recurse -File | Sort-Object FullName | ForEach-Object {
    $_.FullName.Substring($def.Length) + "=" + (Get-FileHash $_.FullName -Algorithm MD5).Hash }
  $md5 = [System.Security.Cryptography.MD5]::Create()
  [BitConverter]::ToString($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes(($parts -join "`n")))).Replace("-", "")
}

# The window this script opened for this report, if it is still up and still showing this file
function Get-Instance {
  if (-not (Test-Path $stateFile)) { return $null }
  $s = Get-Content $stateFile -Raw | ConvertFrom-Json
  if (-not (Get-Process -Id $s.pid -ErrorAction SilentlyContinue)) { return $null }
  $st = Invoke-Bridge @("status", "--pid", "$($s.pid)")
  $inst = @($st.instances) | Where-Object { $_.currentFilePath -eq $pbip.FullName } | Select-Object -First 1
  if (-not $inst) { return $null }
  $s
}

function Close-Instance {
  if (Test-Path $stateFile) {
    $s = Get-Content $stateFile -Raw | ConvertFrom-Json
    $p = Get-Process -Id $s.pid -ErrorAction SilentlyContinue
    if ($p) { Stop-Process -Id $s.pid -Force; "closed Desktop (pid $($s.pid))" }
    Remove-Item $stateFile
    # Let the analysis engine let go before the same model opens again (a circular-reference load error once)
    for ($w = 0; $w -lt 30; $w++) { if (-not (Get-Process -Id $s.pid -ErrorAction SilentlyContinue)) { break }; Start-Sleep 1 }
    Start-Sleep -Seconds 4
  }
}

function Open-Instance {
  $exe = Get-DesktopExe
  if ($exe -notlike "*PBIDesktopStore.exe") { throw "The Desktop Bridge needs the Microsoft Store Desktop 2.157+; only the installer build was found." }
  $proc = Start-Process -FilePath $exe -ArgumentList "`"$($pbip.FullName)`"" -PassThru
  "opening $($pbip.Name) in Desktop (pid $($proc.Id)) ..."
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds); $win = $null
  while ((Get-Date) -lt $deadline -and -not $win) {
    Start-Sleep -Seconds 3
    $proc.Refresh()
    if ($proc.HasExited) { throw "Desktop exited while opening $($pbip.Name)" }
    if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
      $w = $AE::FromHandle($proc.MainWindowHandle); if (Get-PageHost $w) { $win = $w }
    }
  }
  if (-not $win) { throw "$name did not open within $TimeoutSeconds s: open it in Desktop to read the error" }
  Start-Sleep -Seconds 5
  if ((Clear-LoadBars $win $TimeoutSeconds) -gt 0) {
    $hint = if ([RenderCap]::PopupCount([uint32]$proc.Id) -gt 1) { " A dialog is open, likely a data source asking how to sign in: choose the sign-in method once in Desktop, then run this again." } else { "" }
    Write-Warning "a refresh or apply-changes bar is still showing: pages may be empty.$hint"
  }
  $st = Invoke-Bridge @("status", "--pid", "$($proc.Id)", "--wait-seconds", "60")
  if (-not (@($st.instances) | Where-Object { $_.bridgeStatus -eq "connected" })) { throw "Desktop opened but the Bridge did not connect" }
  @{ pid = $proc.Id; pbip = $pbip.FullName; modelHash = (Get-ModelHash); opened = (Get-Date).ToString("s") } |
    ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
  "ready: data loaded, Bridge connected"
}

function Get-PageList {
  $pagesDir = Join-Path $dirPath "$name.Report\definition\pages"
  $order = (Get-Content (Join-Path $pagesDir "pages.json") -Raw -Encoding UTF8 | ConvertFrom-Json).pageOrder
  $i = 0
  foreach ($id in $order) {
    $i++
    $pj = Get-Content (Join-Path $pagesDir "$id\page.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    [pscustomobject]@{ n = $i; id = $id; title = $pj.displayName; w = [double]$pj.width; h = [double]$pj.height
                       hidden = ($pj.visibility -eq "HiddenInViewMode") }
  }
}

# Crop the Bridge capture (the whole 'exploration' pane: canvas, filter pane, message bar) to the page itself
function Save-Crop($proc, $raw, $page, $file, $region) {
  $win = $AE::FromHandle($proc.MainWindowHandle)
  $pane = Find-Type $win $CT::Pane | Where-Object { $_.Current.ClassName -eq 'exploration' } | Select-Object -First 1
  $hostEl = Get-PageHost $win
  if (-not $pane -or -not $hostEl) { Copy-Item $raw $file; Write-Warning "page bounds not found: saved the uncropped capture"; return }
  $p = $pane.Current.BoundingRectangle; $hr = $hostEl.Current.BoundingRectangle
  $img = [System.Drawing.Image]::FromFile($raw)
  $k = $img.Width / $p.Width   # capture scale (and display scaling)
  $f = Get-FitRect $hr ($page.w / $page.h)
  $x0 = ($f.X - $p.X) * $k; $y0 = ($f.Y - $p.Y) * $k; $s = $f.W * $k / $page.w   # image pixels per page unit
  if ($region) {
    $src = New-Object System.Drawing.Rectangle ([int]($x0 + $region[0] * $s)), ([int]($y0 + $region[1] * $s)), ([int]($region[2] * $s)), ([int]($region[3] * $s))
    $outW = $src.Width; $outH = $src.Height
  } else {
    $src = New-Object System.Drawing.Rectangle ([int]$x0), ([int]$y0), ([int]($page.w * $s)), ([int]($page.h * $s))
    $outW = [int]$page.w; $outH = [int]$page.h
  }
  $bmp = New-Object System.Drawing.Bitmap $outW, $outH
  $g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'
  $g.DrawImage($img, (New-Object System.Drawing.Rectangle 0, 0, $outW, $outH), $src, 'Pixel')
  $g.Dispose(); $img.Dispose()
  $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

switch ($Action) {
  "close" { Close-Instance; return }
  "open" { Close-Instance; Open-Instance; return }
  "status" {
    $s = Get-Instance
    if ($s) { "open: pid $($s.pid) since $($s.opened); model changed since: $([bool]((Get-ModelHash) -ne $s.modelHash))" } else { "not open" }
    return
  }
}

# shot: make Desktop show the files as they are now
$s = Get-Instance
if (-not $s) { Open-Instance }
elseif ((Get-ModelHash) -ne $s.modelHash) { "model (TMDL) changed: opening the report again"; Close-Instance; Open-Instance }
else {
  $r = Invoke-Bridge @("reload", "--pid", "$($s.pid)")
  if (-not $r.result.success) { throw "reload failed: $($r | ConvertTo-Json -Depth 5)" }
  "reloaded report files"
}
$s = Get-Content $stateFile -Raw | ConvertFrom-Json
$proc = Get-Process -Id $s.pid
$win = $AE::FromHandle($proc.MainWindowHandle)
if ((Clear-LoadBars $win $TimeoutSeconds) -gt 0) { Write-Warning "a refresh or apply-changes bar is still showing: pages may be empty" }

$all = @(Get-PageList)
# -Pages 2,Bridge arrives as one string through powershell -File, so split on commas as well
$keys = @($Pages | ForEach-Object { $_ -split "," } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$want = @(foreach ($pg in $all) { if (-not $keys.Count -or $keys -contains "$($pg.n)" -or $keys -contains $pg.title) { $pg } })
if (-not $want.Count) { throw "no page matches '$($Pages -join ', ')'. Pages: $(($all | ForEach-Object { "$($_.n) $($_.title)" }) -join ' | ')" }
$reg = $null
if ($Region) { $reg = @($Region.Split(",") | ForEach-Object { [double]$_ }); if ($reg.Count -ne 4) { throw "-Region needs x,y,w,h" } }

# Keep the last round for before/after comparison (only the files this round replaces)
$prev = Join-Path $dest "prev"
$tmp = Join-Path $dest "raw"
New-Item -ItemType Directory -Force $prev, $tmp | Out-Null
$scale = if ($reg) { 3 } else { 1 }
Start-Sleep -Seconds 2   # visuals finish their first query after a reload
foreach ($p in $want) {
  $safe = ($p.title -replace '[^\p{L}\p{N}]+', '_').Trim('_')
  $file = Join-Path $dest ("{0:D2}-{1}{2}.png" -f $p.n, $safe, $(if ($reg) { "-zoom" } else { "" }))
  if (Test-Path $file) { Move-Item $file (Join-Path $prev (Split-Path $file -Leaf)) -Force }
  $raw = Join-Path $tmp "$($p.id).png"
  $null = Invoke-Bridge @("screenshot", $p.id, "--pid", "$($s.pid)", "--scale", "$scale", "--output", $raw)
  Save-Crop $proc $raw $p $file $reg
  "  {0}{1}" -f $file.Substring($repo.Length + 1), $(if ($p.hidden) { "  (hidden page)" } else { "" })
}
