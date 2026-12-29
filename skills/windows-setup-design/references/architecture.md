# Architecture, Engine Selection & Platform Contracts

Choose the simplest packaging format that satisfies the product's deployment, privilege, service, and update requirements. Preserve an already-working installer engine unless a documented requirement cannot be met by it.

## Start with the existing project

Trace the shipped entry point, build command, UI toolkit, package identity, privileged operations and upgrade path. Record the smallest change that meets the requirement and one regression test for the existing maintenance path.

| Request | First choice | Reason to reconsider |
| --- | --- | --- |
| Refresh a working wizard | Keep its toolkit and engine. Change views and bind them to actual worker stages. | Demonstrated accessibility or deployment limitation |
| Add a prerequisite to an existing package | Use the current chain or native worker and preserve package identity. | Engine cannot express required detection, reboot or recovery behavior |
| Build a new installer | Apply the matrix below. Prefer built-in engine actions and existing language bindings to OS APIs. | Choose a custom worker only for requirements the engine cannot cover |

Keep choices and progress in the UI. The [worker](worker.md) validates scope, paths and payloads independently, owns mutations and checkpoints, and returns stage, result code and next action to both interactive and silent callers. Use the engine's existing privilege boundary where possible. Compare alternatives with the [same verified payload](packaging.md).

## Engine & Package Format Decision Matrix

