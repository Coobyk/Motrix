; Inno Setup script for the Motrix Blood port (Windows x64).
; Build the binaries first (in blood/: blood build ...) into a .\dist\win folder, then:
;   iscc packaging\windows\motrix.iss
#define AppName "Motrix"
#define AppVersion "0.1.0"
#define AppPublisher "Coobyk"
#define AppExe "motrix-ui.exe"

[Setup]
AppId={{6E2F4E2C-6C63-4C0B-8C28-4B9B0E5C1D77}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputBaseFilename=Motrix-{#AppVersion}-windows-x64-setup
Compression=lzma
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional icons:"
Name: "addpath"; Description: "Add Motrix to PATH"; GroupDescription: "Other:"

[Files]
Source: "..\..\dist\win\motrix-ui.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\dist\win\motrix.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\dist\win\motrix-bt.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\dist\win\aria2c.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Classes\magnet"; ValueType: string; ValueName: ""; ValueData: "URL:Magnet link"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\magnet"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\magnet\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\motrix"; ValueType: string; ValueName: ""; ValueData: "URL:Motrix link"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\motrix"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\motrix\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\{#AppExe}"" ""%1"""
Root: HKCU; Subkey: "Environment"; ValueType: expandsz; ValueName: "Path"; ValueData: "{olddata};{app}"; Check: NeedsAddPath; Tasks: addpath

[Run]
Filename: "{app}\{#AppExe}"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent

[Code]
function NeedsAddPath(Param: string): boolean;
var
  OrigPath: string;
begin
  if not RegQueryStringValue(HKEY_CURRENT_USER, 'Environment', 'Path', OrigPath) then
    Result := true
  else
    Result := Pos(';' + ExpandConstant('{app}') + ';', ';' + OrigPath + ';') = 0;
end;
