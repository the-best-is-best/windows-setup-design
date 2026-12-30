# Implementation Plan, Verification Commands & Acceptance Matrix

Use this workflow to plan, implement, and verify a Windows installer on an approved test target. Always keep **static/CI checks**, **real Windows VM installation tests**, and **application business-logic testing** distinct — never claim runtime behavior from static review alone.

## Reusable 8-Step Workflow

1. **Scope & appearance.** Confirm app archetype (desktop, CLI, enterprise MSI, MSIX, or service/database), target OS/architectures, install scope (`per-user` / `per-machine` / dual-scope), data directories, prerequisites, and maintenance modes. Preserve the existing [stack](architecture.md#start-with-the-existing-project) and chosen style. For new UI or an explicit redesign, use [themes A-N](themes.md). Define acceptance criteria before editing code.
2. **Preflight & launch conditions.** Implement OS/arch/scope/disk/path/reboot/lock checks, authoritative prerequisite detection, and (if applicable) TCP port bind probes with TOCTOU recheck per [preflight-and-prerequisites.md](preflight-and-prerequisites.md). Report actionable errors before elevation or mutation.
3. **Package & sign.** Inventory only required binaries, resources, and licenses. Benchmark compression on identical payloads if optimizing size, generate deterministic manifests/digests, sign inner payloads (including uninstallers) before assembling and signing the outer package per [packaging.md](packaging.md).
4. **Fresh install.** Run cleanly inside an **approved isolated VM**. Handle offline/cancel/corrupt media safely for online prerequisites, run unattended without secrets on CLI/logs, register ARP/shortcuts accurately, and verify actual executable/service/endpoint readiness before marking committed.
5. **Resume, Update, Repair & Uninstall.** Persist recoverable state for matching Resume only (never recover partial state with Fresh). Reuse committed locations on Update/Repair without re-prompting. Close owned apps politely (Restart Manager or graceful drain), swap atomically, verify installed hashes, roll back on failure, and keep user data/external prerequisites intact by default on Uninstall.
6. **Verify on real Windows.** Run read-only static checks first, then run mutating lifecycle tests inside clean VM snapshots (never against live customer state, production credentials, or an unapproved host machine).
7. **UI, DPI & accessibility review.** Inspect 100%, 125%, 150%, and 200% scaling, **1280×720** / short work areas with taskbar, keyboard-only navigation, **Narrator / Accessibility Insights**, Light/Dark/Windows Contrast Themes, English + RTL (when localized), pinned footer buttons, scrollable body, and real progress telemetry. Capture real screenshots of the built UI.
8. **Deliver with evidence.** Report exact source revision, artifact path, SHA-256, total distributable size, OS/VM matrix tested, passed checks, and explicit gaps/untested items.

## Verification Commands (PowerShell)

> PowerShell blocks in this repository are **syntax-checked** via AST parsing in CI — they are **not** executed in CI against a live Windows OS. Run only Section A on developer/CI hosts. Run Section B **exclusively inside an explicitly approved, snapshotted isolated VM**.

### A. Read-only inspection commands (safe on developer and CI hosts — zero OS mutation)

```powershell
# 1. Static artifact digests & Authenticode signature
Get-FileHash -Path ".\Setup.exe" -Algorithm SHA256
# Use SHA-512 when computing WiX v5/v7 Burn ExePackagePayload/@Hash:
Get-FileHash -Path ".\vc_redist.x64.exe" -Algorithm SHA512
Get-AuthenticodeSignature -FilePath ".\Setup.exe" | Format-List Status, StatusMessage, SignerCertificate, TimeStamperCertificate
# With Windows SDK installed (strict Authenticode verification):
signtool.exe verify /pa /v ".\Setup.exe"

# 2. Inspect ARP (Add/Remove Programs) registration (checks native 64-bit, WOW6432Node, and per-user HKCU)
Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
                 "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
                 "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
  Where-Object { $_.DisplayName -like "*Example*" } |
  Select-Object DisplayName, DisplayVersion, Publisher, InstallLocation, UninstallString, QuietUninstallString

# 3. Inspect installed binary hash, data-dir ACLs, service, port, and firewall rule (read-only)
Get-FileHash -Path "$env:ProgramFiles\Example\Example.exe" -Algorithm SHA256
icacls "$env:ProgramData\Example"
Get-Service -Name "ExampleService" -ErrorAction SilentlyContinue | Format-List Name, Status, StartType
sc.exe qc ExampleService
Get-NetTCPConnection -State Listen -LocalPort 8443 -ErrorAction SilentlyContinue
Get-NetFirewallRule -DisplayName "*Example*" -ErrorAction SilentlyContinue | Format-Table DisplayName, Direction, Action, Enabled, Profile
```

### B. Mutating installation & lifecycle commands (ISOLATED DISPOSABLE VM ONLY)

> **Warning:** These commands install, modify, repair, or remove software on the machine where they execute. Run them **only** inside an explicitly approved, snapshotted isolated VM (Hyper-V/VMware) or Windows Sandbox (for non-rebooting smoke tests). Never run them on a developer workstation or production server without authorization.

```powershell
# 1. Silent MSI Fresh / Upgrade install with verbose log & explicit exit code check
$install = Start-Process -FilePath "msiexec.exe" -ArgumentList '/i','.\Setup.msi','/qn','/norestart','/l*v','.\install.log' -Wait -PassThru
Write-Host "MSI Install ExitCode: $($install.ExitCode)"   # Expect 0 (success) or 3010 (reboot required)

# 2. Silent MSI Repair. /fa forces every file to be reinstalled, which is heavier than most repairs need.
#    Use the narrowest ReinstallMode that matches the test (for example p = missing files only); see
#    https://learn.microsoft.com/windows/win32/msi/reinstallmode before choosing.
$repair = Start-Process -FilePath "msiexec.exe" -ArgumentList '/fa','.\Setup.msi','/qn','/norestart','/l*v','.\repair.log' -Wait -PassThru
Write-Host "MSI Repair ExitCode: $($repair.ExitCode)"

# 3. Silent MSI Uninstall (verify Keep Data behavior separately via Section A)
$uninstall = Start-Process -FilePath "msiexec.exe" -ArgumentList '/x','.\Setup.msi','/qn','/norestart','/l*v','.\uninstall.log' -Wait -PassThru
Write-Host "MSI Uninstall ExitCode: $($uninstall.ExitCode)"
```

Additional static tools (when available):
- **MSI validation (ICE checks):** Run `msival2` or Orca ICE validation against built `.msi` files before release.
- **WiX build check (v5 or v7):** Compile `.wxs` with `wix build` against the pinned WiX version before shipping. For WiX v7+, the EULA must be accepted by the build owner (see [architecture.md](architecture.md)).
- **WinGet manifest validation:** Run `winget validate --manifest <dir>` against generated manifests.
- **PE manifest inspection:** Confirm `requestedExecutionLevel` (`asInvoker` vs `requireAdministrator`) and `dpiAwareness` (`PerMonitorV2`) match the intended scope and UI behavior.
- **Clean VM / Sandbox testing:** Restore the correct starting snapshot before each independent test run. Windows Sandbox is useful for quick smoke tests of non-rebooting installs; Use a snapshot-capable VM for reboot (`3010`), service and multi-session tests.

## Minimum Clean-VM Acceptance Matrix

### Repeatable lifecycle run

Exercise [worker fault cases](worker.md#report-outcomes-and-test) with fakes first. Use a disposable Windows VM, the actual shipped entry point and a synthetic data marker. Save the clean snapshot and a second snapshot after a successful baseline install with the marker. Restore the stated starting point before each case. Inject faults only in isolated test runs.

| Start and operation | Interruption to inject | Acceptance after recovery |
| --- | --- | --- |
| Clean / Fresh | Stop after prerequisite setup, before recording success | Reconcile actual state, avoid duplicate setup and verify required commissioning |
| Baseline / Update | Stop after file replacement, before commit | Complete one verified generation or restore the prior one. Verify the marker and launch |
| Baseline with one missing managed file / Repair | Stop during restoration | Repeat repair safely, verify hashes and a single registration, preserve the marker |
| Baseline / Keep Data uninstall | Stop after removing one owned component | Reconcile remaining owned resources, preserve the marker and shared dependencies, verify reinstall can reuse data |

For each case, first run without interruption. Repeat with the fault and record the [Installer Doctor](preflight-and-prerequisites.md#installer-doctor) result before recovery. Confirm the actual final state, UI and exit status agree. A reboot-required result stays pending until verified after reboot. A blocked recovery can pass a negative test without counting as a successful installation.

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
| Maintenance action gating (Fresh, exact current, supported prior, newer/unknown, incomplete) | Only admissible direct actions visible; forced invalid worker mode refuses before mutation with actionable stage; no downgrade or accidental Fresh |
| Windows Installed Apps / ARP maintenance | Same installed-generation UI; Repair/Uninstall options match capabilities; quoted Modify/Uninstall entry points and silent path work |
| Offline Repair (missing and corrupted known files) | Restores exact same-generation bytes from authenticated recovery media; no internet or installed-byte source; marker, account, service/config, and one registration preserved |
| Recovery media tampered/missing; hostile reparse or unexpected file | Fail closed without touching user data or executing unknown bytes; actionable failure; no broad deletion |
| Update then Repair / rollback then Repair | Retained recovery media, launcher, trusted generation and receipt correspond atomically to active generation; restore correct bytes and preserve data |
| Forced-failure Rollback | Fails cleanly with non-zero exit code; prior version restored intact; zero data loss (note: `Permanent="yes"` shared runtimes stay installed) |
| Interrupted / pending install (Resume) | Matching Resume finishes cleanly (or holds/rolls back); never fakes completion or wipes partial evidence |
| Active app during Update / Uninstall | Graceful close/Restart Manager prompt; no silent force-kill losing unsaved work |
| Uninstall (Keep Data default) | Stops/removes only owned binaries, shortcuts, owned services/firewall rules, ARP key; preserves data and shared runtimes |
| Uninstall (Full Removal, explicit opt-in) | Removes owned app data only after confirmation; never deletes shared external runtimes/DBs |
| Negative security checks | Corrupt/truncated payload, tampered hash, wrong publisher, untrusted signer, and offline failure all abort safely before mutation |
| UI, DPI, RTL & Accessibility | Usable at 100/125/150/200% and 1280×720; Light, Dark & Contrast Themes legible; keyboard-only & Narrator pass |

### Service & database-backed add-on matrix

| Case | Expected result |
| --- | --- |
| Missing required runtime/DB | Verified HTTPS download, post-copy re-verification of digest + Authenticode, unattended install, service healthy |
| Compatible running DB/service exists | No download; existing service/port reused safely |
| Stopped, too-old, or ambiguous DB/service | Pauses with actionable choice; no silent upgrade, overwrite, or cleanup |
| Client / endpoint-only role | No database engine installed and no server inbound firewall rule created |
| New local listener blocked by another owner | Conflict reported before mutation; user picks/confirms free port; TOCTOU recheck before bind |
| App/API failure after Setup finishes | Diagnosed in owning app component; installer never resets database to hide app defects |

## Release Evidence Template

Summarize each release or handoff. Use anonymous snapshot labels and reviewed relative artifact names. Keep raw machine details local. Follow the [optional feedback flow](preflight-and-prerequisites.md#optional-feedback-after-diagnosis) before sharing any generic lesson.

```text
Source revision:       <git commit / tag>
Artifact & SHA-256:    <filename> (<total MB>; launcher <MB>, payload <MB>) — <sha256>
Signature verified:    <yes / unsigned dev build — publisher & RFC 3161 timestamp authority>
Static / CI checks:    <frontmatter, link, schema, ICE, winget validate, AST results>
VM test environment:   <Windows version/build, arch, isolated VM snapshot name, user privilege>
Build coverage:        <engine, compiler version, built / failed / skipped and reason>
VM case:               <case, starting state, fault, expected vs observed, exit code, pass / fail / pending / untested>
Evidence:              <redacted Doctor record, integrity counts and benchmark row where applicable>
Not tested / gaps:     <explicitly list OS versions, scenarios, or signing checks NOT executed>
```
