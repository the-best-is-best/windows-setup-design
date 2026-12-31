# Packaging, Compression, Signing, Transactions & Lifecycle

Build reproducible, tamper-evident packages with safe transactional execution across MSI, Burn/EXE, scripted EXE, and custom native bootstrappers.

## 1. Size & Compression Benchmarking Protocol

Always report **total distributable size** separately from a thin launcher/stub size (e.g., `Setup.exe (launcher: 4 MB, payload: 58 MB, total: 62 MB; optional online prerequisite: 25 MB)`).

When optimizing package size, benchmark promising codecs on the **exact same verified payload** rather than guessing from algorithm names:

| Codec / Mode | Typical use | Tradeoff |
| --- | --- | --- |
| **CAB (`MSZIP` / `LZX`)** | Native MSI media (single or multi-volume CAB) | Native Windows Installer support; `LZX` compresses smaller than `MSZIP` with slightly slower extraction |
| **LZMA / LZMA2 (solid)** | Single-file EXE packages, NSIS `SetCompressor /SOLID lzma`, Inno `lzma2/ultra64` | Can reduce download size for similar binaries, with **slower random access & higher extraction RAM** |
| **Zstd (streaming tar)** | Custom native single-file bootstrappers | Very fast extraction with strong ratio and low bounded streaming memory |
| **ZIP (Deflate)** | Universal archival / quick dev builds | Fast, widely supported, usually larger output on large executable payloads |

Measure and record for each candidate:
1. Final EXE/MSI file size (bytes)
2. Cold extraction/install duration (seconds) on target baseline hardware/VM
3. Peak RAM usage during extraction (MB) — avoid loading entire archives into memory

Restore the same VM snapshot between trials. Time from confirmed Install to verified readiness and finalization. Separate download, extraction, worker and readiness time from user input or reboot waits. Compare installed immutable files with the signed payload inventory by relative name, length and SHA-256. Reject missing, unexpected or changed files in managed binary directories. Track mutable data separately.

| Build / trial | Distributed bytes / online bytes | Install seconds / slowest stage | Peak MB | Managed files matched / expected | Unexpected files |
| --- | --- | --- | --- | --- | --- |
| Baseline or candidate | ... | ... | ... | ... | ... |

## 2. Authenticode Code Signing Pipeline

