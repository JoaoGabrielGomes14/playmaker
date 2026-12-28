[Setup]
AppId=org.playmaker
AppName=Playmaker
AppVersion=2.2.2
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
ChangesAssociations=yes
WizardStyle=modern
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{group}\Playmaker"; Filename: "{app}\playmaker.exe"
Name: "{userdesktop}\Playmaker"; Filename: "{app}\playmaker.exe"
[Registry]
Root: HKA; Subkey: "Software\Classes\.playmaker"; ValueType: string; ValueData: "org.playmaker.play"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\org.playmaker.play"; ValueType: string; ValueData: "Playmaker play"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\org.playmaker.play\DefaultIcon"; ValueType: string; ValueData: "{app}\playmaker.exe,0"
Root: HKA; Subkey: "Software\Classes\org.playmaker.play\shell\open\command"; ValueType: string; ValueData: """{app}\playmaker.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.footwork"; ValueType: string; ValueData: "org.playmaker.footwork"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\org.playmaker.footwork"; ValueType: string; ValueData: "Playmaker footwork move"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\org.playmaker.footwork\DefaultIcon"; ValueType: string; ValueData: "{app}\playmaker.exe,0"
Root: HKA; Subkey: "Software\Classes\org.playmaker.footwork\shell\open\command"; ValueType: string; ValueData: """{app}\playmaker.exe"" ""%1"""
[Run]
Filename: "{app}\playmaker.exe"; Description: "Open Playmaker"; Flags: nowait postinstall skipifsilent
