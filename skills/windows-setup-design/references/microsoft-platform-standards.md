# Microsoft Platform Standards: MSI Hardening, Security, WinGet, Intune & Fluent 2

Official Microsoft Learn standards that turn a working Windows installer into an enterprise-ready, OS-compliant package. Treat these as platform baselines alongside [architecture.md](architecture.md) and [packaging.md](packaging.md).

## 1. Windows Installer (MSI) Authoring & Security Rules

### Component Rules (prevent broken repairs, patches & uninstalls)
- Assign every MSI component a **unique, stable GUID** across versions. Never reuse a GUID for unrelated resources.
- Place **one executable or DLL per component** when versioned; never mix files destined for different directories inside the same component.
- Set an explicit **KeyPath** (usually the primary versioned file or registry value) so Windows Installer repair and detection stay deterministic.
- Never rename or move a component's KeyPath between minor updates — ship a Major Upgrade (`<MajorUpgrade>`) instead. Enable `MSIENFORCEUPGRADECOMPONENTS` policy testing when shipping patches/minor updates.
- Run **ICE validation** (`msival2` or Orca) against every built `.msi` before release and resolve errors (especially `ICE03`, `ICE30`, `ICE38`, `ICE57`, `ICE64`, and `ICE69`).

### Property Boundary Hardening
- **`SecureCustomProperties`:** List every public property allowed to cross from the unprivileged UI/command-line client into the elevated Windows Installer server context (preventing unintended property injection during managed/elevated installs).
- **`MsiHiddenProperties`:** List any sensitive property names (semicolon-delimited) so verbose `/l*v` logs mask their values as `********`. **Important caveat:** debug policies can still record raw command-line arguments — **never pass passwords, tokens, or keys on the CLI** even when listed in `MsiHiddenProperties`.

### Resource ACL Hardening (`MsiLockPermissionsEx`)
- Use the **Windows Installer 5.0+** **`MsiLockPermissionsEx`** table (with `SDDLText` strings) instead of the legacy `LockPermissions` table to set least-privilege ACLs on newly created `%ProgramData%` folders, registry keys, config files, and services.
- Grant `SYSTEM` and `Administrators` full control, give virtual service accounts (`NT SERVICE\<Name>`) modify access only to their required data/log folders, and keep `Users` read-only on shared machine state.

> **Version baselines referenced in this skill:** Windows Installer **5.0+** (`MsiLockPermissionsEx`), **WiX v5 or v7** (`ExePackagePayload`, SHA-512; WiX v7 needs EULA acceptance before any build, see [architecture.md](architecture.md)), **NSIS 3.11+** (`!uninstfinalize`, `Unicode true`; the NSIS docs list newer releases, so check the current one), **Inno Setup 6.x** (`WizardStyle=modern`, `SignTool`), and **WinGet manifest schema 1.28.0** (the example version only; confirm the current schema on Microsoft Learn before release).

## 2. Windows Runtime & Supply-Chain Security Hardening