Unsigned binaries are more likely to trigger Windows SmartScreen warnings (SmartScreen checks downloaded files against lists of reported and well-known files, see [Microsoft Defender SmartScreen](https://learn.microsoft.com/en-us/windows/security/operating-system-security/virus-and-threat-protection/microsoft-defender-smartscreen/)) and break MSIX entirely (MSIX **requires** a trusted signature). Follow **inner-before-outer** signing order so nested digests remain valid:

1. **Sign inner payloads first:** Application EXEs, DLLs, helper workers, generated **uninstallers** (NSIS v3.08+ `!uninstfinalize`, Inno Setup `SignTool` directive), and any inner `.msi` packages.
2. **Assemble outer package:** Embed signed payloads into the MSI, WiX Burn bundle, NSIS/Inno EXE, or custom bootstrapper.
3. **Sign the final outer package:** Sign the final `.exe`, `.msi`, or `.msix` last. Avoid EXE/MSI signature mismatches (e.g., rebuilding an inner MSI after signing the outer bundle).
4. **Use SHA-256 + RFC 3161 timestamping:** Always include a timestamp server (`/tr <timestamp-url> /td sha256 /fd sha256`) so signatures remain valid after certificate expiration.
5. **Protect signing keys:** Use [Azure Artifact Signing (Trusted Signing)](https://learn.microsoft.com/azure/artifact-signing/overview), Azure Key Vault, or hardware/HSM-backed EV/OV certificates in CI. **Never** commit `.pfx` files or signing passwords to source control.
6. **Verify every shipped artifact:**
   - `signtool verify /pa /v <file>` (or PowerShell `Get-AuthenticodeSignature <file>`)
   - Sign **every** executed binary, `.dll`, uninstaller, `.cat`, and `.ps1` script — strict **Smart App Control** and **App Control for Business (WDAC)** policies block unsigned side-loaded or generated binaries even inside a signed installer (see [microsoft-platform-standards.md](microsoft-platform-standards.md)).
   - For native runtime verifiers calling `WinVerifyTrust`, validate the **full Trusted Root chain**, revocation policy (`WTD_REVOCATION_CHECK_CHAIN`, with explicit policy for air-gapped networks), RFC 3161 timestamp, and **expected Publisher Subject (`CN`/`O`)** — avoid pinning fragile leaf certificate thumbprints (short-lived cloud signing certs such as Azure Artifact Signing's 3-day certs and renewals rotate leaf thumbprints). Be aware of strict Authenticode padding enforcement (`EnableCertPaddingCheck` / CVE-2013-3900 hardening).

> An unkeyed SHA-256 hash detects accidental corruption or a mismatch against a *separate* trusted manifest; it does **not** authenticate a package if an attacker can replace both payload and manifest. Never describe a checksum as a digital signature.

## 3. Installation Transactions, Rollback & Restart Manager

### A. Windows Installer (MSI) transaction model
Understand the four custom action execution phases (see [Windows Installer Rollback](https://learn.microsoft.com/windows/win32/msi/rollback-installation)):

| Phase | Purpose | System mutation? | Access to properties |
| --- | --- | --- | --- |
| **Immediate** | Gather state, validate, format properties (`CustomActionData`) | **No** | Full access to installer properties |
| **Rollback** | Undo changes made by its paired deferred action if install fails/cancels | Yes (reverts only) | Only its `CustomActionData` — **schedule immediately *before* its deferred action** |
| **Deferred** | Perform privileged file, service, registry, or firewall changes | Yes (elevated / no-impersonate for per-machine) | Only its `CustomActionData` |
| **Commit** | Clean up temporary state or actions that cannot be undone | Cleanup only | Only its `CustomActionData` (runs only after success) |

- **Locked files & Restart Manager:** Use Windows [Restart Manager](https://learn.microsoft.com/windows/win32/rstmgr/restart-manager-portal) (`MSIRESTARTMANAGERCONTROL`) to gracefully close and restart apps holding files in use instead of force-killing user processes with unsaved work. Disable automatic shutdown (`DisableShutdown`) only when a custom graceful-drain sequence is strictly required.
- **MSI & Burn secret/security tables:** Follow Component Rules, whitelist elevated public properties via `SecureCustomProperties`, mask secrets via `MsiHiddenProperties` (MSI) or `<Variable Hidden="yes"/>` (WiX Burn), and apply least-privilege SDDL ACLs via `MsiLockPermissionsEx` (details in [microsoft-platform-standards.md](microsoft-platform-standards.md)). Neither masking mechanism excuses passing raw secrets on command lines.
- **Rollback boundary:** Shared prerequisites marked `Permanent="yes"` are intentionally **not** removed if the main MSI rolls back. Distinguish automatic MSI/transaction rollback (on error/cancel) from crash-recovery **Resume** state (exact matching generation).

### B. Scripted EXE (NSIS / Inno Setup) & Custom Native transaction model
Because scripted EXEs lack automatic OS-managed rollback:
- Stage and verify **all** replacement files before stopping running processes or overwriting installed binaries.
- Snapshot previous binaries and metadata into a bounded rollback directory; keep the last-known-good snapshot until post-install verification passes.
- Never delete rollback backups to force progress, and never report completion while a post-install check fails.

## 4. Custom Single-File Native Bootstrapper Architecture

Public source reference: [Gussy/tauri-windows-installer](https://github.com/Gussy/tauri-windows-installer) (MIT, commit `052c5a3a2225de45a28b362034382b6518d20fff`). Primary source files reviewed: [ARCHITECTURE.md](https://github.com/Gussy/tauri-windows-installer/blob/main/ARCHITECTURE.md), `core/src/lib.rs`, `core/src/bundle.rs`, `installer/src/main.rs`, `installer/src/archive.rs`, `installer/src/transaction.rs`, and [AUDIT.md](https://github.com/Gussy/tauri-windows-installer/blob/main/AUDIT.md). These are source-level references, not a local execution guarantee.

Useful reference pattern: separate a shared manifest/validation core, build-time bundler, Windows runtime, and uninstaller. Map compressed tar resources as read-only PE data, stream decompression with bounded output sizes, and validate every archive path and duplicate entry. Note that `tauri-windows-installer` is a per-user, one-click installer with minimal native UI (`MessageBoxW`) and no wizard themes — do **not** blindly copy its per-user paths, permissions, or uninstall logic into a machine-wide or service-backed product.

When implementing a custom single-file native installer:

1. **Product profile:** One declarative config with stable product ID, version, publisher, icons/theme tokens, supported OS/arch, install scope, optional roles/components, prerequisite contracts, and maintenance entry points. Change labels, never product IDs.
2. **Bundler (build-time, isolated from runtime):** Accept only reviewed payload files, deterministic manifest schema/version, and a compatible stub binary. Fail on missing/extra files, wrong PE architecture, case-insensitive path collisions, symlinks/reparse points/ADS/absolute or `..` traversal paths, invalid sizes, or unapproved binaries. Preserve PE icon, `requestedExecutionLevel`, and `PerMonitorV2` DPI manifests when embedding resources. Record compressed digest, per-file SHA-256, entry count, unpacked byte total, and stub hash. Sign the final EXE after assembly.
3. **Bootstrapper (before elevation):** Call `SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32)` early to prevent DLL preloading/hijacking from `Downloads` or `%TEMP%`, and load DLLs by full path. Verify schema/stub identity, Authenticode signature (as applicable), mode, digest, and expected sizes. Acquire the per-product exclusive OS lock (shared with Update/Repair/Uninstall). Extract via streaming into a **private unique staging directory** (for per-machine elevated execution, copy into or extract directly inside an `Administrators`/`SYSTEM`-only directory and **re-verify digests and signatures before execution**), rejecting junctions/links/duplicates/oversized entries. Recheck free disk space and launch only the exact validated worker binary, waiting for verified exit/receipt.
4. **Recoverable transaction journal:** Persist a bounded durable journal recording immutable product ID, target generation, and phase (`staged` → `switching` → `committed` or `rollback`). Keep independent databases, accounts, and user data outside app replacement. On crash, allow **Resume** only for the exact matching incomplete generation; refuse ambiguous state rather than deleting or overwriting.
5. **Maintenance & uninstall:** Reuse the committed install record and shared lock. Preserve user data and external prerequisites by default. Where locked files require deferred removal (`MoveFileEx(..., MOVEFILE_DELAY_UNTIL_REBOOT)` or a retry cleanup worker), return exit **`3010`** when a reboot is required and do **not** report clean uninstall until retired files and retry registration are cleared and the shared lock is released.

## 5. Lifecycle & Maintenance Matrix

| Mode | Required behavior | User data |
| --- | --- | --- |
| **Fresh** | Authorized clean install; preflight, stage, verify, register ARP/shortcuts, verify readiness | Create fresh data dir outside `%ProgramFiles%` |
| **Resume** | Match exact incomplete generation/role/hashes; finish or safely roll back | Never restart as Fresh or wipe partial evidence |
| **Update** | Reuse committed install/data locations; close owned apps safely; atomic swap; verify new hashes | **Preserve** DB, config, accounts, pairing |
| **Repair** | Restore missing/corrupt binaries & registrations using verified media | **Preserve** user data & settings |
| **Modify** | Add/remove optional features/roles cleanly without breaking core app | Preserve unrelated feature data |
| **Uninstall (Keep Data)** | Default uninstall; stop/remove only owned services/shortcuts/firewall rules/binaries | **Preserve** user data, configs, external prerequisites |
| **Uninstall (Full Removal)** | Explicit opt-in confirmation showing exact paths to be deleted | Delete owned app data only; **never** delete shared external DBs/runtimes silently |

Ensure ARP (`Uninstall` registry key) accurately mirrors these capabilities (`DisplayName`, `DisplayVersion`, `Publisher`, `DisplayIcon`, `InstallLocation`, `UninstallString`, `QuietUninstallString`, `ModifyPath`, `EstimatedSize`).

### Maintenance action and repair contract

Determine available actions from the installer identity and **protected committed generation receipt**, not a display-version label, file presence, or a hash of potentially damaged installed binaries. Prefer native package-manager identity and version APIs when applicable. For custom EXEs, bind immutable product/role/scope, generation, known authorized predecessors, and trusted package/media identity into a protected record. The privileged worker must independently recheck admission; the UI is not a security boundary.

| Discovered state | Visible action |
| --- | --- |
| No installation or pending state | Install |
| Exact same committed generation | Separate Repair and Uninstall buttons (Modify only if genuinely supported) |
| Supported older committed generation | Update only |
| Exact incomplete generation | Resume or safe recovery |
| Newer, unknown, wrong role/identity, or ambiguous/protected-record failure | Block with actionable explanation; no implicit downgrade or Fresh |

Use direct actionable controls, not a dropdown defaulting to an inadmissible mode. Display detected installed and target versions where verified. A failed admission must identify the safe next action and stage without exposing secrets; distinguish cancelling, pre-commit refusal, rollback, committed-with-follow-up and success.

For installed maintenance, make Windows Installed Apps/ARP launch the same installed-generation maintenance interface via correctly quoted, protected entry points. Register ModifyPath/NoModify/NoRepair and UninstallString/QuietUninstallString to reflect real capabilities; interactive uninstall must still confirm removal, and silent uninstall must be deterministic. Do not open the newly downloaded upgrade package for same-generation maintenance or pretend a menu is repair support. Respect native MSI/MSIX maintenance conventions.

Real Repair restores missing **and damaged known managed files** without changing generation. Verify exact same-generation signed/pinned recovery media independently of installed bytes. Use the engine's native source cache if sufficient; otherwise retain one protected, compressed recovery package (or retrieve exact authenticated same-generation media with a clear offline blocker). Keep the recovery source and installed maintenance launcher/receipt coherent with Update/rollback, avoid redundant unpacked copies, and measure the installed footprint. Never reconstruct repair media from potentially corrupt installed binaries. Require product lock, validated ownership, protected paths/ACLs, no reparse traversal, and verified known manifest paths. Quarantine or replace only damaged known owned files transactionally; don't execute unknown bytes, silently remove unexpected files, restore unverified executable backups, or relax strict prior-generation Update admission. Fail closed with a specific recovery explanation when ownership/identity can't be proven. Preserve user state, independent databases, accounts, secrets and external prerequisites.

Proof requires isolated Windows tests: previous/same/newer/unknown and interrupted generations, actual button availability and worker rejection of forbidden actions, launch from Installed Apps, offline repair with a deleted and a corrupted known file, tampered recovery media, unexpected files/reparse paths, interrupted repair and rollback, Keep Data uninstall, and after-update maintenance from the new generation. Verify exact file hashes, protected receipt/ARP state, service readiness, and unchanged synthetic data markers. A successful UI screenshot or extracted archive alone is not a successful lifecycle test.
