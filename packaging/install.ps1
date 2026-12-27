$ErrorActionPreference = 'Stop'
$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe", "$env:LOCALAPPDATA\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (!$edge) { throw 'Please install Microsoft Edge before installing Playmaker.' }
$root = Join-Path $env:LOCALAPPDATA 'Playmaker'
New-Item $root -ItemType Directory -Force | Out-Null
$zip = Join-Path $root 'install.zip'
[IO.File]::WriteAllBytes($zip,[Convert]::FromBase64String($payload))
Expand-Archive -Path $zip -DestinationPath $root -Force
Remove-Item $zip
$shell = New-Object -ComObject WScript.Shell
$url = [Uri]::new((Join-Path $root 'index.html')).AbsoluteUri
foreach ($where in 'Programs','Desktop') {
  $shortcut = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath($where)) 'Playmaker.lnk'))
  $shortcut.TargetPath = $edge
  $shortcut.Arguments = "--app=`"$url`" --user-data-dir=`"$root\Profile`" --no-first-run"
  $shortcut.IconLocation = "$root\playmaker.ico,0"
  $shortcut.Save()
}
Start-Process (Join-Path ([Environment]::GetFolderPath('Programs')) 'Playmaker.lnk')
