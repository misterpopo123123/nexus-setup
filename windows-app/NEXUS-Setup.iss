#define AppName "NEXUS"
#define AppVersion "1.0.0"
#define AppPublisher "NEXUS"
#define PublishDir AddBackslash(SourcePath) + "bin\Release\net10.0-windows\win-x64\publish"
#define OutputDir AddBackslash(SourcePath) + "dist"

[Setup]
AppId={{A3B05E6D-9069-4BE4-968C-A8604E96C83E}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
DefaultDirName={localappdata}\Programs\NEXUS
DefaultGroupName=NEXUS
UninstallDisplayIcon={app}\NEXUS.Windows.exe
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=lowest
OutputDir={#OutputDir}
OutputBaseFilename=NEXUS-Setup-unsigned
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Files]
Source: "{#PublishDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\NEXUS"; Filename: "{app}\NEXUS.Windows.exe"

[Run]
Filename: "{app}\NEXUS.Windows.exe"; Description: "Launch NEXUS"; Flags: postinstall nowait skipifsilent
