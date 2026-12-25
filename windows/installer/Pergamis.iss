#define MyAppName "Pergamis"
#ifndef MyAppVersion
#define MyAppVersion "2.3.13"
#endif
#define MyAppPublisher "Pergamis"

[Setup]
AppId=io.github.redaamani.pergamis
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}

DefaultDirName={autopf}\Pergamis
DefaultGroupName=Pergamis

PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
UsePreviousPrivileges=no

ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64

DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\Pergamis.exe

SetupIconFile=..\runner\resources\app_icon.ico
OutputBaseFilename=Pergamis-Setup
Compression=lzma2
SolidCompression=yes
DisableWelcomePage=no
WizardStyle=modern
WizardImageFile=wizard-image.png
WizardSmallImageFile=wizard-small-image.png

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "german"; MessagesFile: "compiler:Languages\German.isl"
Name: "italian"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "portuguese"; MessagesFile: "compiler:Languages\Portuguese.isl"
Name: "portuguesebrazil"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "japanese"; MessagesFile: "compiler:Languages\Japanese.isl"
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; \
    Description: "{cm:CreateDesktopIcon}"; \
    GroupDescription: "{cm:AdditionalIcons}"; \
    Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; \
    DestDir: "{app}"; \
    Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Pergamis"; \
    Filename: "{app}\Pergamis.exe"

Name: "{autodesktop}\Pergamis"; \
    Filename: "{app}\Pergamis.exe"; \
    Tasks: desktopicon

[Run]
Filename: "{app}\Pergamis.exe"; \
    Description: "{cm:LaunchProgram,{#MyAppName}}"; \
    Flags: nowait postinstall skipifsilent
