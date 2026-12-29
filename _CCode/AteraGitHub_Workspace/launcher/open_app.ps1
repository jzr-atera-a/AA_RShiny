# ============================================================================
# ATERA GITHUB WORKSPACE - what the desktop icon runs
# ============================================================================
$ErrorActionPreference = 'Stop'
$launcherDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $launcherDir 'common.ps1')
$appDir = Get-AppDir -LauncherDir $launcherDir
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# Already running: just show the window again
if (Test-AppReady) { Open-AppWindow; exit 0 }

$rscript = Get-Rscript -LauncherDir $launcherDir
if (-not $rscript) {
  Show-Message -Icon 'Error' -Text "R was not found on this computer.`nRun CREATE_DESKTOP_SHORTCUT.bat again in:`n$appDir"
  exit 1
}

# R hidden; the folder goes through an environment variable (spaces and & are safe)
$env:APP_DIR = $appDir; $env:APP_PORT = "$($script:AppPort)"; $env:APP_STANDALONE = '1'
Start-Process -FilePath $rscript -ArgumentList ('"' + (Join-Path $appDir 'start_app.R') + '"') `
              -WorkingDirectory $appDir -WindowStyle Hidden

# "Opening... please wait" while R starts
$form = New-Object System.Windows.Forms.Form
$form.Text = $script:AppTitle
$form.Size = New-Object System.Drawing.Size(480, 200)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedDialog'
$form.ControlBox = $false; $form.TopMost = $true
$form.BackColor = [System.Drawing.Color]::FromArgb(11, 34, 57)
$ico = Join-Path $launcherDir 'atera_github.ico'
if (Test-Path -LiteralPath $ico) { $form.Icon = New-Object System.Drawing.Icon($ico) }
$label = New-Object System.Windows.Forms.Label
$label.Text = "Opening $($script:AppTitle)...`n`nPlease wait a moment."
$label.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$label.ForeColor = [System.Drawing.Color]::White; $label.Dock = 'Fill'; $label.TextAlign = 'MiddleCenter'
$form.Controls.Add($label); $form.Show(); [System.Windows.Forms.Application]::DoEvents()

$ok = $false; $limit = (Get-Date).AddSeconds(120)
while ((Get-Date) -lt $limit) {
  for ($i = 0; $i -lt 5; $i++) { Start-Sleep -Milliseconds 200; [System.Windows.Forms.Application]::DoEvents() }
  if (Test-AppReady) { $ok = $true; break }
}
$form.Close()

if ($ok) { Open-AppWindow } else {
  $log = Join-Path $appDir 'data\launcher.log'
  $tail = if (Test-Path -LiteralPath $log) { (Get-Content -LiteralPath $log -Tail 8) -join "`n" } else { '' }
  Show-Message -Icon 'Warning' -Text "The app took too long to open. Try again.`nIf it keeps happening, send this file:`n$log`n`n$tail"
}