### DLL Preloading / Hijacking Prevention
Elevated installers, bootstrappers, and native custom actions launched from `Downloads` or `%TEMP%` are high-value DLL hijacking targets.
- Call **`SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32)`** early during process startup in custom bootstrappers, native custom-action hosts, and helper workers. Per Microsoft Learn it sets the default search for `LoadLibraryEx` calls that pass no search flags. It does **not** cover DLLs that the executable imports statically: for those, link with `/DEPENDENTLOADFLAG` (Visual Studio 2017+; see [/DEPENDENTLOADFLAG](https://learn.microsoft.com/en-us/cpp/build/reference/dependentloadflag)) and still keep the executable outside user-writable folders.
- Always pass **fully qualified paths** to `LoadLibraryEx` and avoid searching the current working directory or user-writable folders.
- Extract runtime payloads into a **private, admin/SYSTEM-ACL-protected staging directory** before executing or loading any companion DLL.

### Smart App Control (SAC) & App Control for Business (WDAC)
- Under [Smart App Control](https://learn.microsoft.com/en-us/windows/security/application-control/smart-app-control/smart-app-control) and [App Control for Business](https://learn.microsoft.com/en-us/windows/security/application-control/app-control-for-business/app-control-for-business), **every executed binary** is checked independently — not just the outer installer.
- Sign **all** shipped `.exe`, `.dll`, helper tools, generated **uninstallers**, `.msi`, `.cat`, and `.ps1` scripts using a Microsoft Trusted Root certificate or [Azure Artifact Signing (Trusted Signing)](https://learn.microsoft.com/azure/artifact-signing/overview) with SHA-256 + RFC 3161 timestamping.
- Avoid generating unsigned temporary scripts or binaries at runtime; strict SAC/WDAC policies block them even when launched by a signed installer.

### SmartScreen & Mark of the Web (MOTW)
- Browsers and mail clients attach the `Zone.Identifier` alternate data stream (MOTW) to downloaded installers. Per [Microsoft Defender SmartScreen](https://learn.microsoft.com/en-us/windows/security/operating-system-security/virus-and-threat-protection/microsoft-defender-smartscreen/), SmartScreen checks downloaded files against lists of reported malicious files and well-known files, and shows a caution alert for a dangerous file type that is not well-known.
- Build reputation by keeping a **consistent publisher signing identity**, valid RFC 3161 timestamps, and clean telemetry.
- **Never** programmatically strip MOTW or instruct end users to disable SmartScreen / Defender.

## 3. WinGet & Microsoft Intune Win32 Readiness

### WinGet (`installer.yaml`, Schema 1.28.0) Compatibility
Design your installer CLI and ARP registration so it works cleanly with [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/).

> **Illustrative schema 1.28.0 example — validate real manifests with `winget validate --manifest <dir>`:** Replace the illustrative 64-hex-char `InstallerSha256` placeholder with `(Get-FileHash -Algorithm SHA256 <file>).Hash` from the signed release binary.

```yaml
# yaml-language-server: $schema=https://aka.ms/winget-manifest.installer.1.28.0.schema.json
PackageIdentifier: Example.Workspace
PackageVersion: '2.4.0'
InstallerType: burn
Scope: machine
InstallerSwitches:
  Silent: /install /quiet /norestart
  SilentWithProgress: /install /passive /norestart
  Log: /log "<LOGPATH>"
UpgradeBehavior: install
AppsAndFeaturesEntries:
  - DisplayName: Workspace
    DisplayVersion: '2.4.0'
    Publisher: Example Corp
    UpgradeCode: '{12345678-1234-1234-1234-1234567890AB}'
Installers:
  - Architecture: x64
    InstallerUrl: https://downloads.example.com/workspace/2.4.0/WorkspaceSetup-2.4.0-x64.exe
    InstallerSha256: 0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF
ManifestType: installer
ManifestVersion: 1.28.0
```

Rules:
- Ensure `DisplayName`, `DisplayVersion`, and `Publisher` in the OS `Uninstall` registry key match the manifest verbatim so `winget list` and `winget upgrade` correlate reliably.
- Never hang or pop a modal dialog under `Silent` flags.

### Microsoft Intune Win32 (`.intunewin`) Readiness
When deploying through [Microsoft Intune Win32 App Management](https://learn.microsoft.com/en-us/mem/intune/apps/app-win32-app-management) (packaged via the Content Prep Tool — see [Prepare a Win32 App](https://learn.microsoft.com/en-us/mem/intune/apps/apps-win32-prepare)):

- **Session 0 / `SYSTEM` execution:** Per-machine installs run non-interactively as `NT AUTHORITY\SYSTEM` in Session 0. Do not assume a logged-in desktop, user `%APPDATA%`, interactive window handle, or browser launch exists during install/uninstall.
- **Deterministic detection rules:**
  - *MSI:* Uses `ProductCode` (and optional version check).
  - *File/Registry:* Check exact versioned EXE path or native 64-bit `Uninstall` registry value (`DisplayVersion >= target`).
  - *Custom PowerShell detection script:* Write a non-empty string to **`STDOUT`** and exit **`0`** when detected; exit non-zero (with nothing on `STDOUT`) when absent.
- **Return code contract:** Map installer exit codes cleanly (`0` = Success, `3010` / `1641` = Soft Reboot, `1618` = Retry, non-zero = Failed). Provide a documented `QuietUninstallString` so Intune can uninstall silently.

## 4. Fluent 2 & WinUI 3 Design Foundations (Windows 11)

Align modern installer UIs with Windows 11 native visual standards (see [themes.md](themes.md) for visual concepts D, E, and H):

- **Materials:**
  - **Mica:** Opaque, dynamic backdrop tinted by the desktop wallpaper for long-lived window surfaces, shifting to a neutral fallback when inactive (see [Mica Material](https://learn.microsoft.com/en-us/windows/apps/design/style/mica) and [Apply Mica in Win32](https://learn.microsoft.com/en-us/windows/apps/desktop/modernize/apply-mica)).
  - **Acrylic:** Translucent blur reserved strictly for **transient** surfaces (flyouts, menus, tooltips) — never full installer bodies.
- **Typography:** Use **`Segoe UI Variable`** (`Display` optical size for titles, `Text` for body/controls) with fallback to `Segoe UI`.
- **Geometry & components:** Use **8 px** corner radius for top-level windows and option cards, **4 px** for buttons/inputs, **`InfoBar`** for inline severity banners (Info, Success, Warning, Error), and **`ProgressBar`** for determinate (known bytes/stage) vs indeterminate progress.
- **Semantic tokens:** Bind UI colors to role tokens (`SolidBackgroundFillColorBase`, `CardBackgroundFillColorDefault`, `TextFillColorPrimary`, `TextFillColorSecondary`, `AccentFillColorDefault`, `SystemFillColorSuccess/Caution/Critical`) so **Light**, **Dark**, and **Windows Contrast Themes** switch automatically with guaranteed legibility.
