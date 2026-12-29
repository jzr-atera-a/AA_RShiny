# ============================================================================
# ATERA GITHUB WORKSPACE - one-time setup (run via CREATE_DESKTOP_SHORTCUT.bat)
#   1. Unblock the files that came from a downloaded ZIP
#   2. Check Git for Windows is installed
#   3. Pick the R that has all packages (saved in r_path.txt), offer to install missing ones
#   4. Create the desktop and Start menu icons
# Nothing here touches your Git settings, your SSH keys or your other GitHub account.
# ============================================================================
$ErrorActionPreference = 'Stop'
$launcherDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $launcherDir 'common.ps1')
$appDir = Get-AppDir -LauncherDir $launcherDir
$ico = Join-Path $launcherDir 'atera_github.ico'
$launcher = Join-Path $launcherDir 'open_app.ps1'

function Step([string]$t) { Write-Host ''; Write-Host "=== $t ===" -ForegroundColor Cyan }
function Ok([string]$t)   { Write-Host "  [OK] $t" -ForegroundColor Green }
function Warn([string]$t) { Write-Host "  [!] $t" -ForegroundColor Yellow }
function Bad([string]$t)  { Write-Host "  [X] $t" -ForegroundColor Red }

Write-Host ''
Write-Host '  ATERA GITHUB WORKSPACE - create the desktop icon' -ForegroundColor Magenta
Write-Host "  App folder: $appDir"

Step '1. Unblock files'
try { Get-ChildItem -LiteralPath $appDir -Recurse -File | Unblock-File; Ok 'Files unblocked' }
catch { Warn "Some files could not be unblocked: $($_.Exception.Message)" }

Step '2. Git for Windows'
$gitExe = Get-GitExe
if ($gitExe) { Ok "Git found: $gitExe" }
else {
  Bad 'Git for Windows is not installed.'
  Warn 'Install it from https://git-scm.com/download/win (default options are fine), then run this again.'
  Read-Host 'Press Enter to close'; exit 1
}

Step '3. R with the app packages'
$cands = @(Get-RscriptCandidates)
if ($cands.Count -eq 0) {
  Bad 'R was not found on this computer.'
  Show-Message -Icon 'Error' -Text "R was not found.`nInstall R from https://cran.r-project.org and run CREATE_DESKTOP_SHORTCUT again."
  Read-Host 'Press Enter to close'; exit 1
}
$chosen = $null
foreach ($r in $cands) {
  $miss = @(Get-MissingPackages -Rscript $r)
  if ($miss.Count -eq 0) { Ok "R with everything needed: $r"; $chosen = $r; break }
  Warn "$r -> missing: $($miss -join ', ')"
}
if (-not $chosen) {
  $r = $cands[0]
  $ans = Read-Host "No R has all packages. Install them now into $r ? Needs internet (Y/N)"
  if ($ans -match '^[yY]') {
    Push-Location $appDir; & $r (Join-Path $appDir 'install_packages.R'); Pop-Location
    $miss = @(Get-MissingPackages -Rscript $r)
    if ($miss.Count -eq 0) { Ok 'Packages installed'; $chosen = $r } else { Bad "Still missing: $($miss -join ', ')" }
  }
}
if (-not $chosen) { Bad 'Cannot continue without the packages.'; Read-Host 'Press Enter to close'; exit 1 }
Set-Content -LiteralPath (Join-Path $launcherDir 'r_path.txt') -Value $chosen -Encoding ASCII

Step '4. Create icons'
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$shell = New-Object -ComObject WScript.Shell
function New-AppShortcut([string]$path) {
  $sc = $shell.CreateShortcut($path)
  $sc.TargetPath = $ps
  $sc.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$launcher`""
  $sc.WorkingDirectory = $appDir
  $sc.WindowStyle = 7
  if (Test-Path -LiteralPath $ico) { $sc.IconLocation = "$ico,0" }
  $sc.Description = "Open $($script:AppTitle)"
  $sc.Save()
}
try {
  New-AppShortcut (Join-Path ([Environment]::GetFolderPath('Desktop'))  "$($script:AppTitle).lnk"); Ok 'Desktop icon'
  New-AppShortcut (Join-Path ([Environment]::GetFolderPath('Programs')) "$($script:AppTitle).lnk"); Ok 'Start menu icon'
} catch {
  Bad "Could not create the shortcut: $($_.Exception.Message)"
  Warn "You can still use 'Open Atera GitHub.bat' inside the app folder."
}

Write-Host ''
Write-Host '  Done. From now on open the app with the "Atera GitHub" icon on the desktop.' -ForegroundColor Green
Write-Host '  To close it, just close its window.'
$open = Read-Host 'Open it now? (Y/N)'
if ($open -match '^[yY]') {
  Start-Process -FilePath $ps -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-File',"`"$launcher`"")
}
exit 0
