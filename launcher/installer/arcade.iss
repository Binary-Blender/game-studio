; ArcadeSetup.exe: installs Arcade for the current user, no administrator needed.
; Built by tools\installer.ps1, which passes Version, Source and Output.
; Arcade runs this same installer silently, with /UPDATE=1, to update itself.

[Setup]
AppId={{6B0B5C3E-6B0A-4C39-9C55-0D1B1F0A7E21}
AppName=Arcade
AppVersion={#Version}
AppVerName=Arcade {#Version}
AppPublisher=Binary Blender
AppPublisherURL=https://github.com/Binary-Blender/game-studio
VersionInfoVersion={#Version}
DefaultDirName={localappdata}\BinaryBlender\Arcade
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#Output}
OutputBaseFilename=ArcadeSetup-{#Version}
UninstallDisplayIcon={app}\Arcade.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
RestartApplications=no

[Tasks]
Name: desktopicon; Description: "Put Arcade on the desktop"
Name: startup; Description: "Start Arcade when I sign in to Windows (it opens minimized)"; Flags: unchecked

[Files]
Source: "{#Source}\Arcade.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\Arcade"; Filename: "{app}\Arcade.exe"; WorkingDir: "{app}"
Name: "{userdesktop}\Arcade"; Filename: "{app}\Arcade.exe"; WorkingDir: "{app}"; Tasks: desktopicon; Check: not IsUpdate

[Registry]
; Not on an update, so turning it off in Windows' settings sticks.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "BinaryBlenderArcade"; ValueData: """{app}\Arcade.exe"" -- --minimized"; Tasks: startup; Check: not IsUpdate
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "BinaryBlenderArcade"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{app}\Arcade.exe"; Description: "Open Arcade"; Flags: nowait postinstall skipifsilent
Filename: "{app}\Arcade.exe"; Flags: nowait; Check: IsUpdate

[Code]
function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:UPDATE|0}') = '1';
end;

{ Arcade starts this and then quits; give it a moment to let go of its exe. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Exe: String;
  I: Integer;
begin
  Result := '';
  Exe := ExpandConstant('{app}\Arcade.exe');
  if not IsUpdate or not FileExists(Exe) then
    Exit;
  for I := 1 to 60 do
  begin
    { A running program can be renamed but not opened for writing. }
    if SaveStringToFile(Exe, '', True) then
      Exit;
    Sleep(250);
  end;
end;

{ The games are Arcade's, but ask: they're big, and someone may only be reinstalling. }
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Games: String;
begin
  if CurUninstallStep <> usPostUninstall then
    Exit;
  Games := ExpandConstant('{localappdata}\BinaryBlender\Library');
  if DirExists(Games) and not UninstallSilent then
    if MsgBox('Remove the installed games too?' + #13#10 + #13#10 + 'Your saves are kept either way.', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      DelTree(Games, True, True, True);
end;
