<div align="center">

# Windows Setup Design

**A practical Agent Skill for smaller, safer, more professional Windows installers and updaters.**

[![License: MIT](https://img.shields.io/badge/License-MIT-15805b.svg)](LICENSE)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-SKILL.md-2563eb.svg)](skills/windows-setup-design/SKILL.md)
[![Platform](https://img.shields.io/badge/Target-Windows-0078d4.svg)](#what-it-covers)

From engine selection and Wizard design to signed packaging, verified updates, rollback, and clean uninstall.

</div>

> **Not an installer generator executable.** This is a portable, documentation-driven Agent Skill that guides coding agents to design, implement, package, and validate the right installer for an existing Windows application. It does not install software, elevate privileges, or modify a system on its own.

## What it covers

- **Architecture & engine selection:** objective tradeoffs across MSI (WiX v4/v5, Advanced Installer), EXE bootstrappers (Burn), NSIS, Inno Setup, MSIX + `.appinstaller`, and custom native setups — plus install scope, identity, ARP contracts, silent CLI flags, and exit codes.
- **Reusable themes, branding & accessibility:** declarative brand tokens, engine theme mapping, UI Automation/Narrator, keyboard navigation, Windows Contrast Themes, `PerMonitorV2` DPI scaling, and RTL localization.
- **Prerequisites & preflight validation:** launch conditions, authoritative detection rules, secure HTTPS prerequisite downloads, TCP port bind/recheck probes, least-privilege services, firewall rules, and database-backed multi-role safety.
- **Packaging, signing & transactions:** payload compression benchmarking, inner-before-outer Authenticode signing (including uninstallers and Trusted Signing), MSI/custom transactions, Restart Manager, rollback, Resume, Repair, and safe Uninstall.
- **Signed updater design:** detached-signature JSON manifests, TLS/redirect limits, ACL-protected staging, privilege-boundary hardening, delta→full fallback, and negative security testing.
- **Evidence-based Windows acceptance:** concrete PowerShell verification commands, clean-VM test matrices, and release evidence templates separating build, install, and application acceptance.

## Choose a visual style

The following are original illustrative concepts, not screenshots of a shipping installer. Adapt the layout, icon, colors, and publisher to your product.

| A · Guided Sidebar | B · Compact Fluent | C · Operational Summary |
| :---: | :---: | :---: |
| ![Guided sidebar](skills/windows-setup-design/assets/01-guided-sidebar.png) | ![Compact Fluent](skills/windows-setup-design/assets/02-compact-fluent.png) | ![Operational summary](skills/windows-setup-design/assets/03-operational-summary.png) |
| Multi-step configuration | Small desktop or CLI installation | Dependency status and real progress |

[Browse the theme catalog, token schema, and accessibility checklist](skills/windows-setup-design/references/themes.md).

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
Use $windows-setup-design to create a compact Windows installation
wizard for this application. Start by inspecting the existing
package and propose the best visual theme.
```

```text
Use $windows-setup-design to design a verified single-file EXE.
Compare compression on identical payloads, plan Authenticode signing
order, and test Fresh, Update, Repair, and Uninstall separately.
```

```text
Use $windows-setup-design to add a signed update feed and updater.
Protect staging ACLs, preserve user data, and verify rollback.
```

## How it works

```mermaid
flowchart LR
    A[Inspect product and scope] --> B[Choose engine and theme]
    B --> C[Preflight and verify payload]
    C --> D[Privileged installation worker]
    D --> E[Verify real readiness]
    E --> F[Commit]
    D --> G[Recover or roll back]
    F --> H[Update or repair preserves data]
```

The agent adapts this workflow to your existing installer (WiX/MSI, Burn, NSIS, Inno Setup, MSIX, Advanced Installer, or custom native setup) and does **not** rewrite an already-working engine just to change appearance.

## Skill contents

| File | Purpose |
| --- | --- |
| [SKILL.md](skills/windows-setup-design/SKILL.md) | Concise entry point, routing table, workflow, and invariants |
| [architecture.md](skills/windows-setup-design/references/architecture.md) | Engine matrix, scope, identity, ARP, silent CLI, exit codes, official docs map |
| [themes.md](skills/windows-setup-design/references/themes.md) | Visual concepts A/B/C, brand token schema, engine mapping, accessibility, DPI & RTL |
| [preflight-and-prerequisites.md](skills/windows-setup-design/references/preflight-and-prerequisites.md) | Launch conditions, prerequisite detection/acquisition, ports, services, firewall, DB archetype |
| [packaging.md](skills/windows-setup-design/references/packaging.md) | Compression benchmarks, Authenticode signing, transactions, rollback, repair, uninstall |
| [updater.md](skills/windows-setup-design/references/updater.md) | Signed JSON manifest, secure downloads, ACL staging, privilege boundaries, recovery |
| [plan.md](skills/windows-setup-design/references/plan.md) | End-to-end workflow, PowerShell verification commands, clean-VM matrix, evidence template |
| [assets/](skills/windows-setup-design/assets/) | Original UI concept mockups |

## Contributing

Ideas, theme refinements, engine examples, corrections, accessibility checks, and measured Windows test results are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Please distinguish verified behavior from proposals and never include credentials, signing keys, or private machine state.

## Credits & license

Informed by official platform and vendor documentation — [Advanced Installer User Guide](https://docs.advancedinstaller.com/index.html) and [Themes](https://www.advancedinstaller.com/themes.html), [WiX Toolset](https://docs.firegiant.com/wix/reference/elements/bundle/), [NSIS](https://nsis.sourceforge.io/Docs/), [Inno Setup](https://jrsoftware.org/ishelp/), Microsoft Learn ([MSI Rollback](https://learn.microsoft.com/windows/win32/msi/rollback-installation), [Restart Manager](https://learn.microsoft.com/windows/win32/rstmgr/restart-manager-portal), [High DPI](https://learn.microsoft.com/windows/win32/hidpi/high-dpi-desktop-application-development-on-windows), [Artifact Signing](https://learn.microsoft.com/azure/artifact-signing/overview), [MSIX App Installer](https://learn.microsoft.com/windows/msix/package/install-update-app-installer)) — and the public MIT-licensed [tauri-windows-installer](https://github.com/Gussy/tauri-windows-installer).

This project is independent, contains no proprietary binaries/assets, and does not claim compatibility with or endorsement by any vendor or upstream project. The skill and its original illustrative assets are released under the [MIT License](LICENSE).
