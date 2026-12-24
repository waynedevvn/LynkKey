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
Name: startup; Description: "Start with Windows, for the shortcuts Ctrl+Shift+R, D and S"

[InstallDelete]
; What older versions left; files that an app still has open stay until the next update.
Type: filesandordirs; Name: "{app}\Typing"
Type: files; Name: "{app}\*.dll"
Type: files; Name: "{app}\*.json"

[Files]
Source: "{#Stage}\App\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "{#Stage}\LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
; A folder for each build, as betas share a version: an update goes in beside the one that open apps
; use, without a restart.
Source: "{#Stage}\Typing\*"; Excludes: "LynkKeyTextService.dll"; DestDir: "{app}\Typing\{#Version}.{#Build}"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#Stage}\Typing\LynkKeyTextService.dll"; DestDir: "{app}\Typing\{#Version}.{#Build}"; Flags: ignoreversion restartreplace uninsrestartdelete regserver

[Icons]
Name: "{autoprograms}\Lynk Key"; Filename: "{app}\LynkKey.exe"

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
Filename: "{app}\LynkKey.exe"; Parameters: "--at-login on"; Tasks: startup; Flags: runasoriginaluser; Check: not IsUpdate
Filename: "{app}\LynkKey.exe"; Description: "Open Lynk Key"; Flags: postinstall nowait skipifsilent runasoriginaluser
; An update is silent and opens Lynk Key again.
Filename: "{app}\LynkKey.exe"; Flags: nowait runasoriginaluser; Check: IsUpdate

[UninstallDelete]
; The folders of versions that open apps still used at an update.
Type: filesandordirs; Name: "{app}\Typing"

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

function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:UPDATE|0}') = '1';
end;

procedure CurUninstallStepChanged(Step: TUninstallStep);
var
  Code: Integer;
begin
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
