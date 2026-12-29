# Update Discovery, Signed Feeds & Safe Delivery

An updater is a separate lifecycle component, not a replacement for the installer. Before coding, define: immutable product ID, installed version/channel/architecture source, accepted publisher identity, update policy, and the fixed maintenance entry point used to apply updates.

## Choosing an Update Mechanism

| Approach | Best fit | Notes |
| --- | --- | --- |
| **MSIX `.appinstaller` XML** | Packaged MSIX apps (Store/sideload) | Built-in OS differential blockmap updates; requires mandatory trusted signing. Note: direct `ms-appinstaller:` URI launching is disabled by default — use local `.appinstaller` download or enterprise policy |
| **Enterprise catalog (WinGet / Intune / MECM)** | Managed corporate fleets | Delegates scheduling, staging, and elevation to IT tooling; keep silent install/uninstall flags deterministic |
| **Vendor updater (e.g., Advanced Installer Updater)** | Projects already using that suite | Provides update config, SHA-256, signed `.cat`, and optional elevated support service (see reference note below) |
| **Dedicated client library / custom verified updater** | Desktop/service apps needing custom release feeds & rollback | Must implement every security boundary below: detached-signature manifest, TLS/redirect limits, safe cross-privilege staging, Authenticode chain check, and atomic handoff |

## Signed Release Manifest Example

Host a bounded, versioned JSON manifest over HTTPS and attach a **detached cryptographic signature** (e.g., Ed25519 or RSA-PSS, or a signed `.cat` catalog) created with an offline/HSM key **independent of the download/CDN server**. Verify the detached signature over the **exact raw manifest bytes *before* parsing JSON**, support key rotation via `key_id`, and enforce monotonic `release_sequence` / `version` (downgrade defense) plus `expires_at` (freeze/replay defense).

> **Illustrative example:** Replace the placeholder `sha256` with `(Get-FileHash -Algorithm SHA256 <file>).Hash` from the actual signed release binary.

```json
{
  "schema_version": 1,
  "key_id": "release-signing-2026-01",
  "product_id": "com.example.workspace",
  "channel": "stable",
  "release_sequence": 42,
  "version": "2.4.0",
  "published_at": "2026-12-29T10:00:00Z",
  "expires_at": "2027-01-29T10:00:00Z",
  "min_supported_version": "2.0.0",
  "arch": "x64",
  "package_type": "full",
  "url": "https://downloads.example.com/workspace/2.4.0/WorkspaceSetup-2.4.0-x64.exe",
  "size_bytes": 65011712,
  "sha256": "0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF",
  "expected_signer_subject": "CN=Example Corp, O=Example Corp, C=US",
  "release_notes_url": "https://example.com/releases/2.4.0"
}
```

[Test-UpdateManifest.ps1](../examples/powershell/Test-UpdateManifest.ps1) is a read-only starter for Windows PowerShell 5.1 and PowerShell 7.5+ on Windows. It accepts a flat schema with positive integers, UTC timestamps in the format shown and approved HTTPS hosts on the default port. Both URL fields must match local policy. Include both example hosts in the test allowlist if using this fixture. The script caps the manifest at 64 KiB, detached signature at 1 KiB and trusted XML key at 16 KiB. It checks sequence freshness. Implement installed-version and minimum-version policy, trusted time, key rotation, revocation policy and protected staging separately. A manifest-only result leaves `PackageChecked` false.

