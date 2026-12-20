<#
  Shared Power BI Desktop helpers, dot-sourced by render_check.ps1 and live.ps1.
  Controls are found by class name and position, never by their labels, so any Desktop display language works.
#>
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Drawing
if (-not ([System.Management.Automation.PSTypeName]'RenderCap').Type) {
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class RenderCap {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
  // Visible pop-up windows of a process (sign-in and error dialogs are separate WinForms windows)
  public static int PopupCount(uint target) {
    int n = 0;
    EnumWindows((h, l) => { uint pid; GetWindowThreadProcessId(h, out pid);
      if (pid == target && IsWindowVisible(h)) { var c = new System.Text.StringBuilder(128); GetClassName(h, c, 128);
        if (c.ToString().Contains(".20008.")) n++; }
      return true; }, IntPtr.Zero);
    return n; }
}
'@
}
$AE = [System.Windows.Automation.AutomationElement]
$CT = [System.Windows.Automation.ControlType]

function Find-Type($el, $type) {
  $cond = New-Object System.Windows.Automation.PropertyCondition($AE::ControlTypeProperty, $type)
  @($el.FindAll([System.Windows.Automation.TreeScope]::Descendants, $cond))
}
function Invoke-Element($el) {
  $p = $null
  if ($el.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$p)) { $p.Select(); return }
  if ($el.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$p)) { $p.Invoke() }
}
function Get-PageHost($win) {   # the report canvas: class names are the same in every display language
  Find-Type $win $CT::Group | Where-Object { $_.Current.ClassName -match 'visualContainerHost' } | Select-Object -First 1
}
function Get-DesktopExe {
  $store = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\PBIDesktopStore.exe"
  if (Test-Path $store) { return $store }
  $msi = Join-Path $env:ProgramFiles "Microsoft Power BI Desktop\bin\PBIDesktop.exe"
  if (Test-Path $msi) {
    Write-Warning "Microsoft Store Desktop not found; using installer version $((Get-Item $msi).VersionInfo.FileVersion). Versions older than 2.157 cut off labels (#1)."
    return $msi
  }
  throw "Power BI Desktop was not found. Install it from the Microsoft Store."
}

# First open has no data yet: the yellow bar's first button refreshes (class 'action-button' in every language).
# Sometimes a second bar follows ("pending changes" -> Apply changes), and pages captured under it are empty, so click
# each bar in turn. Returns the number of bars still showing (0 = the data is loaded).
function Clear-LoadBars($win, [int]$timeout = 180) {
  for ($round = 0; $round -lt 3; $round++) {
    $bar = Find-Type $win $CT::Button | Where-Object { $_.Current.ClassName -match '^action-button' } | Select-Object -First 1
    if (-not $bar) { break }
    $label = $bar.Current.Name
    Invoke-Element $bar
    $deadline = (Get-Date).AddSeconds($timeout)
    do { Start-Sleep -Seconds 3
      $still = Find-Type $win $CT::Button | Where-Object { $_.Current.ClassName -match '^action-button' -and $_.Current.Name -eq $label }
    } while ($still -and (Get-Date) -lt $deadline)
    Start-Sleep -Seconds 15
  }
  @(Find-Type $win $CT::Button | Where-Object { $_.Current.ClassName -match '^action-button' }).Count
}

# The page rectangle that "Fit to page" draws inside the canvas host: centred across, but flush with the host's
# bottom, because the host keeps a band of about 21px on top. Centring it both ways (as captures did until 2026-12-20)
# showed a strip of canvas above the rail and cut the page's bottom 10px off.
function Get-FitRect($hostRect, [double]$aspect) {
  $pw = [Math]::Min($hostRect.Width, $hostRect.Height * $aspect); $ph = $pw / $aspect
  @{ X = $hostRect.X + ($hostRect.Width - $pw) / 2; Y = $hostRect.Y + $hostRect.Height - $ph; W = $pw; H = $ph }
}
