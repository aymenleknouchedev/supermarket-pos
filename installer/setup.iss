; Per-user install: no administrator prompt, so an update installs with one touch.
; The install folder never changes, so a Windows start-up shortcut keeps working.
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{6F0B5E52-8C1D-4B0E-9E57-3A2D9C7F4B11}
AppName=IZI Market
AppVersion={#AppVersion}
DefaultDirName={localappdata}\Programs\SupermarketPOS
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=force
RestartApplications=no
OutputDir=..\dist
OutputBaseFilename=supermarket-pos-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\supermarket_pos.exe
SetupIconFile=..\windows\runner\resources\app_icon.ico

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

; The app was called Supermarket POS before: its old shortcuts go.
[InstallDelete]
Type: files; Name: "{userprograms}\Supermarket POS.lnk"
Type: files; Name: "{userdesktop}\Supermarket POS.lnk"

[Icons]
Name: "{userprograms}\IZI Market"; Filename: "{app}\supermarket_pos.exe"
Name: "{userdesktop}\IZI Market"; Filename: "{app}\supermarket_pos.exe"

[Run]
; No "skipifsilent": the silent update must reopen the app.
Filename: "{app}\supermarket_pos.exe"; Flags: nowait postinstall
