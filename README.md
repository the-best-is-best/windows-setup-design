<div align="center">

# Windows Setup Design

**A practical Agent Skill for smaller, safer, more professional Windows installers.**

[![License: MIT](https://img.shields.io/badge/License-MIT-15805b.svg)](LICENSE)
[![Agent Skill](https://img.shields.io/badge/Agent%20Skill-SKILL.md-2563eb.svg)](skills/windows-setup-design/SKILL.md)
[![Platform](https://img.shields.io/badge/Target-Windows-0078d4.svg)](#what-it-covers)

From the first Wizard screen to verified installation, safe updates and uninstall.

</div>

> **Not an installer generator executable.** This is a portable, documentation-driven skill that guides a coding agent to implement and validate the right installer for an existing application. It does not install software, elevate privileges, or modify a system on its own.

## What it covers

- **Installers that respect the product:** Fresh, Resume, Update, Repair, and Uninstall with stable product identity.
- **Dependency-aware setup:** detect independent services, reuse compatible prerequisites, and securely obtain missing official media. Validate real ports before installation.
- **Professional Windows UI:** product branding, compact navigation, actual byte/stage progress, accessibility, DPI and RTL.
- **Single-file packaging:** verified manifests, bounded extraction, compression measured on identical payloads, atomic publication and rollback.
- **Updater design:** release feed, trusted signatures, manual/periodic discovery, secure download, verified maintenance and recovery.
- **Evidence-based release gates:** test the packaged entry point, distinguish builds from real installation and application acceptance, preserve user data.

## Choose a visual style

The following are original illustrative concepts, not screenshots of a shipping installer. Adapt the layout, icon, colors and publisher to your product. Operational Summary suits service and database-heavy installations.

| A · Guided Sidebar | B · Compact Fluent | C · Operational Summary |
| :---: | :---: | :---: |
| ![Guided sidebar](skills/windows-setup-design/assets/01-guided-sidebar.png) | ![Compact Fluent](skills/windows-setup-design/assets/02-compact-fluent.png) | ![Operational summary](skills/windows-setup-design/assets/03-operational-summary.png) |
| Multi-step configuration | A small desktop installation | Dependency status and real progress |

[Browse the full theme catalog](skills/windows-setup-design/references/themes.md).

## Install in Codex

Follow [OpenAI's Agent Skills documentation](https://developers.openai.com/api/reference/cli) for supported skill locations. Clone the repository, then copy the skill folder into the project or user-wide skills directory. Use a new agent session after installation.

**PowerShell (user-wide):**

```powershell
git clone https://github.com/the-best-is-best/windows-setup-design.git
New-Item -ItemType Directory -Force "$HOME/.agents/skills" | Out-Null
Copy-Item -Recurse "./windows-setup-design/skills/windows-setup-design" "$HOME/.agents/skills/"
```

For a single project, use its `.agents/skills/` directory instead. If a skill with this name already exists, review and save the existing version before replacing it.

### Example requests

```text
Use $windows-setup-design to create a compact Windows installation
wizard for this application. Start by inspecting the existing
package and propose the best visual theme.
```

```text
Use $windows-setup-design to design a verified single-file EXE.
Reuse the existing installer worker, compare compression on identical
payloads, and test extraction, Fresh and Update separately.
```

```text
Use $windows-setup-design to add a secure update feed and updater.
Preserve existing user data and support a verified rollback.
```

## How it works

```mermaid
flowchart LR
    A[Inspect product and scope] --> B[Choose theme and package]
    B --> C[Preflight and verify payload]
    C --> D[Privileged installation worker]
    D --> E[Verify real readiness]
    E --> F[Commit]
    D --> G[Recover or roll back]
    F --> H[Update or repair preserves data]
```

The agent adapts the workflow to your existing installer (Rust/Slint, MSI, NSIS, WiX, or another suitable framework). It should **not** rewrite an already-working engine just to change the appearance.

## Skill contents

| File | Purpose |
| --- | --- |
| [SKILL.md](skills/windows-setup-design/SKILL.md) | What the agent does and when |
| [plan.md](skills/windows-setup-design/references/plan.md) | Implementation and acceptance plan |
| [themes.md](skills/windows-setup-design/references/themes.md) | Design selection and reference sources |
| [packaging.md](skills/windows-setup-design/references/packaging.md) | Safe native packaging and transaction design |
| [updater.md](skills/windows-setup-design/references/updater.md) | Signed update feed, verification and recovery |
| [assets/](skills/windows-setup-design/assets/) | Original UI concepts |

## Contributing

Ideas, new themes, corrections, language improvements, examples, and measured Windows test results are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Please distinguish verified behavior from proposals and do not include real credentials or private installation state.

## Credits & license

Inspired by professional installer workflows including [Advanced Installer](https://www.advancedinstaller.com/themes.html) and the public MIT-licensed [tauri-windows-installer](https://github.com/Gussy/tauri-windows-installer). This project is independent, does not include their proprietary installer binaries/assets, and does not claim compatibility with or endorsement by either project.

The skill and its original illustrative assets are released under the [MIT License](LICENSE).
