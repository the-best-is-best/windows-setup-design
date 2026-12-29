; STARTER ONLY. Build with makensis on a machine you control (NSIS 3.11 or newer; check the current release).
; Compile smoke test requires a preinstalled compiler. Sign the uninstaller and the setup EXE after building.

Unicode true
SetCompressor /SOLID lzma
RequestExecutionLevel user
Name "Example Workspace"
OutFile "ExampleWorkspaceSetup-2.4.0-x64.exe"
InstallDir "$LOCALAPPDATA\Programs\Example Workspace"
ShowInstDetails show

Section "Install"
  SetOutPath "$INSTDIR"
  File "payload\Example.exe"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Example Workspace.lnk" "$INSTDIR\Example.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ExampleWorkspace" "DisplayName" "Example Workspace"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ExampleWorkspace" "DisplayVersion" "2.4.0"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ExampleWorkspace" "Publisher" "Example Corp"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ExampleWorkspace" "UninstallString" "$\"$INSTDIR\Uninstall.exe$\""
SectionEnd

Section "Uninstall"
  Delete "$INSTDIR\Example.exe"
  Delete "$INSTDIR\Uninstall.exe"
  Delete "$SMPROGRAMS\Example Workspace.lnk"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\ExampleWorkspace"
SectionEnd
