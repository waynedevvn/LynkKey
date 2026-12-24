; The installer of Lynk Key for Windows, made by build.ps1:
;   ISCC /DVersion=X.Y.Z /DBuild=N /DStage=folder /DOutput=folder LynkKey.iss
#ifndef Build
  #define Build "0"
#endif
#define PictureMenu "Software\Classes\SystemFileAssociations\image\shell\LynkKey"

[Setup]
AppId={{5D0B1C52-6E5C-4C0F-9E4B-0C1D5B7E9A33}
AppName=Lynk Key
AppVersion={#Version}
; Signed together with the file, so an update knows by it which build it holds (Updates.cs).
VersionInfoVersion={#Version}
VersionInfoProductName=Lynk Key
VersionInfoProductTextVersion={#Version}.{#Build}
AppPublisherURL=https://github.com/waynedevvn/LynkKey
DefaultDirName={autopf}\Lynk Key
DisableProgramGroupPage=yes
DisableDirPage=yes
LicenseFile={#Stage}\LICENSE.txt
OutputDir={#Output}
OutputBaseFilename=LynkKey-{#Version}-windows-x64
SetupIconFile=..\App\AppIcon.ico
UninstallDisplayIcon={app}\LynkKey.exe
UninstallDisplayName=Lynk Key
; Windows 10 1809, the oldest that has .NET Framework 4.7.2, which the app runs on.
MinVersion=10.0.17763
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Every open app has the text service loaded, and none of them is to close for it.
CloseApplications=force
CloseApplicationsFilter=LynkKey.exe,LynkKeyService.dll
RestartApplications=no

[Tasks]
Name: desktop; Description: "Put an icon on the desktop"
Name: startup; Description: "Start with Windows, for the shortcuts Ctrl+Shift+R, D and S"

[InstallDelete]
; Not the folder Typing (LeaveOldFolders): Setup refuses to start while Windows waits for a restart to
; delete a file in a folder that is named here.
Type: files; Name: "{app}\*.dll"
Type: files; Name: "{app}\*.json"

[Files]
Source: "{#Stage}\App\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "{#Stage}\LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
; A new folder each time: every open app has these files loaded, and what goes in beside them needs no
; restart, be it an update, the same build again, or an installation right after an uninstallation.
Source: "{#Stage}\Typing\*"; Excludes: "LynkKeyTextService.dll"; DestDir: "{app}\Typing\{code:TypingFolder}"; Flags: ignoreversion
Source: "{#Stage}\Typing\LynkKeyTextService.dll"; DestDir: "{app}\Typing\{code:TypingFolder}"; Flags: ignoreversion regserver

[Icons]
Name: "{autoprograms}\Lynk Key"; Filename: "{app}\LynkKey.exe"
Name: "{autodesktop}\Lynk Key"; Filename: "{app}\LynkKey.exe"; Tasks: desktop

[Registry]
; The app keeps this for each user, who can change it in the settings.
Root: HKLM; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "Lynk Key"; Flags: deletevalue
; The menu of a picture in File Explorer; the app that runs takes the file.
Root: HKLM; Subkey: "{#PictureMenu}"; ValueType: string; ValueName: "MUIVerb"; ValueData: "{code:PictureMenuTitle}"; Flags: uninsdeletekey
Root: HKLM; Subkey: "{#PictureMenu}"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\LynkKey.exe"
Root: HKLM; Subkey: "{#PictureMenu}"; ValueType: string; ValueName: "MultiSelectModel"; ValueData: "Single"
Root: HKLM; Subkey: "{#PictureMenu}\command"; ValueType: string; ValueData: """{app}\LynkKey.exe"" --picture ""%1"""

[Run]
; Compiled for this PC now rather than at each start, which makes it start and open its panels faster.
Filename: "{dotnet4064}\ngen.exe"; Parameters: "install ""{app}\LynkKey.exe"" /nologo /silent"; Flags: runhidden
; An input method that is installed is wanted: into the keyboard list of who installs it.
Filename: "{app}\LynkKey.exe"; Parameters: "--turn-on"; Flags: runasoriginaluser; Check: not IsUpdate
Filename: "{app}\LynkKey.exe"; Parameters: "--at-login on"; Tasks: startup; Flags: runasoriginaluser; Check: not IsUpdate
Filename: "{app}\LynkKey.exe"; Description: "Open Lynk Key"; Flags: postinstall nowait skipifsilent runasoriginaluser
; An update is silent and opens Lynk Key again.
Filename: "{app}\LynkKey.exe"; Flags: nowait runasoriginaluser; Check: IsUpdate

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM LynkKey.exe"; Flags: runhidden; RunOnceId: Quit
Filename: "{app}\LynkKey.exe"; Parameters: "--turn-off"; RunOnceId: TurnOff
Filename: "{dotnet4064}\ngen.exe"; Parameters: "uninstall ""{app}\LynkKey.exe"" /nologo /silent"; Flags: runhidden; RunOnceId: Compiled

[Code]
{ The words of ServicesMenu.xcstrings, in the language of Windows. }
function PictureMenuTitle(Param: String): String;
begin
  if GetUILanguage and $3FF = $2A then
    Result := 'D' + #$1ECB + 'ch ' + #$1EA3 + 'nh v' + #$1EDB + 'i Lynk'
  else
    Result := 'Translate Picture with Lynk';
end;

var
  Folder: String;

function TypingFolder(Param: String): String;
begin
  if Folder = '' then
    Folder := '{#Version}.{#Build}-' + GetDateTimeString('yyyymmddhhnnss', #0, #0);
  Result := Folder;
end;

function MoveFileEx(Existing: String; New, Flags: Cardinal): Boolean;
  external 'MoveFileExW@kernel32.dll stdcall';

{ Deletes a folder. What an open app still has loaded goes when Windows starts the next time, and nobody
  is asked to restart for it. }
procedure Leave(Path: String);
var
  Found: TFindRec;
begin
  DelTree(Path, True, True, True);
  if not DirExists(Path) then
    Exit;
  if FindFirst(Path + '\*', Found) then
  try
    repeat
      if Found.Attributes and FILE_ATTRIBUTE_DIRECTORY = 0 then
        MoveFileEx(Path + '\' + Found.Name, 0, 4)
      else if (Found.Name <> '.') and (Found.Name <> '..') then
        Leave(Path + '\' + Found.Name);
    until not FindNext(Found);
  finally
    FindClose(Found);
  end;
  MoveFileEx(Path, 0, 4);
end;

{ Those of the versions before. }
procedure LeaveOldFolders;
var
  Found: TFindRec;
  Typing: String;
begin
  Typing := ExpandConstant('{app}\Typing');
  if not FindFirst(Typing + '\*', Found) then
    Exit;
  try
    repeat
      if (Found.Name <> '.') and (Found.Name <> '..') and (Found.Name <> TypingFolder('')) then
        Leave(Typing + '\' + Found.Name);
    until not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

procedure CurStepChanged(Step: TSetupStep);
begin
  if Step = ssPostInstall then
    LeaveOldFolders;
end;

function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:UPDATE|0}') = '1';
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Code: Integer;
begin
  if Step = usPostUninstall then
  begin
    Leave(ExpandConstant('{app}\Typing'));
    if not RemoveDir(ExpandConstant('{app}')) then
      MoveFileEx(ExpandConstant('{app}'), 0, 4);
  end;
  if (Step <> usUninstall) or UninstallSilent then
    Exit;
  if MsgBox('Also delete the Lynk Key settings of ' + GetUserNameString + ' and the key of the AI service?',
    mbConfirmation, MB_YESNO or MB_DEFBUTTON2) <> IDYES then
    Exit;
  if not Exec(ExpandConstant('{app}\LynkKey.exe'), '--forget', '', SW_HIDE, ewWaitUntilTerminated, Code)
    or (Code <> 0) then
    MsgBox('Some settings could not be deleted. They are in the folder "Lynk Key" of your local app data.',
      mbError, MB_OK);
end;
