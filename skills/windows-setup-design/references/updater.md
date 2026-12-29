# Update Discovery, Signed Feeds & Safe Delivery

An updater is a separate lifecycle component, not a replacement for the installer. Before coding, define: immutable product ID, installed version/channel/architecture source, accepted signing identity, update policy, and the fixed maintenance entry point used to apply updates.

## Choosing an Update Mechanism

| Approach | Best fit | Notes |
| --- | --- | --- |
| **MSIX `.appinstaller` XML** | Packaged MSIX apps (Store/sideload) | Built-in OS differential blockmap updates; requires mandatory trusted signing. Note: direct `ms-appinstaller:` URI launching is disabled by default — use local `.appinstaller` download or enterprise policy |
| **Enterprise catalog (WinGet / Intune / MECM)** | Managed corporate fleets | Delegates scheduling, staging, and elevation to IT tooling; keep silent install/uninstall flags deterministic |
| **Vendor updater (e.g., Advanced Installer Updater)** | Projects already using that suite | Provides update config, SHA-256, signed `.cat`, and optional elevated support service (see reference note below) |
| **Dedicated client library / custom verified updater** | Desktop/service apps needing custom release feeds & rollback | Must implement every security boundary below: signed manifest, TLS/redirect limits, ACL staging, Authenticode check, and atomic handoff |

## Signed Release Manifest Example

Host a bounded, versioned JSON manifest over HTTPS and attach a **detached cryptographic signature** (e.g., Ed25519 or RSA-PSS, or a signed `.cat` catalog) created with an offline/HSM key **independent of the download/CDN server**:

```json
{
  "schema_version": 1,
  "product_id": "com.example.workspace",
  "channel": "stable",
  "version": "2.4.0",
  "published_at": "2026-12-29T10:00:00Z",
  "expires_at": "2027-01-29T10:00:00Z",
  "min_supported_version": "2.0.0",
  "arch": "x64",
  "package_type": "full",
  "url": "https://downloads.example.com/workspace/2.4.0/WorkspaceSetup-2.4.0-x64.exe",
  "size_bytes": 65011712,
  "sha256": "REPLACE_WITH_EXACT_64_HEX_CHAR_SHA256",
  "expected_signer_subject": "CN=Example Corp, O=Example Corp, C=US",
  "release_notes_url": "https://example.com/releases/2.4.0"
}
```

Keep the four trust layers distinct — **do not conflate them**:
1. **TLS (HTTPS)** protects the bytes in transit against passive eavesdropping/MITM.
2. **Manifest signature** authenticates release metadata (`version`, `expires_at`, `url`, `size_bytes`, `sha256`, downgrade rules).
3. **SHA-256 digest** proves the downloaded file matches the exact bytes named by the signed manifest.
4. **Authenticode signature + pinned publisher** proves the executable itself is signed by the trusted publisher before execution or elevation.

## Implementation Order

1. **Publish release feed safely:** Upload and verify the package binary on CDN/origin **first**, then atomically promote the newly signed manifest. Reject feed schemas containing arbitrary executable commands, install arguments, or unapproved download origins. Enforce `expires_at` freshness and monotonic version/downgrade rules.
2. **Discover from authoritative state:** Read installed version/channel/architecture from the committed product record (registry/manifest), never by guessing from a filename. Provide manual check and user-configurable periodic check; keep autonomous install opt-in. For servers, respect maintenance windows, active jobs, and admin authorization. Distinguish clearly between *up to date*, *offline/network error*, *invalid/expired feed*, and *not applicable*.
3. **Download & stage securely:**
   - Enforce **TLS 1.2+** using the OS certificate store (no disabled cert verification).
   - Restrict redirects to an **HTTPS-only origin allowlist** with a low hop cap; block HTTPS→HTTP downgrades.
   - Enforce a **streaming byte ceiling** independently of `Content-Length` to prevent disk exhaustion.
   - Write into a **unique, private, ACL-protected staging directory** (`Administrators`/`SYSTEM` only for per-machine installs, current user only for per-user installs) so a standard user cannot swap the binary between verification and elevation (prevents classic TOCTOU/EoP flaws).
   - Report actual bytes and percentage when total size is known; support explicit cancellation and bounded retry.
   - Verify exact `size_bytes`, `sha256`, and **Authenticode signature + expected publisher identity** *before* elevation. Refuse mismatches, expired manifests, wrong product/channel/arch, unsafe paths, and unsupported downgrades.
4. **Apply across the privilege boundary:**
   - Acquire the shared per-product operation lock so an updater cannot race with manual Repair/Uninstall/MSI (`1618`).
   - Close owned processes gracefully (surfacing active work rather than force-killing).
   - Invoke the verified package using a **fixed, locally hardcoded Update/maintenance command**, never Fresh and never arguments sourced from the feed.
   - **Elevation models:**
     - *Per-user install:* Apply directly without UAC.
     - *Per-machine (standard UAC):* Elevate only the privileged worker transaction.
     - *Per-machine (non-admin background support service, e.g., Advanced Installer's Updater Support Service pattern):* Any privileged service must **re-verify** SHA-256, Authenticode signature, certificate chain, and pinned publisher *inside* the elevated process from an admin-locked directory, accept only fixed local silent switches, and **never** accept arbitrary paths, URLs, or command lines from unprivileged callers.
   - Preserve data, database ownership, configuration, accounts, service identity, and committed install locations. Deliberate schema migrations require tested backup/recovery — never blindly reset data.
5. **Verify & recover:** Wait for the actual worker exit code (handle `3010` reboot-required explicitly). Confirm installed version, target file hashes, ARP registration, and live service/app health before committing. On failure or crash, roll back or enter an explicit *recovery-required* state — never repeatedly nag the user with an unconfirmed loop. If a delta patch fails safely, offer a verified **full** package fallback without weakening signature checks.
6. **Negative & lifecycle test matrix:** Test no-update, applicable update, skipped versions, offline/DNS failure, expired manifest, invalid manifest signature, wrong product/channel/architecture, corrupted/truncated download, oversized stream, wrong Authenticode publisher, HTTPS→HTTP redirect, untrusted redirect host, occupied operation lock, active app with unsaved work, interruption at each phase, repeated update, disallowed downgrade, delta→full fallback, actual app launch, and unchanged user data. Test unsigned dev builds in an isolated mode only — never advertise release security until verified with real signing.

## Reference Behavior (Not a Dependency)

[Advanced Installer Updater](https://docs.advancedinstaller.com/updater.html) packages an updater executable and local configuration that reads a [server-side updates configuration](https://docs.advancedinstaller.com/updates-configuration.html), compares installed state against release rules, supports explicit/silent checks, and downloads update packages. Its [update installer options](https://docs.advancedinstaller.com/update-installer.html) include SHA-256 checks, and its [updater settings](https://docs.advancedinstaller.com/updater-page.html) include pre-install version checks, signed catalog (`.cat`) verification, and optional elevated support-service updates. These illustrate proven lifecycle mechanics applicable to any Windows stack — do **not** copy proprietary binaries/code or assume a vendor license.
