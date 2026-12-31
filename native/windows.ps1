# Builds Playmaker-Setup.exe on an ordinary Windows PC. Start it with Build-Windows.cmd.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$version = '3.50.4'
$sum = 'e0a7cffff696d6ecb906d4d67b1366a2b35889927f833c47aa994266693bece2'
$innoUrl = 'https://github.com/jrsoftware/issrc/releases/download/is-6_7_4/innosetup-6.7.4.exe'
$project = Split-Path $PSScriptRoot -Parent
# A short folder without spaces, away from OneDrive.
$base = "$env:SystemDrive\playmaker-build"
$source = "$base\source"
$flutter = "$base\flutter\bin\flutter.bat"
$warnings = @()

function Step($text) { Write-Host "`n== $text" -ForegroundColor Green }
function Check($what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (code $LASTEXITCODE)." } }
function Update-Path {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}
# Downloads an official installer, checks who signed it and opens it in front of you.
function Open-Installer($url, $file, $signer, $arguments) {
  $folder = "$base\download"
  New-Item -ItemType Directory -Force $folder | Out-Null
  $path = "$folder\$file"
  & curl.exe -L --fail --retry 3 -s -S -o $path $url
  Check "Downloading $file"
  $sign = Get-AuthenticodeSignature $path
  if ($sign.Status -ne 'Valid' -or $sign.SignerCertificate.Subject -notmatch $signer) { throw "$file is not signed by $signer." }
  if ($arguments) { Start-Process $path -ArgumentList $arguments -Wait } else { Start-Process $path -Wait }
}
function Find-Studio {
  $where = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  if (!(Test-Path $where)) { return $null }
  & $where -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 Microsoft.VisualStudio.Component.VC.CMake.Project -property installationPath
}
function Find-Inno {
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe", "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" |
    Where-Object { Test-Path $_ } | Select-Object -First 1
}
function Test-Link {
  $link = "$base\link-test"
  & cmd /c "mklink /D $link $base >nul 2>nul"
  $made = $LASTEXITCODE -eq 0
  if ($made) { & cmd /c "rmdir $link" }
  $made
}

try {
  if (![Environment]::Is64BitOperatingSystem) { throw 'This needs 64-bit Windows.' }
  New-Item -ItemType Directory -Force $base | Out-Null
  $free = (Get-PSDrive $env:SystemDrive.TrimEnd(':')).Free / 1GB
  if ($free -lt 6 -or ($free -lt 15 -and !(Find-Studio))) { throw "Too little free space on $env:SystemDrive. Free up about 15 GB." }

  Step '1 of 6  Tools'
  if (!(Get-Command git -ErrorAction SilentlyContinue)) {
    if (!(Get-Command winget -ErrorAction SilentlyContinue)) {
      throw "Windows needs 'App Installer' from the Microsoft Store. Install or update it, then start this again."
    }
    Write-Host 'Installing Git, which Flutter needs. Answer the questions below and say yes if Windows asks.'
    & winget install --id Git.Git --exact --source winget
    Update-Path
  }
  if (!(Get-Command git -ErrorAction SilentlyContinue)) { throw 'Git is not installed yet. Start this again.' }
  if (!(Find-Studio)) {
    Write-Host 'The Microsoft C++ build tools are free and large (about 8 GB, 10 to 30 minutes).' -ForegroundColor Yellow
    Write-Host 'Windows asks whether Visual Studio Installer may make changes: click Yes. Installing accepts Microsoft''s Build Tools license.' -ForegroundColor Yellow
    Write-Host 'A progress window follows. Nothing else needs clicking. --norestart only works with --passive or --quiet.' -ForegroundColor Yellow
    Open-Installer 'https://aka.ms/vs/17/release/vs_BuildTools.exe' 'vs_BuildTools.exe' 'O=Microsoft Corporation' @(
      '--add', 'Microsoft.VisualStudio.Workload.VCTools', '--add', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
      '--add', 'Microsoft.VisualStudio.Component.VC.CMake.Project', '--includeRecommended', '--passive', '--wait', '--norestart')
  }
  $studio = Find-Studio
  if (!$studio) { throw "The C++ tools are missing. Open 'Visual Studio Installer', choose Modify, tick 'Desktop development with C++', install, restart the PC and start this again." }
  if (!(Find-Inno)) {
    Write-Host 'Installing Inno Setup, which makes the installer. Accept its license and click Next until Finish.' -ForegroundColor Yellow
    Open-Installer $innoUrl 'innosetup.exe' 'O=Pyrsys B.V.' $null
  }
  $inno = Find-Inno
  if (!$inno) { throw 'Inno Setup 6 is missing. Start this again.' }
  while (!(Test-Link)) {
    Write-Host 'Windows must allow links. In the window that opens, turn on Developer Mode.' -ForegroundColor Yellow
    Start-Process 'ms-settings:developers'
    Read-Host 'Press Enter when it is on (it can be turned off again afterwards)' | Out-Null
  }

  Step "2 of 6  Flutter $version"
  if (!(Test-Path "$base\flutter-$version.ok")) {
    $zip = "$base\flutter.zip"
    & curl.exe -L --fail --retry 3 -o $zip "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_$version-stable.zip"
    Check 'The Flutter download'
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $sum) { throw 'The Flutter download is damaged. Start this again.' }
    if (Test-Path "$base\flutter") { Remove-Item "$base\flutter" -Recurse -Force }
    & "$env:SystemRoot\System32\tar.exe" -xf $zip -C $base
    Check 'Unpacking Flutter'
    Remove-Item $zip
    New-Item "$base\flutter-$version.ok" -ItemType File | Out-Null
  }

  Step '3 of 6  Tests'
  & robocopy $project $source /MIR /XD "$project\.git" "$project\build" "$project\dist" "$project\.dart_tool" "$source\build" "$source\dist" "$source\.dart_tool" /XF "$project\Playmaker-Setup.exe" "$project\Playmaker-Beta-Setup.exe" /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw 'Copying the project failed.' }
  Set-Location $source
  $env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
  & $flutter pub get
  Check 'Getting packages'
  & $flutter test
  if ($LASTEXITCODE -ne 0) { $warnings += 'Some automatic tests failed. Please send the text above.' }

  Step '4 of 6  Build'
  & $flutter build windows --release --split-debug-info=build/symbols
  Check 'The build'
  $release = "$source\build\windows\x64\runner\Release"
  if (!(Test-Path "$release\playmaker.exe") -or !(Test-Path "$release\data\app.so") -or !(Test-Path "$release\playmaker_video.dll")) { throw 'The build is incomplete.' }
  # The Visual C++ runtime goes next to the app, so the PC it is installed on needs nothing else.
  $redist = Get-ChildItem "$studio\VC\Redist\MSVC" -Directory | Where-Object Name -Match '^\d+(\.\d+)+$' |
    Sort-Object { [version]$_.Name } | Select-Object -Last 1
  $crt = if ($redist) { Get-ChildItem "$($redist.FullName)\x64" -Directory -Filter 'Microsoft.VC*.CRT' | Select-Object -First 1 }
  if (!$crt) { throw 'The Visual C++ runtime is missing.' }
  Copy-Item "$($crt.FullName)\*.dll" $release
  $web = Get-ChildItem $release -Recurse -File | Where-Object Name -Match '(?i)\.(html?|js|py)$|webview|electron|tauri|python'
  if ($web) { throw "Unexpected files: $web" }

  Step '5 of 6  Installer'
  $app = (Select-String -Path "$source\pubspec.yaml" -Pattern '^version:\s*([^+\s]+)').Matches[0].Groups[1].Value
  # A beta is a separate app that installs next to the normal one.
  $beta = $app -like '*-beta*'
  $name = if ($beta) { 'Playmaker Beta' } else { 'Playmaker' }
  $file = if ($beta) { 'Playmaker-Beta-Setup.exe' } else { 'Playmaker-Setup.exe' }
  $exe = if ($beta) { 'playmaker-beta.exe' } else { 'playmaker.exe' }
  $define = @("/DAppVersion=$app") + $(if ($beta) { '/DBeta' })
  & $inno /Q @define native\windows.iss
  Check 'Making the installer'
  $setup = "$project\$file"
  Copy-Item "$source\dist\$file" $setup -Force
  $desktop = [Environment]::GetFolderPath('Desktop')
  Copy-Item $setup "$desktop\$file" -Force

  Step '6 of 6  Install and open'
  $run = Start-Process $setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS' -PassThru -Wait
  if ($run.ExitCode -ne 0) { throw "Installing $name failed." }
  $open = Start-Process "$env:LOCALAPPDATA\Programs\$name\$exe" -PassThru
  Start-Sleep 6
  if ($open.HasExited) { throw "$name closed right after it started." }
  $warnings | ForEach-Object { Write-Host $_ -ForegroundColor Yellow }
  $size = '{0:N0} MB' -f ((Get-Item $setup).Length / 1MB)
  Write-Host "`nDone. $name $app is installed and open. The installer ($size) is on your Desktop:`n$desktop\$file" -ForegroundColor Green
  Write-Host "The folder $base can be deleted when you need no more builds."
} catch {
  Write-Host "`nStopped: $_" -ForegroundColor Red
  Write-Host 'Fix that and start Build-Windows.cmd again. It continues where it can.'
  exit 1
}
