<div align="center">

# Windows Setup Design

**A practical Agent Skill for smaller, safer, more professional Windows installers and updaters.**

[![License: MIT](https://img.shields.io/badge/License-MIT-15805b.svg)](LICENSE)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-SKILL.md-2563eb.svg)](skills/windows-setup-design/SKILL.md)
[![Validate Skill](https://github.com/the-best-is-best/windows-setup-design/actions/workflows/validate-skill.yml/badge.svg)](.github/workflows/validate-skill.yml)
[![Platform](https://img.shields.io/badge/Target-Windows-0078d4.svg)](#what-it-covers)

From engine selection and Fluent 2 Wizard design to Microsoft-hardened packaging, WinGet/Intune readiness, verified updates, rollback, and clean uninstall.

</div>

> **Not an installer generator executable.** This is a portable, documentation-driven Agent Skill that guides coding agents to design, implement, package, and validate the right installer for an existing Windows application. It does not install software, elevate privileges, or modify a system on its own.

## What it covers

- **Architecture & engine selection:** objective tradeoffs across MSI (including WiX v5/v7), EXE bootstrappers (Burn), NSIS, Inno Setup, MSIX + `.appinstaller`, and custom native setups — plus install scope, identity, ARP contracts, silent CLI flags, and exit codes.
- **Microsoft platform standards:** MSI Component Rules, `SecureCustomProperties`, `MsiHiddenProperties`, `MsiLockPermissionsEx`, DLL hijacking defense (`SetDefaultDllDirectories`), Smart App Control / App Control for Business (WDAC) full-binary signing, SmartScreen/MOTW, **WinGet** manifests, **Intune Win32** (`.intunewin` / Session 0), and **Fluent 2 / WinUI 3** tokens.
- **14 original themes & accessibility:** Light, Fluent 2 Mica, Dark, Enterprise Feature Tree, Maintenance Hub, High Contrast, and six more (adaptive, Arabic RTL, update notes, server console, branded one-click, error recovery) — with semantic token presets, engine mapping, UIA/Narrator, keyboard navigation, `PerMonitorV2` DPI scaling, and RTL localization.
- **Prerequisites & preflight validation:** launch conditions, authoritative detection rules, secure HTTPS prerequisite downloads, TCP port bind/recheck probes, least-privilege services, firewall rules, and database-backed multi-role safety.
- **Packaging, signing & transactions:** payload compression benchmarking, inner-before-outer Authenticode signing (including uninstallers and Azure Artifact Signing), MSI/custom transactions, Restart Manager, rollback, Resume, Repair, and safe Uninstall.
- **Signed updater & Windows acceptance:** detached-signature JSON manifests, ACL-protected staging, privilege-boundary hardening, delta→full fallback, concrete PowerShell verification commands, and clean-VM test matrices.

## Choose a visual style (14 original concepts, A–N)

The following are original illustrative mockups (1200×780), not screenshots of a shipping installer. Adapt icons, colors, product name, and publisher to your product.

| A · Guided Sidebar | B · Compact Fluent | C · Operational Summary | D · Fluent 2 Mica |
| :---: | :---: | :---: | :---: |
| ![Guided sidebar](skills/windows-setup-design/assets/01-guided-sidebar.png) | ![Compact Fluent](skills/windows-setup-design/assets/02-compact-fluent.png) | ![Operational summary](skills/windows-setup-design/assets/03-operational-summary.png) | ![Fluent 2 Mica](skills/windows-setup-design/assets/04-fluent-mica-win11.png) |
| Multi-step configuration | Small desktop or CLI setup | Dependency status & progress | Windows 11 light + `InfoBar` |

| E · Midnight Fluent Dark | F · Enterprise Feature Tree | G · Maintenance & Recovery Hub | H · High Contrast Accessible |
| :---: | :---: | :---: | :---: |
| ![Midnight Fluent Dark](skills/windows-setup-design/assets/05-midnight-fluent-dark.png) | ![Enterprise Feature Tree](skills/windows-setup-design/assets/06-enterprise-feature-tree.png) | ![Maintenance & Recovery Hub](skills/windows-setup-design/assets/07-maintenance-repair-hub.png) | ![High Contrast Accessible](skills/windows-setup-design/assets/08-high-contrast-accessible.png) |
| Dark dev & creative tools | IT-ready MSI feature tree | Repair, Modify & Keep Data | Forced Colors & mnemonics |

**Six more concepts (I–N):**

| I · Adaptive Light/Dark | J · Arabic RTL | K · Update & Release Notes |
| :---: | :---: | :---: |
| ![Adaptive Light/Dark](skills/windows-setup-design/assets/09-adaptive-light-dark.png) | ![Arabic RTL](skills/windows-setup-design/assets/10-arabic-rtl.png) | ![Update and release notes](skills/windows-setup-design/assets/11-update-release-notes.png) |

| L · Server Role Console | M · Branded One-Click | N · Error & Recovery |
| :---: | :---: | :---: |
| ![Server role console](skills/windows-setup-design/assets/12-server-role-console.png) | ![Branded one-click](skills/windows-setup-design/assets/13-branded-one-click.png) | ![Error and recovery](skills/windows-setup-design/assets/14-error-recovery.png) |

[Browse all 14 concepts, Fluent 2 semantic token presets, and accessibility checklist](skills/windows-setup-design/references/themes.md).

## Install the skill

Follow [OpenAI's Agent Skills documentation](https://developers.openai.com/api/reference/cli) (or your compatible Agent Skills client's docs) for supported skill locations. Clone the repository and copy the skill folder into a project-level or user-wide `.agents/skills/` directory, then start a new agent session.

**PowerShell (user-wide):**

```powershell
git clone https://github.com/the-best-is-best/windows-setup-design.git
New-Item -ItemType Directory -Force "$HOME/.agents/skills" | Out-Null
Copy-Item -Recurse "./windows-setup-design/skills/windows-setup-design" "$HOME/.agents/skills/"
```

For a single project, copy into that project's `.agents/skills/` directory instead. If a skill with this name already exists, review and back it up before replacing it.

### Example requests

```text
Use $windows-setup-design to create a Fluent 2 Mica Windows installation
wizard (concept D) with a Maintenance Hub (concept G). Start by inspecting
the existing package and preserving its working engine.
```

```text
Use $windows-setup-design to harden our MSI/EXE for Smart App Control,
WinGet, and Intune Win32 Session 0 deployment. Validate component rules,
signing order, and silent exit codes.
```

```text
Use $windows-setup-design to add a signed update feed and updater.
Protect staging ACLs, preserve user data, and verify rollback.
```

## How it works

```mermaid
flowchart LR
    A[Inspect product and scope] --> B[Choose engine and theme A–H]
    B --> C[Preflight and verify payload]
    C --> D[Hardened installation worker]
    D --> E[Verify real readiness]
    E --> F[Commit]
    D --> G[Recover or roll back]
    F --> H[Update or repair preserves data]
```

The agent adapts this workflow to your existing installer (WiX/MSI, Burn, NSIS, Inno Setup, MSIX, or custom native setup) and does **not** rewrite an already-working engine just to change appearance.

## Skill contents

| File | Purpose |
| --- | --- |
| [SKILL.md](skills/windows-setup-design/SKILL.md) | Concise entry point, routing table, workflow, and invariants |
| [architecture.md](skills/windows-setup-design/references/architecture.md) | Engine matrix, scope, identity, ARP, silent CLI, exit codes, official docs map |
| [microsoft-platform-standards.md](skills/windows-setup-design/references/microsoft-platform-standards.md) | MSI hardening & Component Rules, DLL hijacking, Smart App Control/WDAC, WinGet, Intune, Fluent 2 |
| [themes.md](skills/windows-setup-design/references/themes.md) | 14 visual concepts (A–N), Fluent 2 Light/Dark/HC token presets, engine mapping, UIA/DPI/RTL |
| [preflight-and-prerequisites.md](skills/windows-setup-design/references/preflight-and-prerequisites.md) | Launch conditions, prerequisite detection/acquisition, ports, services, firewall, DB archetype |
| [packaging.md](skills/windows-setup-design/references/packaging.md) | Compression benchmarks, Authenticode signing, transactions, rollback, repair, uninstall |
| [updater.md](skills/windows-setup-design/references/updater.md) | Signed JSON manifest, secure downloads, ACL staging, privilege boundaries, recovery |
| [worker.md](skills/windows-setup-design/references/worker.md) | Transactional worker interface, recovery and test cases |
| [plan.md](skills/windows-setup-design/references/plan.md) | End-to-end workflow, PowerShell verification commands, clean-VM matrix, evidence template |
| [assets/](skills/windows-setup-design/assets/) | 14 original 1200×780 UI concept mockups (`01`–`14`), HTML sources in `assets/source/` |

For an installation failure, start with [Installer Doctor](skills/windows-setup-design/references/preflight-and-prerequisites.md#installer-doctor). Review proposed repairs individually. If the skill missed a reusable lesson, you can preview a [redacted issue draft](.github/ISSUE_TEMPLATE/skill-gap.md) and decide whether to share it. Nothing is submitted automatically.

## Validation vs. real Windows testing

PowerShell snippets and tests are optional developer and CI tools. Setup has no PowerShell runtime requirement from these examples. Keep the existing stack, prefer native OS APIs and leave execution policy unchanged.

[Product.wxs](skills/windows-setup-design/examples/wix/Product.wxs) is an **MSI Package** starter. The [Burn prerequisite fragment](skills/windows-setup-design/references/preflight-and-prerequisites.md) illustrates a chain entry and requires a separate Bundle, detection logic and actual vendor metadata.

- Linux CI checks links, image dimensions, hygiene, selected example fields, standalone WiX XML and Markdown snippets. It parses PowerShell fences without executing them. Run `python .github/scripts/validate_skill.py` and `python -B .github/scripts/test_validator.py` locally.
- Windows CI runs [the example tests](.github/scripts/test_examples.ps1) on Windows PowerShell 5.1 and current PowerShell. The tests bind temporary ports and use disposable keys and files. The [manifest verifier](skills/windows-setup-design/examples/powershell/Test-UpdateManifest.ps1) is a read-only starter.
- The [compile job](.github/workflows/validate-skill.yml) targets WiX 5.0.2 MSI, Inno Setup and NSIS using temporary GUIDs and inert text as the payload. Missing preinstalled Inno Setup or NSIS tools produce explicit skips. Check the job summary before claiming a build. To repeat with approved compilers on PATH, run `./.github/scripts/compile_examples.ps1 -Engine wix`, substituting `inno` or `nsis` as needed.

These checks never sign, install or launch the generated packages. Verify installation, commissioning, upgrade, rollback and uninstall in an explicitly approved isolated VM using [plan.md](skills/windows-setup-design/references/plan.md).

## Contributing

Ideas, new theme concepts, engine examples, corrections, accessibility checks, and measured Windows test results are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Please distinguish verified behavior from proposals and never include credentials, signing keys, or private machine state.

## Credits & license

Informed by official platform and vendor documentation — Microsoft Learn ([MSI Rollback](https://learn.microsoft.com/windows/win32/msi/rollback-installation), [Restart Manager](https://learn.microsoft.com/windows/win32/rstmgr/restart-manager-portal), [High DPI](https://learn.microsoft.com/windows/win32/hidpi/high-dpi-desktop-application-development-on-windows), [Artifact Signing](https://learn.microsoft.com/azure/artifact-signing/overview), [Smart App Control](https://learn.microsoft.com/en-us/windows/security/application-control/smart-app-control/smart-app-control), [App Control for Business](https://learn.microsoft.com/en-us/windows/security/application-control/app-control-for-business/app-control-for-business), [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/), [Intune Win32](https://learn.microsoft.com/en-us/mem/intune/apps/app-win32-app-management), [Mica](https://learn.microsoft.com/en-us/windows/apps/design/style/mica), [MSIX App Installer](https://learn.microsoft.com/windows/msix/package/install-update-app-installer)), [additional documentation consulted](skills/windows-setup-design/references/architecture.md#additional-sources), [WiX Toolset](https://docs.firegiant.com/wix/reference/elements/bundle/), [NSIS](https://nsis.sourceforge.io/Docs/), [Inno Setup](https://jrsoftware.org/ishelp/), and the public MIT-licensed [tauri-windows-installer](https://github.com/Gussy/tauri-windows-installer).

This project is independent, contains no proprietary binaries/assets, and does not claim compatibility with or endorsement by any vendor or upstream project. The skill and its original illustrative assets are released under the [MIT License](LICENSE).
