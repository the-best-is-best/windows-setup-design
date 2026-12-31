---
name: windows-setup-design
description: Design, build, review, sign, test and maintain Windows installers and updaters (MSI, WiX Burn/EXE, NSIS, Inno Setup, MSIX, native). Covers Fluent UI, preflight, packaging, Authenticode, WinGet/Intune, signed feeds, rollback, repair and uninstall. Excludes unrelated app bugs.
---

# Windows Setup Design

Inspect installed state first. Keep a working engine for visual changes. Start failed-install diagnosis with Installer Doctor.

## Load only what you need

| Reference | When to read |
| --- | --- |
| [references/architecture.md](references/architecture.md) | Native-first stack decisions, engine selection, UI/worker split, scope, identity, ARP, silent CLI and exit codes |
| [references/microsoft-platform-standards.md](references/microsoft-platform-standards.md) | MSI Component Rules, `MsiHiddenProperties`/`SecureCustomProperties`/`MsiLockPermissionsEx`, DLL hijacking, Smart App Control/WDAC, WinGet, Intune `.intunewin`, Fluent 2/Mica |
| [references/themes.md](references/themes.md) | 14 wizard concepts A-N, tokens, engine mapping, UIA/DPI/RTL |
| [references/preflight-and-prerequisites.md](references/preflight-and-prerequisites.md) | [Installer Doctor](references/preflight-and-prerequisites.md#installer-doctor), ports, services, firewall, databases, readiness and recovery |
| [references/packaging.md](references/packaging.md) | Compression benchmarking, Authenticode signing pipeline, MSI/custom single-file transactions, rollback, Restart Manager, repair, and uninstall |
| [references/updater.md](references/updater.md) | Signed release feeds, secure downloads, ACL-locked staging, privilege boundaries, delta fallback, and updater verification |
| [references/worker.md](references/worker.md) | Worker API, IPC, checkpoints, cancellation and outcomes |
| [references/plan.md](references/plan.md) | Delivery, CLI checks, clean VM acceptance and release evidence |

## Core workflow

1. **Inspect before editing.** Identify application archetype (desktop, CLI, enterprise, service/database), target OS/architectures, existing installer engine, install scope, data locations, prerequisites, and maintenance contract.
2. **Choose UI before building.** For new or redesigned UI without a chosen style, show 2–3 real previews from [themes A–N](references/themes.md) and let the user choose. Retain the choice for updates and repairs. Never compile just for previews.
3. **Validate before mutating.** Run launch conditions, prerequisite detection, disk/path/ACL checks, process checks and role-specific endpoint probes before elevation or system modification. Show clearly what will be downloaded, installed, or changed.
4. **Execute one verified transaction.** Stage and verify payload digests and signatures before replacing binaries. Persist recoverable state so rollback or exact Resume works cleanly. Verify real readiness at the target endpoint/executable before committing.
5. **Verify on real Windows.** Run signature/manifest/ICE checks, silent CLI/Session 0 tests and the [clean-VM matrix](references/plan.md) covering Fresh, Update, offline Repair of missing and corrupt files, Rollback, Resume, Uninstall and standard-user launch.

## Non-negotiable invariants

- Keep the existing stack. Prefer native OS APIs. PowerShell examples are optional developer/CI aids. Never add a runtime dependency or change execution policy for them.
- UI collects choices. Preflight checks readiness. The privileged worker runs only the selected verified transaction. Verify required app-owned commissioning before success.
- **Stable identity & scope:** Preserve `UpgradeCode` / immutable product ID across upgrades; follow MSI Component Rules. Never store mutable configs, caches, logs, or databases in `%ProgramFiles%`—use `%LOCALAPPDATA%` (per-user) or `%ProgramData%` (per-machine/service with `MsiLockPermissionsEx`/least-privilege ACLs).
- **[Maintenance](references/packaging.md#maintenance-action-and-repair-contract)** — Verify product identity, trusted generation and committed/incomplete state before showing actions. Offer only valid actions. The privileged worker must independently recheck and fail closed. For a supported older install, offer Update only. Never default to Repair on a newer installer. Share the installed entry point with Windows Installed Apps. Repair only from independently verified same-generation media.
- **Preserve user state:** Update, Repair, and Keep Data uninstall must preserve databases, config, user files, accounts, and pairing, reusing committed locations without re-prompting. Never use Fresh to recover a partial install; only a verified matching Resume may complete an exact incomplete generation. Never delete rollback backups to force progress.
- **Security & runtime hardening:** Require HTTPS/TLS, verified digest, and full-chain Authenticode checks (no leaf-thumbprint pinning). Elevated execution of unprivileged downloads must copy into an admin/SYSTEM-only dir (rejecting links) and **re-verify before running**. Sign every executed binary/DLL/uninstaller/script for Smart App Control/WDAC; call `SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32)`. Whitelist `SecureCustomProperties`, hide secrets via `MsiHiddenProperties` / Burn `<Variable Hidden="yes"/>`, never pass secrets on CLI/logs, and never equate checksums with signatures.
- **Enterprise & safe testing:** Keep silent/Session 0 installs non-interactive for WinGet/Intune (`0`, `3010`, `1618`, non-zero fail). Run mutating installer tests in **approved isolated VMs** only; separate read-only checks from installs. Report real bytes/percent when known.
- **Evidence-based claims:** Report **source build**, **real Windows install**, and **application acceptance** separately. Never claim untested OS/architecture support, signing, rollback, or uninstall paths.

> This is a portable workflow skill, not an installer executable or an instruction to modify live systems, elevate privileges, or touch customer data without authorization.