Keep the four trust layers distinct — **do not conflate them**:
1. **TLS (HTTPS)** protects bytes in transit against passive eavesdropping/MITM.
2. **Manifest detached signature** authenticates raw metadata bytes (`key_id`, `release_sequence`, `version`, `expires_at`, `url`, `size_bytes`, `sha256`, downgrade rules) **prior to JSON parsing**.
3. **SHA-256 digest** proves the downloaded bytes match the exact file named by the signed manifest.
4. **Authenticode signature + full Trusted Root chain + Publisher Subject** proves the executable itself is validly signed by the expected publisher (do **not** pin fragile leaf certificate thumbprints — short-lived cloud signing certs such as Azure Artifact Signing's 3-day certificates and routine renewals rotate leaf thumbprints constantly).

## Implementation Order

1. **Publish release feed safely:** Upload and verify the package binary on CDN/origin **first**, then atomically promote the newly signed manifest. Reject feed schemas containing arbitrary executable commands, install arguments, or unapproved download origins. Enforce `expires_at` freshness and monotonic `release_sequence`/version downgrade rules.
2. **Discover from authoritative state:** Read installed version/channel/architecture from the committed product record (registry/manifest), never by guessing from a filename. Provide manual check and user-configurable periodic check; keep autonomous install opt-in. For servers, respect maintenance windows, active jobs, and admin authorization. Distinguish clearly between *up to date*, *offline/network error*, *invalid/expired feed*, and *not applicable*.
3. **Download & stage safely across privilege boundaries:**
   - Enforce **TLS 1.2+** using the OS certificate store (no disabled cert verification).
   - Restrict redirects to an **HTTPS-only origin allowlist** with a low hop cap; block HTTPS→HTTP downgrades.
   - Enforce a **streaming byte ceiling** independently of `Content-Length` to prevent disk exhaustion.
   - Use **one of two valid privilege patterns** (an unprivileged process **cannot** write directly into an admin-locked folder):
     - *Unprivileged download + elevated handoff:* Download into a private per-user temp file, pre-verify `size_bytes`, `sha256`, and Authenticode before prompting UAC, then pass the file to the elevated worker/service. The elevated process **copies it into a fresh `Administrators`/`SYSTEM`-only directory** (rejecting symlinks, junctions, and hardlinks) and **re-verifies exact `size_bytes`, `sha256`, and full Authenticode chain + RFC 3161 timestamp + Publisher Subject *after* copying** before executing. **Never execute directly from a user-writable folder.**
     - *Privileged service download:* The elevated service itself downloads directly into an `Administrators`/`SYSTEM`-only directory under the same TLS, origin, redirect, and byte-ceiling limits, then verifies before executing.
   - Report actual bytes and percentage when total size is known; support explicit cancellation and bounded retry.
   - Refuse mismatches, expired manifests, wrong product/channel/arch, unsafe paths, and unsupported downgrades.
4. **Apply across the privilege boundary:**
   - Acquire the shared per-product operation lock so an updater cannot race with manual Repair/Uninstall/MSI (`1618`).
   - Close owned processes gracefully (surfacing active work rather than force-killing).
   - Invoke the verified package using a **fixed, locally hardcoded Update/maintenance command**, never Fresh and never arguments sourced from the feed.
   - **Elevation models:**
     - *Per-user install:* Apply directly without UAC.
     - *Per-machine (standard UAC):* Elevate only the privileged worker transaction (with post-copy re-verification above).
     - *Per-machine (non-admin background support service, e.g., Advanced Installer's Updater Support Service pattern):* Any privileged service must **re-verify** after copying into an admin-locked directory (or downloading there itself), check full certificate chain + revocation (`WTD_REVOCATION_CHECK_CHAIN`, with explicit air-gapped policy) + Publisher Subject, accept only fixed local silent switches, and **never** accept arbitrary paths, URLs, or command lines from unprivileged callers.
   - Preserve data, database ownership, configuration, accounts, service identity, and committed install locations. Deliberate schema migrations require tested backup/recovery — never blindly reset data.
5. **Verify & recover:** Wait for the actual worker exit code (handle `3010` reboot-required explicitly). Confirm installed version, target file hashes, ARP registration, and live service/app health before committing. On failure or crash, roll back or enter an explicit *recovery-required* state — never repeatedly nag the user with an unconfirmed loop. If a delta patch fails safely, offer a verified **full** package fallback without weakening signature checks.
6. **Negative & lifecycle test matrix:** Test no-update, applicable update, skipped versions, offline/DNS failure, expired manifest, invalid manifest signature, unknown `key_id`, stale `release_sequence`/downgrade, wrong product/channel/architecture, corrupted/truncated download, oversized stream, symlink/junction swap attempt during elevated handoff, wrong Authenticode publisher, revoked/untrusted chain, HTTPS→HTTP redirect, untrusted redirect host, occupied operation lock, active app with unsaved work, interruption at each phase, repeated update, delta→full fallback, actual app launch, and unchanged user data. Test unsigned dev builds in an isolated mode only — never advertise release security until verified with real signing.

## Reference Behavior (Not a Dependency)

[Advanced Installer Updater](https://docs.advancedinstaller.com/updater.html) packages an updater executable and local configuration that reads a [server-side updates configuration](https://docs.advancedinstaller.com/updates-configuration.html), compares installed state against release rules, supports explicit/silent checks, and downloads update packages. Its [update installer options](https://docs.advancedinstaller.com/update-installer.html) include SHA-256 checks, and its [updater settings](https://docs.advancedinstaller.com/updater-page.html) include pre-install version checks, signed catalog (`.cat`) verification, and optional elevated support-service updates. These illustrate proven lifecycle mechanics applicable to any Windows stack — do **not** copy proprietary binaries/code or assume a vendor license.
