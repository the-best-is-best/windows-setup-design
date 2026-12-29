---
name: windows-setup-design
description: Design, implement, review, package, sign, test, and maintain professional Windows installers and updaters (MSI, WiX Burn/EXE, NSIS, Inno Setup, MSIX, or custom native setup) for desktop, CLI, enterprise, and service/database applications. Covers architecture, themes and accessibility, prerequisites, preflight/port checks, compression, Authenticode signing, transactions, rollback, repair, uninstall, signed update feeds, and Windows acceptance testing. Not for unrelated application-code defects.
---

# Windows Setup Design

Use this skill to design, build, review, or repair a Windows installer or updater for an existing application. Inspect the product, packaging engine, and installed state first. Keep a working installer engine rather than rewriting it solely to change appearance.

## Load only what you need

| Reference | When to read |
| --- | --- |
| [references/architecture.md](references/architecture.md) | Choosing MSI, Burn/EXE, NSIS, Inno Setup, MSIX, or custom native; install scope, identity, ARP registration, silent CLI, exit codes, official docs map |
| [references/themes.md](references/themes.md) | Selecting or redesigning the wizard (concepts A/B/C), branding tokens, engine theme mapping, Windows accessibility, `PerMonitorV2` DPI, localization and RTL |
| [references/preflight-and-prerequisites.md](references/preflight-and-prerequisites.md) | Launch conditions, prerequisite detection/acquisition, TCP port/network/service/firewall checks, and database-backed multi-role service setups |
| [references/packaging.md](references/packaging.md) | Compression benchmarking, Authenticode signing pipeline, MSI/custom single-file transactions, rollback, Restart Manager, repair, and uninstall |
| [references/updater.md](references/updater.md) | Signed release feeds, secure downloads, ACL-locked staging, privilege boundaries, delta fallback, and updater verification |
| [references/plan.md](references/plan.md) | End-to-end delivery workflow, PowerShell/CLI verification commands, clean VM acceptance matrix, and release evidence template |

## Core workflow

1. **Inspect before editing.** Identify application type (desktop, CLI, enterprise, service/database), target OS/architectures, existing installer engine, install scope, data locations, prerequisites, and maintenance contract.
2. **Choose appearance before building.** For a new installer or explicit redesign without an established style, present 2–3 relevant concepts from [references/themes.md](references/themes.md) with real previews and let the user pick. Keep any chosen style for future repairs/updates. Do not compile the product merely to show a visual concept.
3. **Validate before mutating.** Run launch conditions, prerequisite detection, disk/path/ACL checks, running-process checks, and port bind/recheck probes before elevation or system modification. Show clearly what will be downloaded, installed, or changed.
4. **Execute one verified transaction.** Stage and verify payload digests and signatures before replacing binaries. Persist recoverable state so rollback or exact Resume works cleanly. Verify real readiness at the target endpoint/executable before committing.
5. **Verify on real Windows.** Run static signature/manifest checks, silent CLI tests, and clean-VM lifecycle tests (Fresh, Update, Repair, Rollback, Resume, Uninstall, and standard-user launch) from [references/plan.md](references/plan.md).

## Non-negotiable invariants

- **Separate layers:** UI collects explicit choices; preflight validates readiness; the privileged worker executes only the selected verified transaction. Application commissioning (accounts, login, business setup) stays in the application, not duplicated installer forms.
- **Stable identity & scope:** Preserve `UpgradeCode` / immutable product ID across upgrades; change labels, not IDs. Never store mutable configs, caches, logs, or databases in `%ProgramFiles%`—use `%LOCALAPPDATA%` (per-user) or `%ProgramData%` (per-machine/service with explicit ACLs).
- **Preserve user state:** Update, Repair, and Keep Data uninstall must preserve databases, configuration, user files, accounts, and pairing, reusing committed locations without re-prompting. Never use Fresh to recover a partial install; only a verified matching Resume may complete an exact incomplete generation. Never delete rollback backups to force progress.
- **Security boundaries:** Require HTTPS/TLS, verified SHA-256, and Authenticode/publisher checks before executing downloaded media or elevating. Protect per-machine staging directories with admin/SYSTEM ACLs to prevent swap/TOCTOU attacks. Never pass secrets on command lines or write them to logs. Never confuse an unkeyed checksum with a digital signature.
- **Honest progress & cancellation:** Report real transfer bytes/percentage when total length is known and stage/indeterminate progress when unknown. Keep Cancel safe and responsive; never fake completion.
- **Evidence-based claims:** Report **source build**, **real Windows install**, and **application acceptance** separately. Never claim untested OS/architecture support, Authenticode signing, rollback, or uninstall paths.

> This is a portable workflow skill, not an installer executable or an instruction to modify live systems, elevate privileges, or touch customer data without authorization.
