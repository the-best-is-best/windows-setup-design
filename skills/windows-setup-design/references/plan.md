# Implementation Plan, Verification Commands & Acceptance Matrix

Use this workflow to plan, implement, and verify a Windows installer on an approved test target. Always keep package verification separate from application business-logic testing.

## Reusable 8-Step Workflow

1. **Scope & appearance.** Confirm app archetype (desktop, CLI, enterprise MSI, MSIX, or service/database), target OS/architectures, install scope (`per-user` / `per-machine` / dual-scope), data directories, prerequisites, and maintenance modes. Pick an engine via [architecture.md](architecture.md) and a visual concept (A/B/C) via [themes.md](themes.md). Define acceptance criteria before editing code.
2. **Preflight & launch conditions.** Implement OS/arch/scope/disk/path/reboot/lock checks, authoritative prerequisite detection, and (if applicable) TCP port bind probes with TOCTOU recheck per [preflight-and-prerequisites.md](preflight-and-prerequisites.md). Report actionable errors before elevation or mutation.
3. **Package & sign.** Inventory only required binaries, resources, and licenses. Benchmark compression on identical payloads if optimizing size, generate deterministic manifests/digests, sign inner payloads (including uninstallers) before assembling and signing the outer package per [packaging.md](packaging.md).
4. **Fresh install.** Run cleanly on an authorized test VM. Handle offline/cancel/corrupt media safely for online prerequisites, run unattended without secrets on CLI/logs, register ARP/shortcuts accurately, and verify actual executable/service/endpoint readiness before marking committed.
5. **Resume, Update, Repair & Uninstall.** Persist recoverable state for matching Resume only (never recover partial state with Fresh). Reuse committed locations on Update/Repair without re-prompting. Close owned apps politely (Restart Manager or graceful drain), swap atomically, verify installed hashes, roll back on failure, and keep user data/external prerequisites intact by default on Uninstall.
6. **Verify on real Windows.** Run static checks, silent CLI installs, and the clean-VM acceptance matrix below. Test on real target OS/arch snapshots (never against live customer state or production credentials).
7. **UI, DPI & accessibility review.** Inspect 100%, 125%, 150%, and 200% scaling, **1280×720** / short work areas with taskbar, keyboard-only navigation, **Narrator / Accessibility Insights**, Windows Contrast Themes, English + RTL (when localized), pinned footer buttons, scrollable body, and real progress telemetry. Capture real screenshots of the built UI.
8. **Deliver with evidence.** Report exact source revision, artifact path, SHA-256, total distributable size, OS/VM matrix tested, passed checks, and explicit gaps/untested items.

## Concrete Windows Verification Commands (PowerShell)

Run these read-only inspection and acceptance checks against the **actual packaged artifact** and test VM snapshot:

```powershell
# 1. Static artifact integrity & Authenticode signature
Get-FileHash -Path ".\Setup.exe" -Algorithm SHA256
Get-AuthenticodeSignature -FilePath ".\Setup.exe" | Format-List Status, StatusMessage, SignerCertificate, TimeStamperCertificate
# With Windows SDK installed (strict Authenticode verification):
signtool.exe verify /pa /v ".\Setup.exe"

# 2. Silent MSI install with verbose log & explicit exit code check
$p = Start-Process -FilePath "msiexec.exe" -ArgumentList '/i','.\Setup.msi','/qn','/norestart','/l*v','.\install.log' -Wait -PassThru
Write-Host "MSI ExitCode: $($p.ExitCode)"   # Expect 0 (success) or 3010 (reboot required)

# 3. Inspect ARP (Add/Remove Programs) registration (also check WOW6432Node & HKCU for 32-bit/per-user)
Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
                 "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
                 "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
  Where-Object { $_.DisplayName -like "*Example*" } |
  Select-Object DisplayName, DisplayVersion, Publisher, InstallLocation, UninstallString, QuietUninstallString

# 4. Verify installed binary hash, data-dir ACLs, service, port, and firewall rule
Get-FileHash -Path "$env:ProgramFiles\Example\Example.exe" -Algorithm SHA256
icacls "$env:ProgramData\Example"
Get-Service -Name "ExampleService" -ErrorAction SilentlyContinue | Format-List Name, Status, StartType
sc.exe qc ExampleService
Get-NetTCPConnection -State Listen -LocalPort 8443 -ErrorAction SilentlyContinue
Get-NetFirewallRule -DisplayName "*Example*" -ErrorAction SilentlyContinue | Format-Table DisplayName, Direction, Action, Enabled, Profile
```

