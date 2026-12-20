<#
.SYNOPSIS
  Build pilots (or take a report folder), open each in Power BI Desktop, refresh, and capture every page.
  Then compare pilots with the committed screenshots.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\render_check.ps1
  powershell -ExecutionPolicy Bypass -File tools\render_check.ps1 -Purpose matrix -Theme midnight -Lang ko
  powershell -ExecutionPolicy Bypass -File tools\render_check.ps1 -Dir examples\StoreKPI

.NOTES
  Why: Microsoft's validator checks the files, not the screen. Files that pass can still render wrong
  (clipped labels, doubled units, an ignored filter), and older Desktop versions render the same files differently (#1).

  Output: out\render\<folder>\NN-<page>.png (the 1280x720 page), out\render\sheet.png (all pages at once),
  and a changed-pixel share per page against templates\<purpose>\screenshots (navy + en pilots only). Needs: pip install pillow.

  Uses the Microsoft Store Desktop when installed (it keeps itself up to date). Works with any Desktop display
  language: controls are found by class and position, not by their labels. Tabs are switched through UI Automation,
  so the mouse isn't moved. Only the Desktop windows this script opens are closed.
#>
param(
  [ValidateSet("all", "dashboard", "table", "matrix", "deepdive", "fulfillment")] [string]$Purpose = "all",
  [string]$Theme = "navy",  # any preset in design-system/tokens.json (the generator rejects unknown ones)
  [string]$Lang = "en",
  [ValidateSet("rail", "top")] [string]$Frame = "rail",
  [string]$Dir = "",
  [int]$TimeoutSeconds = 180
)
$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$outRoot = Join-Path $repo "out\render"
. (Join-Path $PSScriptRoot "desktop_ui.ps1")   # Find-Type, Get-PageHost, Get-DesktopExe, Clear-LoadBars, Get-FitRect
$failed = @()   # reports that never opened or never loaded their data

function Save-Page($proc, $file) {
  $h = $proc.MainWindowHandle
  if ([RenderCap]::IsIconic($h)) { [RenderCap]::ShowWindow($h, 9) | Out-Null; Start-Sleep -Milliseconds 800 }
  $r = New-Object RenderCap+RECT
  [RenderCap]::GetWindowRect($h, [ref]$r) | Out-Null
  $shot = New-Object System.Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T)
  $g = [System.Drawing.Graphics]::FromImage($shot)
  $hdc = $g.GetHdc(); [RenderCap]::PrintWindow($h, $hdc, 2) | Out-Null; $g.ReleaseHdc($hdc); $g.Dispose()
  # "Fit to page" centres the 16:9 page inside the canvas host
  $b = (Get-PageHost ($AE::FromHandle($h))).Current.BoundingRectangle
  $f = Get-FitRect $b (16 / 9)
  $src = New-Object System.Drawing.Rectangle ([int]($f.X - $r.L)), ([int]($f.Y - $r.T)), ([int]$f.W), ([int]$f.H)
  $page = New-Object System.Drawing.Bitmap 1280, 720
  $g = [System.Drawing.Graphics]::FromImage($page)
  $g.InterpolationMode = 'HighQualityBicubic'
  $g.DrawImage($shot, (New-Object System.Drawing.Rectangle 0, 0, 1280, 720), $src, 'Pixel')
  $g.Dispose(); $shot.Dispose()
  $page.Save($file, [System.Drawing.Imaging.ImageFormat]::Png); $page.Dispose()
}