| Format / Engine | Best for | Native strengths | Key pitfalls & constraints |
| --- | --- | --- | --- |
| **MSI** (WiX v5/v7 or Advanced Installer) | Enterprise deployments (Intune, GPO, MECM), managed Windows fleets, clean repair/modify | Declarative database, built-in transactional rollback, Restart Manager integration, transforms (`.mst`), standard `/qn` & `/l*v` logging, ARP Repair/Modify/Uninstall | Weak for chaining external EXE prerequisites without a bootstrapper; UI styling is limited unless using Enhanced/Embedded UI or a Burn host |
| **EXE Bootstrapper + MSI** (WiX Burn or Advanced Installer Single EXE) | Products needing prerequisites, dual-scope prompts, custom/modern wizard UX, or single-file distribution | Chains `ExePackage` + `MsiPackage`, outer compression, prerequisite detection (`DetectCondition`), modern/WinUI/custom BA UI, per-machine + per-user orchestration | Must sign **inner** MSI/EXEs and **outer** EXE separately; avoid mismatched EXE/MSI signatures; Burn bundles still need careful `Permanent` flags on shared runtimes |
| **Scripted EXE** (NSIS v3.08+ or Inno Setup) | Lightweight consumer desktop apps, CLI/developer tools, single-file web downloads | Compact runtime overhead, strong solid LZMA/LZMA2 compression, fast scripting, full UI flexibility (`MUI2`/`nsDialogs` or Inno `WizardStyle=modern`) | **No full transactional rollback** — NSIS has none; Inno Setup rolls back changes made before the uninstaller is finalized, but per the [Installation Order](https://jrsoftware.org/ishelp/topic_installorder.htm) page any later error (e.g. in `[Run]`) does not roll back what was installed. Script backup/restore explicitly; must sign generated uninstaller (NSIS `!uninstfinalize`, Inno `SignTool`); set `Unicode true` (NSIS); watch silent flag case-sensitivity |
| **MSIX (+ `.appinstaller`)** | Modern desktop apps, Store or controlled sideloading, containerized install/uninstall | Clean registry/file virtualization, AppxBlockMap differential updates, crisp uninstall with no residue, OS-enforced package integrity | **Mandatory** trusted Authenticode signing; not suited for traditional SCM Windows services or kernel drivers; direct `ms-appinstaller:` URI launching is disabled by default on Windows—require local `.appinstaller` download or enterprise policy |
| **Custom Native Bootstrapper / Worker** (e.g., Rust/C++/C# + Slint/WinUI) | Bespoke multi-role preflight, complex service/DB orchestration, custom branded UX with zero third-party wizard | Full control over branding, RTL, accessibility, real-time diagnostics, and custom manifest/journal protocol | Highest maintenance and security burden; must implement every invariant in [packaging.md](packaging.md) (bounded extraction, path validation, ACL-locked staging, durable journal, rollback, retry cleanup, signing) |

### Decision criteria

1. **Need Intune/GPO/SCCM transforms, enterprise reporting, or built-in rollback?** Prefer **MSI** (wrapped in **Burn** or Advanced Installer EXE if chaining prerequisites).
2. **Need a small single-file consumer desktop/CLI installer with minimal dependencies?** Prefer **Inno Setup** or **NSIS v3.08+** (properly signed and with explicit Unicode + elevation directives).
3. **Packaged desktop app with no SCM services/drivers and Store/sideload distribution?** Evaluate **MSIX** first; verify third-party file/registry expectations inside the container before committing.
4. **Already have a working installer in another engine?** Keep it and apply the preflight, signing, theme, updater, and acceptance practices here rather than rewriting the engine.

## Install Scope & Directory Layout

Choose install scope explicitly and never mix per-user and per-machine state silently.

| Scope | Binary install path | Mutable app data | ARP `Uninstall` hive | Elevation |
| --- | --- | --- | --- | --- |
| **Per-user** | `%LOCALAPPDATA%\Programs\<App>` | `%LOCALAPPDATA%\<Vendor>\<App>` (roaming configs in `%APPDATA%` only if appropriate) | `HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\<Id>` | None (`asInvoker` / `PrivilegesRequired=lowest` / `RequestExecutionLevel user`) |
| **Per-machine** | `%ProgramFiles%\<App>` (or `%ProgramFiles(x86)%` for 32-bit x86) | `%ProgramData%\<Vendor>\<App>` with explicit least-privilege ACLs | `HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\<Id>` (32-bit on x64 under `WOW6432Node`) | Admin / UAC (`requireAdministrator` / `ALLUSERS=1`) |
| **Dual-scope** (single package) | User chooses at runtime (per-machine if admin, per-user otherwise) | Follows selected scope | Follows selected scope | Elevate only when per-machine is chosen (`ALLUSERS=2` + `MSIINSTALLPERUSER=1` for per-user in MSI) |

Rules:
- **Never store writable configuration, logs, caches, SQLite files, or databases inside `%ProgramFiles%`.** Standard users cannot write there, and upgrades overwrite binaries.
- **Mind architecture redirection.** On 64-bit Windows (x64/ARM64), 32-bit installers write to `%ProgramFiles(x86)%` and `HKLM\Software\WOW6432Node`. Query the native registry view explicitly when detecting 64-bit runtimes or services.
- **Lock down `%ProgramData%` ACLs.** Grant `SYSTEM` and `Administrators` full control, the service virtual account modify access only where needed, and `Users` read-only unless standard users must legitimately write shared state (prefer per-user `%LOCALAPPDATA%` for user-writable data).

## Product Identity, Versioning & ARP Registration

- **Stable upgrade identity:** Keep MSI `UpgradeCode` (or custom immutable `product_id`) constant across all releases of the same product family. Generate a new `ProductCode` for each MSI major upgrade. Never change identity when renaming UI branding.
- **Upgrade policy:** Use `<MajorUpgrade>` (WiX) or equivalent Upgrades rules to cleanly replace older versions, block unintended downgrades (`DowngradeErrorMessage`), and decide `AllowSameVersionUpgrades` deliberately (avoid shipping identical version strings with different binaries in production).
- **Add/Remove Programs (`Uninstall`) contract:** Populate `DisplayName`, `DisplayVersion`, `Publisher`, `DisplayIcon`, `UninstallString`, `QuietUninstallString` (for silent enterprise removal), `ModifyPath` (when Modify/Repair is supported), `InstallLocation`, `EstimatedSize` (KB, DWORD), and `NoModify`/`NoRepair` accurately so Settings/Apps reflects real capabilities.

For MSI Component Rules, `SecureCustomProperties`, `MsiHiddenProperties`, `MsiLockPermissionsEx`, WinGet manifests, Intune `.intunewin` detection, and Smart App Control/WDAC compliance, see [microsoft-platform-standards.md](microsoft-platform-standards.md).

## Unattended / Silent CLI & Exit Codes

Enterprise deployment and automated acceptance testing require deterministic non-interactive execution with **zero modal dialogs**.

| Engine | Silent install command | Log flag | Key caution |
| --- | --- | --- | --- |
| **MSI** | `msiexec /i setup.msi /qn /norestart` | `/l*v install.log` | Always test with `/qn` (no UI) and `/qb-!` (basic progress, no cancel/modals) if exposed |
| **WiX Burn** | `setup.exe /install /quiet /norestart` | `/log install.log` | Supports `/repair`, `/uninstall`, `/layout` (offline cache); pass MSI properties via documented Burn variables |
| **NSIS** | `setup.exe /S /D=C:\Path\App` | Custom file logging | `/S` is **case-sensitive**; `/D=` must be the **last** argument and **unquoted** even with spaces |
| **Inno Setup** | `setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART` | `/LOG="install.log"` | Per the [Setup Command-Line Parameters](https://jrsoftware.org/ishelp/topic_setupcmdline.htm) page: `/SUPPRESSMSGBOXES` only has an effect with `/SILENT` or `/VERYSILENT`; `/SP-` skips the startup prompt; `/DIR="C:\Path\App"` sets the target folder |
| **Custom EXE** | Document exact fixed flags (e.g., `--silent --mode update`) | `--log <path>` | Reject unknown flags cleanly with non-zero exit code; never show UI or hang on stdin in silent mode |

Standard Windows Installer / installer exit codes to align with:

| Code | Meaning | Caller action |
| --- | --- | --- |
| `0` | Success | Complete |
| `3010` | Success; **reboot required** (`ERROR_SUCCESS_REBOOT_REQUIRED`) | Prompt/schedule reboot; do **not** treat as failure |
| `1641` | Success; reboot initiated (`ERROR_SUCCESS_REBOOT_INITIATED`) | Wait for reboot (avoid forcing unrequested reboots with `/norestart`) |
| `1602` | User canceled (`ERROR_INSTALL_USEREXIT`) | Clean stop; confirm rollback/clean state |
| `1603` | Fatal installation error (`ERROR_INSTALL_FAILURE`) | Inspect verbose log; do not mask as success |
| `1618` | Another installation in progress (`ERROR_INSTALL_ALREADY_RUNNING`) | Retry after backoff; never force-kill the active installer |

## Official Documentation Map

Use these official docs as reference patterns — do **not** copy proprietary code/assets or assume a commercial license without confirming edition and terms.

- **Advanced Installer User Guide:** [Table of Contents](https://docs.advancedinstaller.com/index.html)
  - [UI Themes](https://docs.advancedinstaller.com/ui-themes.html) · [Theme Gallery](https://www.advancedinstaller.com/themes.html) · [Enhanced UI & WinUI](https://docs.advancedinstaller.com/enhanced-ui.html)
  - [Prerequisites](https://www.advancedinstaller.com/user-guide/prerequisites.html) · [Conditions](https://www.advancedinstaller.com/user-guide/prerequisite-conditions.html) · [Installation](https://www.advancedinstaller.com/user-guide/prerequisite-installation.html)
  - [Launch Conditions](https://www.advancedinstaller.com/user-guide/launch-conditions.html) · [System](https://www.advancedinstaller.com/user-guide/system-launch-conditions.html) · [Software](https://www.advancedinstaller.com/user-guide/software-launch-conditions.html)
  - [Digital Signature](https://www.advancedinstaller.com/user-guide/digital-signature.html) · [Custom Actions](https://www.advancedinstaller.com/user-guide/custom-actions.html) · [Upgrades](https://www.advancedinstaller.com/user-guide/upgrades.html) · [Builds](https://www.advancedinstaller.com/user-guide/builds.html) · [Services](https://www.advancedinstaller.com/user-guide/services.html)
  - [Updater](https://docs.advancedinstaller.com/updater.html) · [Updates Configuration](https://docs.advancedinstaller.com/updates-configuration.html) · [Update Installer](https://docs.advancedinstaller.com/update-installer.html) · [Updater Page](https://docs.advancedinstaller.com/updater-page.html)
  - [Testing in Virtual Machines](https://www.advancedinstaller.com/user-guide/tutorial-run-in-vm.html)
- **WiX Toolset (v5/v7):** [Burn Bundle Element](https://docs.firegiant.com/wix/reference/elements/bundle/) · [MajorUpgrade Element](https://docs.firegiant.com/wix/reference/elements/majorupgrade/) · [WiX v7 release notes](https://docs.firegiant.com/wix/whatsnew/releasenotes/) · [Open Source Maintenance Fee and EULA](https://docs.firegiant.com/wix/osmf/)
  - **WiX v7 licensing:** v7 (7.0.0 released 6-Apr-2026; 7.0.1 released 26-Oct-2026 per the release notes) requires EULA acceptance before building, even for organisations covered by the fee. Set `<AcceptEula>wix7</AcceptEula>` in the `.wixproj` only after the build owner has read the EULA and checked whether the maintenance fee applies. An agent must not accept it on the user's behalf.
- **NSIS:** [NSIS Documentation & Manual](https://nsis.sourceforge.io/Docs/) (check `Unicode true`, `RequestExecutionLevel`, `SetCompressor /SOLID lzma`, `!uninstfinalize`)
- **Inno Setup:** [Inno Setup Help](https://jrsoftware.org/ishelp/) (check `PrivilegesRequired`, `SolidCompression`, `SignTool`, `WizardStyle=modern`)
- **Microsoft Learn:**
  - [Windows Installer Rollback](https://learn.microsoft.com/windows/win32/msi/rollback-installation)
  - [Restart Manager](https://learn.microsoft.com/windows/win32/rstmgr/restart-manager-portal)
  - [High DPI Desktop Development (`PerMonitorV2`)](https://learn.microsoft.com/windows/win32/hidpi/high-dpi-desktop-application-development-on-windows) · [Setting Default DPI Awareness](https://learn.microsoft.com/windows/win32/hidpi/setting-the-default-dpi-awareness-for-a-process)
  - [Azure Artifact Signing (Trusted Signing)](https://learn.microsoft.com/azure/artifact-signing/overview)
  - [Smart App Control](https://learn.microsoft.com/en-us/windows/security/application-control/smart-app-control/smart-app-control) · [App Control for Business](https://learn.microsoft.com/en-us/windows/security/application-control/app-control-for-business/app-control-for-business)
  - [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/) · [Intune Win32 App Management](https://learn.microsoft.com/en-us/mem/intune/apps/app-win32-app-management) · [Prepare a Win32 App](https://learn.microsoft.com/en-us/mem/intune/apps/apps-win32-prepare)
  - [Mica Material](https://learn.microsoft.com/en-us/windows/apps/design/style/mica) · [Apply Mica in Win32](https://learn.microsoft.com/en-us/windows/apps/desktop/modernize/apply-mica)
  - [MSIX App Installer](https://learn.microsoft.com/windows/msix/package/install-update-app-installer)