Additional static tools (when available):
- **MSI validation (ICE checks):** Run `msival2` or Orca ICE validation against built `.msi` files before release.
- **PE manifest inspection:** Confirm `requestedExecutionLevel` (`asInvoker` vs `requireAdministrator`) and `dpiAwareness` (`PerMonitorV2`) match the intended scope and UI behavior.
- **Clean VM / Sandbox testing:** Always revert to a clean snapshot before each Fresh/Upgrade/Rollback test run (see [Advanced Installer VM Testing](https://www.advancedinstaller.com/user-guide/tutorial-run-in-vm.html)). Windows Sandbox is useful for quick smoke tests of non-rebooting installs, though Hyper-V/VMware snapshots are required for reboot (`3010`), service, and multi-session tests.

## Minimum Clean-VM Acceptance Matrix

### Core matrix (all Windows installers)

| Case | Expected result |
| --- | --- |
| Fresh install (interactive) | Completes cleanly; ARP, Start Menu shortcut, icons, and installed hashes match; app launches |
| Fresh install (silent CLI) | Zero modal dialogs; exit `0` (or `3010` when reboot genuinely needed); verbose log clean |
| Session 0 / `SYSTEM` silent install (Intune) | Succeeds with no interactive desktop, user profile, or UI handles; detection rule matches verbatim |
| WinGet manifest & ARP alignment | `DisplayName`, `DisplayVersion`, `Publisher`, `UpgradeCode`, and `QuietUninstallString` match manifest |
| Smart App Control / WDAC signing audit | Every installed `.exe`, `.dll`, uninstaller, `.cat`, and `.ps1` carries a valid trusted signature & timestamp |
| DLL preloading / hijacking check | Placing a dummy DLL in the installer's launch folder (`Downloads`/`%TEMP%`) is never loaded |
| Standard-user launch (after per-machine install) | App runs and writes data to `%LOCALAPPDATA%` / authorized `%ProgramData%` without admin prompt |
| In-place Update (`N` → `N+1`) & repeated Update | Reuses committed locations; preserves user data/config/accounts; exact new hashes; no duplicate ARP entries |
| Repair (after deleting a managed binary) | Restores missing/corrupt binary and registrations; user data untouched |
| Forced-failure Rollback | Fails cleanly with non-zero exit code; prior version restored intact; zero data loss |
| Interrupted / pending install (Resume) | Matching Resume finishes cleanly (or holds/rolls back); never fakes completion or wipes partial evidence |
| Active app during Update / Uninstall | Graceful close/Restart Manager prompt; no silent force-kill losing unsaved work |
| Uninstall (Keep Data default) | Stops/removes only owned binaries, shortcuts, owned services/firewall rules, ARP key; preserves data and shared runtimes |
| Uninstall (Full Removal, explicit opt-in) | Removes owned app data only after confirmation; never deletes shared external runtimes/DBs |
| Negative security checks | Corrupt/truncated payload, tampered hash, wrong publisher, untrusted signer, and offline failure all abort safely before mutation |
| UI, DPI, RTL & Accessibility | Usable at 100/125/150/200% and 1280×720; Light, Dark & Contrast Themes legible; keyboard-only & Narrator pass |

### Service & database-backed add-on matrix

| Case | Expected result |
| --- | --- |
| Missing required runtime/DB | Verified HTTPS download, SHA-256 + Authenticode checked, unattended install, service healthy |
| Compatible running DB/service exists | No download; existing service/port reused safely |
| Stopped, too-old, or ambiguous DB/service | Pauses with actionable choice; no silent upgrade, overwrite, or cleanup |
| Client / endpoint-only role | No database engine installed and no server inbound firewall rule created |
| Preferred TCP port busy | Conflict reported before mutation; user picks/confirms free port; TOCTOU recheck before bind |
| App/API failure after Setup finishes | Diagnosed in owning app component; installer never resets database to hide app defects |

## Release Evidence Template

Include this concise summary in every release PR or handoff report:

```text
Source revision:       <git commit / tag>
Artifact & SHA-256:    <filename> (<total MB>; launcher <MB>, payload <MB>) — <sha256>
Signature verified:    <yes / unsigned dev build — publisher & timestamp authority>
Test environment:      <Windows version/build, arch, VM snapshot name, user privilege>
Verified (passed):     <list exact matrix rows tested and log paths>
Not tested / gaps:     <explicitly list OS versions, scenarios, or signing checks NOT executed>
```
