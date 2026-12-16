[Setup]
AppId=com.lxlfpeng.xlogdecoder
AppName=XlogDecoder
AppPublisher=lxlfpeng
AppPublisherURL=https://github.com/lxlfpeng/XlogDecoder
AppSupportURL=https://github.com/lxlfpeng/XlogDecoder/issues
AppVersion={#AppVersion}
VersionInfoVersion={#FileVersion}
DefaultDirName={localappdata}\Programs\XlogDecoder
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DisableProgramGroupPage=yes
WizardStyle=modern
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\XlogDecoder.exe
OutputBaseFilename=XlogDecoder-{#AppVersion}-windows-x64-setup
Compression=lzma2
SolidCompression=yes
CloseApplications=yes

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDirPath}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\XlogDecoder"; Filename: "{app}\XlogDecoder.exe"
Name: "{userdesktop}\XlogDecoder"; Filename: "{app}\XlogDecoder.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\XlogDecoder.exe"; Description: "{cm:LaunchProgram,XlogDecoder}"; Flags: nowait postinstall skipifsilent
