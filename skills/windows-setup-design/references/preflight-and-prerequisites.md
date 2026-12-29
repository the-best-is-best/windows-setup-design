# Preflight Checks, Prerequisites, Ports & Services

Validate target readiness **before** elevating privileges or mutating the machine. Actionable failures during preflight are far cheaper and safer than rolling back half-installed binaries or services.

## 1. System Launch Conditions

Check these before showing destructive options or starting extraction (aligns with Advanced Installer [System Launch Conditions](https://www.advancedinstaller.com/user-guide/system-launch-conditions.html) and [Software Launch Conditions](https://www.advancedinstaller.com/user-guide/software-launch-conditions.html)):

- **OS version & build:** Verify minimum Windows version/build (e.g., Windows 10 22H2 / Windows 11 / Server 2019+) using the real OS build check, not shimmed compatibility values.
- **CPU architecture:** Distinguish x64, ARM64, and x86 explicitly (watch WOW64 registry/filesystem redirection when a 32-bit bootstrapper runs on 64-bit Windows).
- **Privilege scope:** Match requested scope (`per-user` vs `per-machine`). Refuse to continue silently if a per-machine install lacks admin rights when elevation was declined.
- **Disk space headroom:** Measure free bytes on **both** the staging drive (often `%TEMP%` or `%ProgramData%`) and the install target drive. Account for compressed archive + unpacked payload + prerequisite installers + rollback backup snapshot simultaneously.
- **Pending reboot & concurrent setup:** Check standard pending-reboot markers (`PendingFileRenameOperations`, `Component Based Servicing\RebootPending`, `WindowsUpdate\Auto Update\RebootRequired`) when installing runtimes/services, and acquire a per-product exclusive mutex/lock (handling MSI exit `1618` gracefully).
- **Install path safety:** Reject relative paths, UNC paths if unsupported, root-only paths (`C:\`), invalid characters, unwriteable folders, overly long paths (when long-path support is disabled), and unexpected reparse points/junctions targeting sensitive OS directories.

## 2. Prerequisite Lifecycle Taxonomy

Classify each external dependency by **when** it is needed (aligned with Advanced Installer [Prerequisites](https://www.advancedinstaller.com/user-guide/prerequisite-installation.html)):

| Phase | When to use | Examples |
| --- | --- | --- |
| **Pre-install** | Required before the main package or its UI can even start | WebView2 Runtime, VC++ Redistributable, .NET Framework / .NET Desktop Runtime |
| **Feature-based** | Required only if the user selects an optional component or role | Optional CLI plugin runtime, local database server, ODBC driver |
| **Post-install** | Optional companion tooling that does not block core installation | Diagnostic helper, optional agent/integration |

Rules:
- Treat external prerequisites as **independent products**. Never uninstall a shared vendor runtime when uninstalling your app — mark it `Permanent="yes"` (WiX Burn) or equivalent so other apps do not break.
- **Rollback boundary:** Shared prerequisites marked `Permanent="yes"` are intentionally **not** rolled back if the main MSI/package later fails. Document this clearly; never claim full system rollback removes shared vendor runtimes.
- **Bundled vs online:** Embed small critical runtimes when offline installs are required. Offer verified online download when keeping the single-file download small matters — and state clearly what will be downloaded and its byte size before Install.

## 3. Authoritative Detection Rules

Never detect prerequisites solely by checking whether a `.exe` exists or appears on `PATH`. Use versioned, authoritative records:

- **Registry keys (native view):**
  - *.NET Framework 4.x:* `HKLM\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full` -> `Release` DWORD (e.g., `>= 528040` for 4.8).
  - *VC++ Redistributable (x64):* `HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64` -> `Installed == 1` and `Major`/`Minor`/`Bld`.
  - *Edge WebView2 Evergreen Runtime:* `HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}` (machine) or `HKCU\Software\Microsoft\EdgeUpdate\Clients\{...}` (per-user) -> `pv` version string.
- **MSI identity:** Query `UpgradeCode` / `ProductCode` via Windows Installer APIs (`MsiEnumRelatedProducts` / WiX `ProductSearch`).
- **Independent services:** Query SCM (`Get-Service` / `OpenService`) for service identity, executable path, state, and binary version rather than assuming a port alone identifies the service.

### WiX v4/v5 Burn Example (External Prerequisite via `ExePackagePayload` + SHA-512)

> **Illustrative schema snippet — not build-tested in CI:** Validate against your installed WiX v4/v5 toolchain with `wix build` and replace the illustrative `Size` and 128-hex-char SHA-512 `Hash` placeholder using `(Get-FileHash -Algorithm SHA512 <file>).Hash` from the **exact** tested vendor binary.

```xml
<ExePackage Id="VCRedist2022X64"
            DisplayName="Microsoft Visual C++ 2015-2022 Redistributable (x64)"
            PerMachine="yes"
            Permanent="yes"
            Vital="yes"
            InstallArguments="/install /quiet /norestart"
            DetectCondition="(VCRedistX64Installed = 1) AND (VCRedistX64Version &gt;= v14.40.0.0)">
  <ExePackagePayload Id="VCRedist2022X64Payload"
                     Name="vc_redist.x64.exe"
                     Compressed="no"
                     DownloadUrl="https://downloads.example.com/prereqs/vc_redist-14.40.33810-x64.exe"
                     Size="25635768"
                     Hash="0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF"
                     ProductName="Microsoft Visual C++ 2015-2022 Redistributable (x64)"
                     Description="Visual C++ x64 Runtime" />
</ExePackage>
```

Key WiX v4/v5 schema rules verified against FireGiant docs ([Burn Bundle](https://docs.firegiant.com/wix/reference/elements/bundle/)):
- Use **`InstallArguments`** (and `UninstallArguments` / `RepairArguments`) — **not** obsolete WiX v3 `InstallCommand`.
- Use **`<ExePackagePayload>`** — **not** obsolete WiX v3 `<RemotePayload>`.
- Do **not** set `SourceFile`, `Name`, `DownloadUrl`, or `Compressed` on parent `<ExePackage>` when using a child `<ExePackagePayload>` (they are mutually exclusive in WiX v4/v5).
- When `Hash` is specified on `<ExePackagePayload>`, WiX v4/v5 expects **SHA-512** (128 hex chars); `Name`, `DownloadUrl`, and `Size` are **required**; `SourceFile` **must not** be specified; and there is no `Version` attribute on `<ExePackagePayload>` (`ProductName` and `Description` are valid only when `Hash` is specified).
- **Evergreen URL pitfall:** Never pair a moving/evergreen redirect URL (such as a vendor `.../latest` redirect) with a static build-time `Hash` and `Size` — the bundle will break on the next vendor release. Host an immutable, versioned HTTPS URL (mirroring per vendor redistribution license) or resolve the latest signed binary through a signed manifest at runtime.

## 4. Secure Online Prerequisite Acquisition

When downloading missing prerequisites at runtime:
1. Allow only **official vendor or immutable mirrored HTTPS origins**; reject HTTP and untrusted redirects (enforce TLS 1.2+, HTTPS-only redirect chain, and hop cap).
2. Respect the **privilege boundary** (never ask an unprivileged process to write directly into an admin-locked directory):
   - *Unprivileged download + elevated handoff:* Download to a private per-user temp file with a strict byte ceiling, pre-verify size/hash/Authenticode before UAC, then have the elevated worker **copy the file into a fresh `Administrators`/`SYSTEM`-only directory** (rejecting symlinks, junctions, and hardlinks) and **re-verify exact size, SHA-256/SHA-512, and Authenticode signature + full chain after copying** before executing.
   - *Elevated download:* Have the elevated worker/service download directly into an `Administrators`/`SYSTEM`-only directory under the same TLS, redirect, and byte-ceiling limits, then verify before executing.
3. Show real downloaded bytes/percentage when `Content-Length` is valid; handle offline, proxy/TLS failures, cancellation, and retry cleanly.
4. Pass sensitive unattended options via a **private, ACL-restricted option/response file** (deleted immediately afterward), never raw passwords on command lines or in logs.
5. Handle prerequisite reboot-required exit code (`3010`) explicitly without faking completion of dependent steps; delete temporary media after verified install.

## 5. Ports, Network, Services & Firewall Preflight

For server, daemon, or local-API applications:

- **TCP/UDP port validation:**
  1. Validate syntax and allowed range (`1–65535`, avoiding privileged/ephemeral collisions where relevant).
  2. Inspect active listeners **and** perform a real bind/listen probe on the exact target address family and interface (IPv4/IPv6/loopback vs wildcard) — analogous to Advanced Installer's `CheckFreeTCPPort` / `GetFreeTCPPort` custom actions.
  3. On conflict, identify the blocking state clearly and let the user pick/confirm a free alternative before mutation.
  4. **TOCTOU recheck:** Re-probe immediately before configuring or starting the service; handle bind failure gracefully if another process grabbed the port between wizard validation and execution.
- **Windows Services (SCM):**
  - Align with [Advanced Installer Services](https://www.advancedinstaller.com/user-guide/services.html) patterns: explicit install/start/stop/delete Control Operations tied to install, upgrade, and uninstall phases.
  - Prefer least-privilege service accounts (`NT SERVICE\<ServiceName>` virtual account, or `LocalService`/`NetworkService`) over `LocalSystem` unless elevated privileges are genuinely required.
  - Configure recovery actions (restart on crash with backoff) and verify actual service state **and** application endpoint health (HTTP/named-pipe/TCP readiness), not merely SCM `Running`.
- **Windows Firewall rules:**
  - Create rules only when remote/LAN access is actually selected; loopback-only services need **no** inbound firewall rule.
  - Scope rules tightly to the **installed executable path**, specific **protocol + port**, and required **network profile** (`Private`/`Domain` rather than `Any` unless explicitly requested). Remove only owned rules on uninstall.

## 6. Archetype: Database-Backed & Multi-Role Service Applications

For apps that integrate an external database or backend engine (e.g., PostgreSQL, SQL Server, MySQL):

- **Reuse compatible running instances:** Detect an existing compatible, running service and reuse its service/port/location without downloading or reinstalling it.
- **Refuse guesswork on ambiguity:** If an instance is stopped, too old, mismatched in architecture, or multiple ambiguous instances exist, pause with a clear actionable choice — never silently upgrade, overwrite, or clean up an external database.
- **Role-aware installation:** Client, workstation, or management-endpoint-only roles must **never** install a database engine or open server firewall ports.
- **Zero installer-side credential leakage:** Never pass database superuser or app passwords via command-line flags or write them into setup logs. Prefer local peer/SSPI/private option file setup when initializing.
- **Separate commissioning from setup:** Initial administrator/master account creation, login, licensing, and pairing belong in the **application UI/API** after setup finishes — not duplicated installer credential forms.
- **Data preservation:** Never recreate, reset, or drop a database on Update, Repair, or Keep Data uninstall. Keep database files outside the application binary directory; treat external databases as independent products during uninstall.
