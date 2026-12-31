; Inno Setup 6 script for NovelReader-R (Windows x64)
; Build on Windows with:
;   ISCC.exe /DMyAppVersion=1.3.0 /DMyOutputBaseFilename=NovelReader-R-v1.3.0-windows-x64-setup packaging\windows\installer.iss

#ifndef MyAppVersion
  #define MyAppVersion "1.3.0"
#endif

#ifndef MyOutputBaseFilename
  #define MyOutputBaseFilename "NovelReader-R-windows-x64-setup"
#endif

#define MyAppName "NovelReader-R"
#define MyAppPublisher "SlimeofEnd"
#define MyAppURL "https://github.com/SlimeofEnd/NovelReader-R"
#define MyAppExeName "novel_reader_r.exe"
#define MySourceDir "..\..\build\windows\x64\runner\Release"

[Setup]
AppId={{8F5E3F2B-6C4A-4B9E-9A1D-2D8E6F7A4C31}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}/issues
AppUpdatesURL={#MyAppURL}/releases
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
AllowNoIcons=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..\dist
OutputBaseFilename={#MyOutputBaseFilename}
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#MySourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
