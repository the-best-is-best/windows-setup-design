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

### WiX v5/v7 Burn Example (External Prerequisite via `ExePackagePayload` + SHA-512)

> **Illustrative schema snippet — not build-tested in CI:** Validate against your installed WiX v5/v7 toolchain with `wix build` and replace the illustrative `Size` and 128-hex-char SHA-512 `Hash` placeholder using `(Get-FileHash -Algorithm SHA512 <file>).Hash` from the **exact** tested vendor binary.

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
                     Version="14.40.33810.0"
                     ProductName="Microsoft Visual C++ 2015-2022 Redistributable (x64)"
                     Description="Visual C++ x64 Runtime" />
</ExePackage>
```

See FireGiant’s [ExePackage](https://docs.firegiant.com/wix/schema/wxs/exepackage/) and [ExePackagePayload](https://docs.firegiant.com/wix/schema/wxs/exepackagepayload/) schemas. Check your pinned toolset before building.
- Use **`InstallArguments`** (and `UninstallArguments` / `RepairArguments`) — **not** obsolete WiX v3 `InstallCommand`.
- Use **`<ExePackagePayload>`** — **not** obsolete WiX v3 `<RemotePayload>`.
- Do **not** set `SourceFile`, `Name`, `DownloadUrl`, or `Compressed` on parent `<ExePackage>` when using a child `<ExePackagePayload>` (they are mutually exclusive in WiX v5/v7).
- When `Hash` is specified on `<ExePackagePayload>`, WiX v5/v7 expects **SHA-512** (128 hex chars); `Name`, `DownloadUrl`, and `Size` are **required**; `SourceFile` **must not** be specified. Supply `Version`, `ProductName`, `Description` or `Size` only with `Hash`. A local payload needs `Name` or `SourceFile`.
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
  2. Decide who owns the endpoint. For reuse, verify the existing listener and authenticated service health as described under [readiness and recovery](#readiness-and-recovery). For a remote client, test connectivity to the selected endpoint. Neither case requires a free local port.
  3. For a new local listener, inspect active listeners **and** perform a bind probe (also listen for TCP) on the exact target address family and interface (IPv4/IPv6/loopback vs wildcard) — analogous to Advanced Installer's `CheckFreeTCPPort` / `GetFreeTCPPort` custom actions.
  4. On conflict, identify the blocking state clearly and let the user pick/confirm a free alternative before mutation.
  5. **TOCTOU recheck:** Re-probe immediately before configuring or starting the service; handle bind failure gracefully if another process grabbed the port between wizard validation and execution.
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
- **Application-owned commissioning** uses the app UI/API for initial account creation, login, licensing and pairing. Setup may invoke it once the payload is ready. Verify all required steps before reporting overall success. Label optional onboarding separately and allow users to defer it.
- **Data preservation:** Never recreate, reset, or drop a database on Update, Repair, or Keep Data uninstall. Keep database files outside the application binary directory; treat external databases as independent products during uninstall.

## Installer Doctor

Use this read-only triage checklist in the existing installer or support workflow. It requires no separate application.

1. Identify the operation, role, execution context and last durable checkpoint. Compare the first failed stage with its expected postcondition. Keep the underlying OS or vendor error separate from later cleanup errors. Mark an unproven cause as unknown.
2. Recheck authoritative state without changing it. Distinguish a denied observation from a confirmed mismatch. Show the same stage, stable code and safe next action in the UI and silent report.
3. Offer Resume only when the protected journal matches the transaction, generation, role, scope and payload hashes, required protected state remains available and the next step is safe to repeat. Revalidate live ownership and readiness first where applicable. Otherwise hold for explicit recovery. A report alone never authorizes mutation.

Example shareable record for an inconclusive ownership check. Export only reviewed fields with fixed values or codes. Keep raw logs, paths, command lines, identifiers, endpoints, accounts, tokens and secrets local.

```json
{
  "case": "owner-check-denied",
  "operation": "fresh",
  "context": "elevated-worker",
  "checkpoint": "vendor-installed",
  "stage": "listener-verification",
  "expected": "verified-service-owner",
  "observed": "image-query-denied-and-alternate-inconclusive",
  "code": "OWNER_UNVERIFIED",
  "failure": "ownership-unproven",
  "underlying_cause": "unknown",
  "resume_allowed": false,
  "next_action": "verify-owner-in-worker-context"
}
```

### Optional feedback after diagnosis

1. Explain the confirmed failure and remaining uncertainty. Offer each repair independently with its evidence, risk, prerequisites, verification and recovery path. Let the user accept or reject each. Obtain explicit approval before each consequential action. Recheck state after each approved step.
2. If the failure exposes missing or misleading reusable guidance, offer a generic draft. Keep project defects private. Sharing is optional and independent of repair approval. By default, open nothing and upload nothing.
3. If the user opts in, verify the target is [the-best-is-best/windows-setup-design](https://github.com/the-best-is-best/windows-setup-design/issues) and search open and closed issues using generic terms. If a match exists, show the link and avoid a duplicate. Never post a comment automatically.
4. Preview the exact redacted title and body using the repository's skill-gap template. Exclude raw logs, attachments, paths, private repositories, machine and user identifiers, customer data, credentials and keys. Obtain separate approval for that public submission. Without access, provide only a copyable draft. If sharing is declined, stop.

Example draft using synthetic evidence:

```text
Title: Distinguish denied observations from failed service startup
Stack / OS: Native worker, Windows 11
Last confirmed stage: Vendor setup completed
Expected / actual: Verify owner or report uncertainty / startup failure shown
Reproduction: Simulate a running listener with denied image lookup and no alternate proof
Diagnosis: OWNER_UNVERIFIED, underlying cause unknown, Resume blocked
Suggested guidance: Require equivalent ownership evidence before proceeding
Tests and limits: Compare verified, mismatched and unknown owners in a fake adapter. VM pending.
```

## Readiness and recovery

PowerShell snippets and tests are optional developer and CI references. In Rust, C or another native installer, prefer Windows APIs in the existing stack. These examples require no PowerShell installation or execution policy changes on target machines.

Track download, verification, vendor installation, service running, endpoint ready, authenticated access and durable commissioning separately. Record the last confirmed stage and transaction ID. Show the failed stage, stable code and safe next action in the UI and sanitized log. Never log credentials, connection strings or raw vendor command lines.

Probe under the actual installer and service identities, including unattended execution. Elevation can still leave process image queries denied. Correlate the selected listener address and port with the current service PID and the verified binary at the expected canonical path. For IPv4 TCP, an [IP Helper owner-module lookup](https://learn.microsoft.com/en-us/windows/win32/api/iphlpapi/nf-iphlpapi-getownermodulefromtcpentry) can provide independent evidence when direct process inspection fails. Recheck ownership after probing to catch restarts or PID reuse. Reject empty, ambiguous or mismatched evidence. Keep access controls intact. Then perform a bounded protocol health check and authenticate as the intended application identity.

Before a generated bootstrap secret takes effect, persist a protected recovery reference scoped to the transaction and authorized worker. Use an OS-protected secret store with least privilege. Checkpoint each confirmed change atomically. Verify application access and commit the commissioning checkpoint before retiring temporary access and erasing recovery material. Resume cleanup safely after interruption. If state or credentials cannot be proven, stop for authorized recovery or vendor-supported rotation. Never bypass authentication, reset credentials automatically or remove a shared prerequisite.

Define separate [worker](worker.md) preconditions and postconditions for each stage. Before replacing files, require owned processes to stop. After startup, finalization must expect the newly installed service to be running. Allow only the instance whose Service Control Manager identity, live PID and verified executable match the committed generation. Reject stale, foreign or conflicting instances. If commissioning committed but registration was interrupted, revalidate the checkpoint, payload hashes, service and authenticated endpoint. Resume only missing finalization work idempotently, preserving the database and account.

| Injected failure or control | Required result |
| --- | --- |
| Before vendor setup or after download only | `PREREQ_PENDING` - reverify media and detect existing state before retry |
| After vendor setup, before checkpoint | `PREREQ_RECONCILE` - inspect vendor result, reboot state and ownership before reuse or explicit rollback of owned changes |
| Occupied port, wrong port, PID or binary | `OWNER_MISMATCH` - block progress and preserve unrelated listeners |
| Image query denied under real execution identity | Continue only with equivalent ownership proof. Otherwise report `OWNER_UNVERIFIED` and request diagnostics |
| Interrupt before or after credential creation or application grant | `AUTH_PENDING` - reconcile grants with protected state, resume idempotently or request explicit recovery |
| Crash before or after commissioning commit | `COMMISSION_PENDING` - recheck actual access and durable state, avoid duplicate accounts and finish pending cleanup |
| Expected service running after commissioning | Finalize successfully, verify Add/Remove Programs registration and selected shortcuts, show success and return the documented success code |
| Rogue or stale process alongside the service | `FINALIZE_CONFLICT` - withhold success, identify the conflict safely and preserve committed state |
| Interrupt registration after commissioning | `FINALIZE_PENDING` - resume finalization twice and verify a single correct registration and no duplicate shortcuts |

For clean-VM acceptance, exercise the real vendor installer and service, verify the selected endpoint with the application account, then confirm the UI finish state and process exit status agree with the result. Test first-launch onboarding separately when optional.
