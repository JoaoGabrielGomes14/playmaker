[Setup]
AppId=org.playmaker
AppName=Playmaker
AppVersion=2.0.0
DefaultDirName={localappdata}\Programs\Playmaker
DefaultGroupName=Playmaker
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=Playmaker-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\playmaker.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\Playmaker"; Filename: "{app}\playmaker.exe"
Name: "{userdesktop}\Playmaker"; Filename: "{app}\playmaker.exe"
[Run]
Filename: "{app}\playmaker.exe"; Description: "Open Playmaker"; Flags: nowait postinstall skipifsilent
