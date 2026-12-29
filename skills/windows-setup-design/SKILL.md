---
name: windows-setup-design
description: Design, build, review or repair a Windows application installer and its visual wizard. Use for Setup/EXE/MSI, prerequisites, Fresh/Resume/Update/Repair/Uninstall, safe PostgreSQL integration, and choosing installer themes. Not for unrelated application-code defects.
---

# Windows Setup Design

Start with the user's desired deliverable and actual installed state. Read [the implementation and acceptance plan](references/plan.md) for a new or repaired installer; for theme selection read [the theme catalog](references/themes.md). For a single-file EXE or custom bootstrapper, read [the packaging contract](references/packaging.md).

For update discovery, download and release feeds, read [the updater contract](references/updater.md).

## Choose the appearance before building
For a new installer or explicit redesign without an established visual preference, show 2-3 relevant styles with real previews and let the user choose. Keep any chosen style for future repairs and respect per-product branding, logo, name and publisher. Use neutral backgrounds, real text, compact navigation, visible Back/Cancel/Finish, keyboard navigation and DPI-aware scrollable content. Do not compile the product merely to show a concept.

## Keep layers separate
- Wizard collects intentional choices; the privileged worker validates and performs only the selected transaction. Neither should duplicate the application business logic.
- External prerequisites are independent products. Detect supported running services, skip existing compatible installations, choose verified approved media for missing prerequisites, and surface ambiguity rather than guessing. Endpoint-only installs do not install a database.
- Before Install, validate selected role, architecture/OS, paths, disk, ports (including actual listen/bind and race recheck), and network requirements. Show exactly what will be downloaded/installed. No credentials in arguments/logs.
- Preserve the committed installation identity, database, customer data, accounts, and pairing on Update/Repair/Keep Data uninstall. Reuse locations on maintenance. Never use Fresh to recover an incomplete install; only a verified matching Resume path may finish an exact partial transaction. Never fake completion, delete rollback backups to force progress, or recreate a database on a routine update.
- Authenticate application bootstrap separately; successful installer exit does not prove login or business operations. Verify readiness at the real endpoint, then mark completed. Fix app/API/UI bugs in their owning components and package changed bits through the supported Update workflow.
- Report verified build vs real installation vs real application acceptance separately. Build changed product binaries only as needed; pin/verify the complete distributable payload. Don't claim OS support, Authenticode signing, or a rollback/uninstall path that has not been tested. Display actual transfer bytes/percentage when total length is known and stage/indeterminate progress when it isn't, including errors and valid cancellation.

This skill is a task-specific workflow, not a mandatory universal checklist or an instruction to alter live systems without user authorization. Keep normal progress updates clear and concrete.
