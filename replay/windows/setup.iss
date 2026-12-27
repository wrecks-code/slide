; The installer of Slide Replay for Windows, made by tools/windows.py. It asks nothing and needs no administrator: a double click sets
; everything up and opens the window. A newer one takes the place of the older. Matches and videos lie elsewhere and stay.
[Setup]
AppId={{E00C3A80-0192-4510-8607-2B04625E069C}
AppName=Slide Replay
AppVersion={#Version}
AppPublisher=wrecks-code
AppPublisherURL=https://github.com/wrecks-code/slide
AppSupportURL=https://github.com/wrecks-code/slide/issues
VersionInfoVersion={#Numbers}
VersionInfoDescription=Installs Slide Replay
DefaultDirName={autopf}\Slide Replay
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableFinishedPage=yes
CloseApplications=no
SetupMutex=SlideReplaySetup
OutputBaseFilename=Slide-Replay-Setup
SetupIconFile=icon.ico
UninstallDisplayIcon={app}\Slide Replay.exe
UninstallDisplayName=Slide Replay
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes

[Messages]
SetupAppTitle=Slide Replay
SetupWindowTitle=Slide Replay
; There is no other version of Windows it could be told about.
WinVersionTooLowError=Slide Replay needs Windows 10, version 2004, or newer.
; Only shown when the setup is opened twice. The usual text says that Slide Replay is running, which it isn't.
SetupAppRunningError=The setup of Slide Replay is already open.%n%nFinish it there, or close it and click OK here.

[InstallDelete]
; What the older one had and this one hasn't.
Type: filesandordirs; Name: "{app}\python"
Type: filesandordirs; Name: "{app}\app"
Type: filesandordirs; Name: "{app}\addon"
Type: filesandordirs; Name: "{app}\bin"
Type: filesandordirs; Name: "{app}\windows"
Type: filesandordirs; Name: "{app}\licenses"

[Files]
Source: "{#App}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{autoprograms}\Slide Replay"; Filename: "{app}\Slide Replay.exe"; Parameters: "open"; AppUserModelID: "wrecks-code.SlideReplay"

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "Slide Replay"; ValueData: """{app}\Slide Replay.exe"""; Flags: uninsdeletevalue

[Run]
Filename: "{app}\Slide Replay.exe"; Parameters: "installed"; Flags: nowait

[UninstallRun]
Filename: "{app}\Slide Replay.exe"; Parameters: "quit"; RunOnceId: "quit"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\windows"
Type: filesandordirs; Name: "{app}\python"

[Code]
{ What runs can't be replaced. A match that is being recorded is worth more than an update. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Result := '';
  if FileExists(ExpandConstant('{app}\Slide Replay.exe')) and Exec(ExpandConstant('{app}\Slide Replay.exe'), 'quit', '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code <> 0) then
    Result := 'A match is being recorded or saved right now. Open this file again when it is over.';
end;
