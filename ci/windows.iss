; Instaluesi për Windows (Inno Setup 6)
[Setup]
AppId={{5B0B7D0A-6C3E-4B7D-9B3F-2F6D3C1E7A10}
AppName=Gjithçka nga Kina
AppVersion={#Version}
AppPublisher=Besnik Begunca
DefaultDirName={autopf}\Gjithcka nga Kina
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Gjithcka-nga-Kina-Windows
SetupIconFile=..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\gjithcka.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Files]
Source: "..\app\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autodesktop}\Gjithçka nga Kina"; Filename: "{app}\gjithcka.exe"
Name: "{autoprograms}\Gjithçka nga Kina"; Filename: "{app}\gjithcka.exe"

[Run]
Filename: "{app}\gjithcka.exe"; Description: "Hap Gjithçka nga Kina"; Flags: nowait postinstall skipifsilent
