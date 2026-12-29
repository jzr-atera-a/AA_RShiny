# ============================================================================
# ATERA GITHUB WORKSPACE - shared functions for the Windows launcher
# (Windows PowerShell 5.1, plain ASCII on purpose)
# ============================================================================

$script:AppPort  = 7731
$script:AppUrl   = "http://127.0.0.1:$($script:AppPort)/"
$script:AppTitle = 'Atera GitHub'                 # must equal the <title> of the app (APP_TITLE in app.R)
$script:Packages = @('shiny','bslib','processx','jsonlite','httr','shinyFiles','fs','gargle')

function Get-AppDir { param([string]$LauncherDir) Split-Path -Parent $LauncherDir }

# Every R installation (registry + Program Files + per-user), newest first
function Get-RscriptCandidates {
  $list = New-Object System.Collections.Generic.List[string]
  foreach ($key in 'HKLM:\SOFTWARE\R-core\R','HKCU:\SOFTWARE\R-core\R','HKLM:\SOFTWARE\WOW6432Node\R-core\R') {
    try {
      $ip = (Get-ItemProperty -Path $key -ErrorAction Stop).InstallPath
      if ($ip) {
        $exe = Join-Path $ip 'bin\Rscript.exe'
        if ((Test-Path -LiteralPath $exe) -and -not $list.Contains($exe)) { $list.Add($exe) }
      }
    } catch { }
  }
  $dirs = @()
  foreach ($b in @("$env:ProgramFiles\R", "$env:LOCALAPPDATA\Programs\R", "${env:ProgramFiles(x86)}\R")) {
    if ($b -and (Test-Path -LiteralPath $b)) {
      $dirs += Get-ChildItem -LiteralPath $b -Directory -Filter 'R-*' -ErrorAction SilentlyContinue
    }
  }
  $dirs | Sort-Object -Descending -Property @{ Expression = {
      try { [version](($_.Name -replace '^R-','') -replace '[^0-9.]','') } catch { [version]'0.0' } } } |
    ForEach-Object {
      $exe = Join-Path $_.FullName 'bin\Rscript.exe'
      if ((Test-Path -LiteralPath $exe) -and -not $list.Contains($exe)) { $list.Add($exe) }
    }
  return $list
}

# The R saved by the installer (r_path.txt) first; otherwise the newest one found
function Get-Rscript {
  param([string]$LauncherDir)
  $saved = Join-Path $LauncherDir 'r_path.txt'
  if (Test-Path -LiteralPath $saved) {
    $p = (Get-Content -LiteralPath $saved -Raw).Trim()
    if ($p -and (Test-Path -LiteralPath $p)) { return $p }
  }
  $c = Get-RscriptCandidates
  if ($c.Count -gt 0) { return $c[0] }
  return $null
}

# Packages missing from an R (empty list = has everything)
function Get-MissingPackages {
  param([string]$Rscript, [string[]]$List = $script:Packages)
  $vec = "c('" + ($List -join "','") + "')"
  $expr = "p <- $vec; f <- p[!vapply(p, requireNamespace, logical(1), quietly = TRUE)]; cat('MISSING:', paste(f, collapse = ','))"
  $line = (& $Rscript -e $expr 2>$null | Where-Object { $_ -like 'MISSING:*' } | Select-Object -Last 1)
  if (-not $line) { return @('(could not check)') }
  $rest = ($line -replace '^MISSING:\s*','').Trim()
  if (-not $rest) { return @() }
  return $rest.Split(',')
}

# Git for Windows (the app uses its git.exe and its own ssh.exe)
function Get-GitExe {
  $c = @()
  try { $c += (Get-Command git.exe -ErrorAction Stop).Source } catch { }
  $c += "$env:ProgramFiles\Git\cmd\git.exe", "$env:LOCALAPPDATA\Programs\Git\cmd\git.exe"
  return ($c | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1)
}

# Is THIS app ready on the port? (200 and the page has our title)
function Test-AppReady {
  try {
    $r = Invoke-WebRequest -Uri $script:AppUrl -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
    return ($r.StatusCode -eq 200 -and $r.Content -match [regex]::Escape("<title>$($script:AppTitle)</title>"))
  } catch { return $false }
}

# Own window: Edge or Chrome in app mode; otherwise the default browser
function Open-AppWindow {
  $edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
            "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
          Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
  $chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
              "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
              "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe") |
            Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
  $b = if ($edge) { $edge } elseif ($chrome) { $chrome } else { $null }
  if ($b) { Start-Process -FilePath $b -ArgumentList @("--app=$($script:AppUrl)", '--window-size=1300,900') }
  else { Start-Process $script:AppUrl }
}

function Show-Message {
  param([string]$Text, [string]$Title = $script:AppTitle, [string]$Icon = 'Information')
  Add-Type -AssemblyName System.Windows.Forms
  [void][System.Windows.Forms.MessageBox]::Show($Text, $Title, 'OK', $Icon)
}
