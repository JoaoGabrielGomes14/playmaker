; The Windows installer. native\windows.ps1 builds the app first and passes the version.
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

; The beta is a separate app: nothing of it may touch the normal one.
#ifdef Beta
  #define Name "Playmaker Beta"
  #define Id "org.playmaker.beta"
  #define Exe "playmaker-beta.exe"
  #define Setup "Playmaker-Beta-Setup"
  #define IconFile "app_icon_beta.ico"
#else
  #define Name "Playmaker"
  #define Id "org.playmaker"
  #define Exe "playmaker.exe"
  #define Setup "Playmaker-Setup"
  #define IconFile "app_icon.ico"
#endif

[Setup]
AppId={#Id}
AppName={#Name}
AppVersion={#AppVersion}
AppVerName={#Name} {#AppVersion}
AppPublisher=Playmaker
VersionInfoVersion={#Copy(AppVersion, 1, Pos("-", AppVersion + "-") - 1)}
VersionInfoDescription={#Name} Setup
; Installs for the current user only, so no administrator password is needed.
PrivilegesRequired=lowest
DefaultDirName={autopf}\{#Name}
DisableDirPage=yes
DisableProgramGroupPage=yes
DefaultGroupName={#Name}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Windows 10 version 1809 or later, like Flutter itself.
MinVersion=10.0.17763
OutputDir=..\dist
OutputBaseFilename={#Setup}
SetupIconFile=..\windows\runner\resources\{#IconFile}
UninstallDisplayIcon={app}\{#Exe}
UninstallDisplayName={#Name}
Compression=lzma2/max
SolidCompression=yes
ChangesAssociations=yes
; An open Playmaker is closed before its files are replaced.
CloseApplications=yes
RestartApplications=no
WizardStyle=modern
ShowLanguageDialog=no
LanguageDetectionMethod=uilanguage

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "portuguese"; MessagesFile: "compiler:Languages\Portuguese.isl"
Name: "german"; MessagesFile: "compiler:Languages\German.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "chinesesimplified"; MessagesFile: "ChineseSimplified.isl"

[CustomMessages]
english.KeepWork=Also delete your saved plays, footwork moves and ball handling movements?%n%nChoose No to keep them. A later installation of Playmaker will find them again.
portuguese.KeepWork=Eliminar também as jogadas, os movimentos de pés e de domínio de bola que guardou?%n%nEscolha Não para os manter. Uma futura instalação do Playmaker volta a encontrá-los.
german.KeepWork=Auch Ihre gespeicherten Spielzüge, Schrittfolgen und Ballhandling-Bewegungen löschen?%n%nWählen Sie Nein, um sie zu behalten. Eine spätere Installation von Playmaker findet sie wieder.
russian.KeepWork=Удалить также сохранённые комбинации, движения ног и дриблинга?%n%nВыберите «Нет», чтобы сохранить их. Следующая установка Playmaker снова их найдёт.
chinesesimplified.KeepWork=同时删除您保存的战术、步法和控球动作吗？%n%n选择“否”可保留它们，以后再次安装 Playmaker 时会重新找到它们。
english.CloseFirst=Playmaker is still open. Close it and try again.
portuguese.CloseFirst=O Playmaker ainda está aberto. Feche-o e tente de novo.
german.CloseFirst=Playmaker ist noch geöffnet. Schließen Sie es und versuchen Sie es erneut.
russian.CloseFirst=Playmaker всё ещё открыт. Закройте его и повторите попытку.
chinesesimplified.CloseFirst=Playmaker 仍在运行。请关闭它后重试。

[InstallDelete]
; Leftovers of an older version, never the saved work, which lives in AppData.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "\playmaker.exe,*.pdb,*.lib,*.exp,*.ilk"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\build\windows\x64\runner\Release\playmaker.exe"; DestDir: "{app}"; DestName: "{#Exe}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#Name}"; Filename: "{app}\{#Exe}"

; Files stay with the normal app. The beta opens them with Import.
#ifndef Beta
[Registry]
Root: HKA; Subkey: "Software\Classes\.playmaker"; ValueType: string; ValueData: "org.playmaker.play"; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\.playmaker\OpenWithProgids"; ValueType: string; ValueName: "org.playmaker.play"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\org.playmaker.play"; ValueType: string; ValueData: "Playmaker play"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\org.playmaker.play\DefaultIcon"; ValueType: string; ValueData: "{app}\playmaker.exe,0"
Root: HKA; Subkey: "Software\Classes\org.playmaker.play\shell\open\command"; ValueType: string; ValueData: """{app}\playmaker.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.footwork"; ValueType: string; ValueData: "org.playmaker.footwork"; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\.footwork\OpenWithProgids"; ValueType: string; ValueName: "org.playmaker.footwork"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
Root: HKA; Subkey: "Software\Classes\org.playmaker.footwork"; ValueType: string; ValueData: "Playmaker footwork move"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\org.playmaker.footwork\DefaultIcon"; ValueType: string; ValueData: "{app}\playmaker.exe,0"
Root: HKA; Subkey: "Software\Classes\org.playmaker.footwork\shell\open\command"; ValueType: string; ValueData: """{app}\playmaker.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\Applications\playmaker.exe"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\playmaker.exe\SupportedTypes"; ValueType: string; ValueName: ".playmaker"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\Applications\playmaker.exe\SupportedTypes"; ValueType: string; ValueName: ".footwork"; ValueData: ""
#endif

[Run]
Filename: "{app}\{#Exe}"; Description: "{cm:LaunchProgram,{#Name}}"; Flags: nowait postinstall skipifsilent

[Code]
// An open Playmaker locks its files. Its work is saved on every edit, so it is
// closed like Setup closes it before an update. runner/main.cpp holds the mutex.
procedure CloseApp();
var
  Code, Tries: Integer;
begin
  if not CheckForMutexes('{#Id}.app') then Exit;
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/IM {#Exe}', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Tries := 0;
  while CheckForMutexes('{#Id}.app') and (Tries < 50) do
  begin
    Sleep(200);
    Tries := Tries + 1;
  end;
  while CheckForMutexes('{#Id}.app') do
    if SuppressibleMsgBox(CustomMessage('CloseFirst'), mbError, MB_RETRYCANCEL, IDCANCEL) = IDCANCEL then Exit;
end;

// The saved work is in %APPDATA%, under the name of the app. Removing the app asks before it goes;
// a silent uninstall keeps it.
procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Work: String;
begin
  if Step = usUninstall then CloseApp();
  if Step <> usPostUninstall then Exit;
  Work := ExpandConstant('{userappdata}\{#Name}');
  if not DirExists(Work) then Exit;
  if SuppressibleMsgBox(CustomMessage('KeepWork'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES then
    DelTree(Work, True, True, True);
end;
