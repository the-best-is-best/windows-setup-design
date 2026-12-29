; STARTER ONLY. Compile with the Inno Setup Compiler (ISCC.exe) on a machine you control.
; Compile smoke test requires a preinstalled compiler. Sign the output with signtool afterwards.
; Set SignTool only after you configure a signing tool named "signtool" in the IDE or command line.

[Setup]
AppName=Example Workspace
AppVersion=2.4.0
AppPublisher=Example Corp
AppId={{PUT-YOUR-STABLE-APP-GUID-HERE}
DefaultDirName={autopf}\Example Workspace
DefaultGroupName=Example Workspace
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputBaseFilename=ExampleWorkspaceSetup-2.4.0-x64
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\Example.exe

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "payload\Example.exe"; DestDir: "{app}"; Flags: ignoreversion signonce

[Icons]
Name: "{group}\Example Workspace"; Filename: "{app}\Example.exe"

[Run]
Filename: "{app}\Example.exe"; Description: "Launch Example Workspace"; Flags: nowait postinstall skipifsilent

; Silent install (documented flags): ExampleWorkspaceSetup-2.4.0-x64.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG="install.log"
