---
name: windows-setup-design
description: Design, implement, review, package, sign, test, and maintain professional Windows installers and updaters (MSI, WiX Burn/EXE, NSIS, Inno Setup, MSIX, or custom native setup) for desktop, CLI, enterprise, and service/database applications. Covers Microsoft platform standards (MSI security, Smart App Control/WDAC, WinGet, Intune, Fluent 2), themes (A–H), prerequisites, preflight/port checks, compression, Authenticode signing, rollback, repair, uninstall, signed update feeds, and Windows acceptance testing. Not for unrelated application-code defects.
---

# Windows Setup Design

Use this skill to design, build, review, or repair a Windows installer or updater for an existing application. Inspect the product, packaging engine, and installed state first. Keep a working installer engine rather than rewriting it solely to change appearance.

## Load only what you need

| Reference | When to read |
| --- | --- |
| [references/architecture.md](references/architecture.md) | Choosing MSI, Burn/EXE, NSIS, Inno Setup, MSIX, or custom native; install scope, identity, ARP registration, silent CLI, exit codes, official docs map |
| [references/microsoft-platform-standards.md](references/microsoft-platform-standards.md) | MSI Component Rules, `MsiHiddenProperties`/`SecureCustomProperties`/`MsiLockPermissionsEx`, DLL hijacking, Smart App Control/WDAC, WinGet, Intune `.intunewin`, Fluent 2/Mica |
| [references/themes.md](references/themes.md) | Selecting or redesigning the wizard (8 concepts A–H: Light, Fluent 2 Mica, Dark, Enterprise, Maintenance, High Contrast), token presets, engine mapping, UIA/DPI/RTL |
| [references/preflight-and-prerequisites.md](references/preflight-and-prerequisites.md) | Launch conditions, prerequisite detection/acquisition, TCP port/network/service/firewall checks, and database-backed multi-role service setups |
| [references/packaging.md](references/packaging.md) | Compression benchmarking, Authenticode signing pipeline, MSI/custom single-file transactions, rollback, Restart Manager, repair, and uninstall |
| [references/updater.md](references/updater.md) | Signed release feeds, secure downloads, ACL-locked staging, privilege boundaries, delta fallback, and updater verification |
| [references/plan.md](references/plan.md) | End-to-end delivery workflow, PowerShell/CLI verification commands, clean VM acceptance matrix, and release evidence template |

## Core workflow

1. **Inspect before editing.** Identify application archetype (desktop, CLI, enterprise, service/database), target OS/architectures, existing installer engine, install scope, data locations, prerequisites, and maintenance contract.
2. **Choose appearance before building.** For a new installer or explicit redesign without an established style, present 2–3 relevant concepts from [references/themes.md](references/themes.md) (A–H) with real previews and let the user pick. Keep any chosen style for future updates/repairs. Do not compile the product merely to show a visual concept.
3. **Validate before mutating.** Run launch conditions, prerequisite detection, disk/path/ACL checks, running-process checks, and port bind/recheck probes before elevation or system modification. Show clearly what will be downloaded, installed, or changed.
4. **Execute one verified transaction.** Stage and verify payload digests and signatures before replacing binaries. Persist recoverable state so rollback or exact Resume works cleanly. Verify real readiness at the target endpoint/executable before committing.
5. **Verify on real Windows.** Run static signature/manifest/ICE checks, silent CLI / Session 0 tests, and clean-VM lifecycle tests (Fresh, Update, Repair, Rollback, Resume, Uninstall, and standard-user launch) from [references/plan.md](references/plan.md).

## Non-negotiable invariants

- **Separate layers:** UI collects explicit choices; preflight validates readiness; the privileged worker executes only the selected verified transaction. Application commissioning stays in the app, not duplicated installer forms.
- **Stable identity & scope:** Preserve `UpgradeCode` / immutable product ID across upgrades; follow MSI Component Rules. Never store mutable configs, caches, logs, or databases in `%ProgramFiles%`—use `%LOCALAPPDATA%` (per-user) or `%ProgramData%` (per-machine/service with `MsiLockPermissionsEx`/least-privilege ACLs).
- **Preserve user state:** Update, Repair, and Keep Data uninstall must preserve databases, config, user files, accounts, and pairing, reusing committed locations without re-prompting. Never use Fresh to recover a partial install; only a verified matching Resume may complete an exact incomplete generation. Never delete rollback backups to force progress.
- **Security & runtime hardening:** Require HTTPS/TLS, verified SHA-256, and Authenticode checks before executing or elevating. Sign **every** executed binary/DLL/uninstaller/script for Smart App Control/WDAC. Call `SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32)` in native bootstrappers/custom actions to prevent DLL hijacking; lock per-machine staging ACLs to admin/SYSTEM. Whitelist `SecureCustomProperties`, mask secrets via `MsiHiddenProperties`, never pass secrets on CLI or in logs, and never confuse checksums with signatures.
- **Enterprise & honest UX:** Keep silent/Session 0 installs strictly non-interactive for WinGet/Intune with deterministic return codes (`0`, `3010`, `1618`, non-zero fail). Report real transfer bytes/percentage when known and stage/indeterminate progress when unknown.
- **Evidence-based claims:** Report **source build**, **real Windows install**, and **application acceptance** separately. Never claim untested OS/architecture support, signing, rollback, or uninstall paths.

> This is a portable workflow skill, not an installer executable or an instruction to modify live systems, elevate privileges, or touch customer data without authorization.
