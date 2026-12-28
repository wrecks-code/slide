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
ReadyLabel1=Slide Replay records your arenas and battlegrounds and shows what decided them.
ReadyLabel2b=It starts with Windows from now on and puts its addon into World of Warcraft. You can remove it at any time in the settings of Windows, under Apps.
ConfirmUninstall=Remove %1 from this computer?%n%nYour videos (in Videos\WoW Arena or the folder you chose) and your matches (in %%LOCALAPPDATA%%\slide-replay) stay. Delete these two folders yourself if you don't want them any more.
UninstalledAll=%1 is removed. Your videos and matches are still there.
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

[UninstallDelete]
Type: filesandordirs; Name: "{app}\windows"
Type: filesandordirs; Name: "{app}\python"
Type: filesandordirs; Name: "{app}\bin"

[Code]
{ A file that somebody still holds, such as a browser or a virus scanner, can't be deleted, but it can get another name. Else the setup would
  stop halfway and leave nothing that works. The next update deletes it. }
procedure MakeWay(Folder: String);
var
  Found: TFindRec;
  Path: String;
begin
  if FindFirst(Folder + '\*', Found) then
    try
      repeat
        Path := Folder + '\' + Found.Name;
        if (Found.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then
          if not DeleteFile(Path) then
            RenameFile(Path, Path + '.' + GetDateTimeString('yyyymmddhhnnss', #0, #0) + '.old');
      until not FindNext(Found);
    finally
      FindClose(Found);
    end;
end;

{ Asks the app that is installed. If parts of it are gone it can't answer, and a match isn't on either: then it must be possible to set it up again. (3?? would find python3.dll too.) }
function Says(Asked: String): Integer;
var
  Found: TFindRec;
  Code: Integer;
begin
  Result := 0;
  if FileExists(ExpandConstant('{app}\Slide Replay.exe')) and FileExists(ExpandConstant('{app}\slide-replay')) and FindFirst(ExpandConstant('{app}\python\python31?.dll'), Found) then begin
    FindClose(Found);
    if Exec(ExpandConstant('{app}\Slide Replay.exe'), Asked, '', SW_HIDE, ewWaitUntilTerminated, Code) then
      Result := Code;
  end;
end;

{ What runs can't be replaced. A match that is being recorded is worth more than an update. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if Says('quit') <> 0 then
    Result := 'A match is being recorded or saved right now. Open this file again when it is over.'
  else begin
    MakeWay(ExpandConstant('{app}\bin'));
    MakeWay(ExpandConstant('{app}\python'));
  end;
end;

function InitializeUninstall(): Boolean;
begin
  Result := Says('busy') <> 1;
  if not Result then
    SuppressibleMsgBox('A match is being recorded or saved right now. Remove Slide Replay when it is over.', mbError, MB_OK, IDOK);
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
begin
  if Step = usUninstall then begin
    Says('remove');
    MakeWay(ExpandConstant('{app}\bin'));
  end;
end;