function Test-Report($exe, $dir) {
  $pbip = Get-ChildItem $dir -Filter *.pbip | Select-Object -First 1
  if (-not $pbip) { Write-Warning "no .pbip in $dir"; return }
  $name = $pbip.BaseName
  $pagesDir = Join-Path $dir "$name.Report\definition\pages"
  $order = (Get-Content (Join-Path $pagesDir "pages.json") -Raw -Encoding UTF8 | ConvertFrom-Json).pageOrder
  $titles = foreach ($id in $order) { (Get-Content (Join-Path $pagesDir "$id\page.json") -Raw -Encoding UTF8 | ConvertFrom-Json).displayName }
  $before = @(Get-Process PBIDesktop -ErrorAction SilentlyContinue | ForEach-Object Id)
  # 이전 캡처를 먼저 지운다: 열기에 실패했는데 옛 캡처로 "일치"라고 보고하지 않게
  $dest = Join-Path $outRoot (Split-Path $dir -Leaf)
  New-Item -ItemType Directory -Force $dest | Out-Null
  Get-ChildItem $dest -Filter *.png | Remove-Item

  Start-Process -FilePath $exe -ArgumentList "`"$($pbip.FullName)`""
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds); $proc = $null; $win = $null
  while ((Get-Date) -lt $deadline -and -not $win) {
    Start-Sleep -Seconds 3
    $proc = Get-Process PBIDesktop -ErrorAction SilentlyContinue | Where-Object { $_.Id -notin $before -and $_.MainWindowTitle -like "*$name*" } | Select-Object -First 1
    if ($proc) { $w = $AE::FromHandle($proc.MainWindowHandle); if (Get-PageHost $w) { $win = $w } }
  }
  if (-not $win) {
    Write-Warning "$name did not open within $TimeoutSeconds s: the model or report failed to load (open it in Desktop to read the error)"
    $script:failed += $name
    Get-Process PBIDesktop -ErrorAction SilentlyContinue | Where-Object { $_.Id -notin $before } | Stop-Process -Force
    return
  }

  Start-Sleep -Seconds 5
  if ((Clear-LoadBars $win $TimeoutSeconds) -gt 0) {
    # The load dialog is one pop-up; a second one is usually a data source asking how to sign in (ODBC, databases)
    $hint = if ([RenderCap]::PopupCount([uint32]$proc.Id) -gt 1) { " A dialog is open, likely a data source asking how to sign in: open the report once, choose the sign-in method (Desktop remembers it), then run this again." } else { "" }
    Write-Warning "$name still shows a refresh or apply-changes bar: its pages may be empty.$hint"
    $script:failed += $name
  }

  # Report view = the top tab of the left rail; page tabs carry 'thumbnail-container'
  $tabs = Find-Type $win $CT::TabItem
  $reportView = $tabs | Where-Object { $_.Current.BoundingRectangle.X -lt 8 -and $_.Current.BoundingRectangle.Width -le 48 } |
    Sort-Object { $_.Current.BoundingRectangle.Y } | Select-Object -First 1
  $pageTabs = @($tabs | Where-Object { $_.Current.ClassName -match 'thumbnail-container' } | Sort-Object { $_.Current.BoundingRectangle.X })
  for ($i = 0; $i -lt $pageTabs.Count; $i++) {
    Invoke-Element $pageTabs[$i]; Start-Sleep -Seconds 2
    if ($reportView) { Invoke-Element $reportView }   # moves focus off the tab so its tooltip doesn't cover the page
    Start-Sleep -Seconds 4
    $title = if ($i -lt $titles.Count) { $titles[$i] } else { "page" }
    $safe = ($title -replace '[^\p{L}\p{N}]+', '_').Trim('_')
    Save-Page $proc (Join-Path $dest ("{0:D2}-{1}.png" -f ($i + 1), $safe))
    "  captured $(Split-Path $dir -Leaf) / $title"
  }
  # A run that captures nothing must not pass. Twice before, a report that failed to load was reported as captured;
  # once more when a load error left no page tabs at all, so the loop above simply had nothing to click.
  $shot = @(Get-ChildItem $dest -Filter *.png -ErrorAction SilentlyContinue)
  if ($shot.Count -lt 1 -or ($titles.Count -gt 0 -and $shot.Count -lt $titles.Count)) {
    "  ! $name captured $($shot.Count) of $($titles.Count) pages - the report did not load, or a dialog covered it"
    $script:failed += $name
  }
  Stop-Process -Id $proc.Id -Force
  # Wait for the analysis engine to let go before the next report opens. Two reports built from the same pilot carry the
  # same model name, and opening the next one while the previous workspace is still up produced a circular-reference
  # load error once - the report came up with every measure blank.
  for ($w = 0; $w -lt 30; $w++) {
    if (-not (Get-Process PBIDesktop*, msmdsrv -ErrorAction SilentlyContinue)) { break }
    Start-Sleep -Seconds 1
  }
  Start-Sleep -Seconds 4
}

$exe = Get-DesktopExe
$py = if (Get-Command python -ErrorAction SilentlyContinue) { "python" } else { "py" }
Push-Location $repo
try {
  if ($Dir) {
    Test-Report $exe (Resolve-Path $Dir).Path
  } else {
    $qs = @("tools\quickstart.py", "--theme", $Theme, "--lang", $Lang, "--frame", $Frame)
    $qs += if ($Purpose -eq "all") { @("--all") } else { @("--purpose", $Purpose) }
    & $py @qs | Select-Object -First 1
    $purposes = if ($Purpose -eq "all") { @("dashboard", "table", "matrix", "deepdive", "fulfillment") } else { @($Purpose) }
    $suffix = if ($Frame -eq "rail") { "" } else { "-$Frame" }
    foreach ($p in $purposes) { Test-Report $exe (Join-Path $repo "out\$p-$Theme-$Lang$suffix") }
  }
  & $py tools\render_report.py $outRoot
  $reportExit = $LASTEXITCODE
} finally { Pop-Location }
if ($failed.Count) { Write-Host "FAILED (did not open, or the data did not load): $($failed -join ', ')"; exit 1 }
exit $reportExit
