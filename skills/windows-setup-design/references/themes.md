# Themes, Branding, Accessibility, DPI & Localization

Choose the visual layout **before** writing installer UI code or compiling product binaries. Keep themes strictly visual: appearance tokens must never change privilege level, lifecycle behavior, or security checks.

## Visual Concept Catalog (14 Original Concepts, A–N)

These are original illustrative mockups (1200×780) for selecting layout shape, not screenshots of a shipping installer. Adapt icons, colors, product name, and publisher to the target product.

| Concept | Best for | Preview |
| --- | --- | --- |
| **A · Guided sidebar** (Modern/Graphite-inspired) | Multi-step setup with roles, target location, network settings, or optional components | ![Guided sidebar](../assets/01-guided-sidebar.png) |
| **B · Compact Fluent** (Surface/App Installer-inspired) | Small desktop apps or CLI tools with 1–3 simple choices (Recommended vs Custom) | ![Compact Fluent](../assets/02-compact-fluent.png) |
| **C · Operational summary** (Serene/Spring-inspired) | Service, runtime, and database-heavy installs needing status rows and real download/commissioning progress | ![Operational summary](../assets/03-operational-summary.png) |
| **D · Fluent 2 Mica** (Windows 11 / WinUI 3 Light) | Modern consumer or commercial Windows 11 apps using Mica backdrop, publisher pill, `InfoBar`, and toggles | ![Fluent 2 Mica](../assets/04-fluent-mica-win11.png) |
| **E · Midnight Fluent Dark** (Windows 11 Dark) | Developer tools, creative suites, IDEs, and GPU-accelerated apps (respects OS Dark Mode) | ![Midnight Fluent Dark](../assets/05-midnight-fluent-dark.png) |
| **F · Enterprise Feature Tree** (IT-ready MSI) | Managed enterprise installs needing component hierarchy, scope badge, explicit disk cost, and silent CLI hint | ![Enterprise Feature Tree](../assets/06-enterprise-feature-tree.png) |
| **G · Maintenance & Recovery Hub** (Lifecycle) | Installed apps offering safe Repair, Modify, and Keep-Data Uninstall with clear preservation messaging | ![Maintenance & Recovery Hub](../assets/07-maintenance-repair-hub.png) |
| **H · High Contrast Accessible** (Forced Colors) | Reference baseline for Windows Contrast Themes (`Night Sky`), keyboard mnemonics, focus rings, and non-color cues | ![High Contrast Accessible](../assets/08-high-contrast-accessible.png) |

Direct asset links (relative to this file):
- [01-guided-sidebar.png](../assets/01-guided-sidebar.png) · [02-compact-fluent.png](../assets/02-compact-fluent.png) · [03-operational-summary.png](../assets/03-operational-summary.png) · [04-fluent-mica-win11.png](../assets/04-fluent-mica-win11.png)
- [05-midnight-fluent-dark.png](../assets/05-midnight-fluent-dark.png) · [06-enterprise-feature-tree.png](../assets/06-enterprise-feature-tree.png) · [07-maintenance-repair-hub.png](../assets/07-maintenance-repair-hub.png) · [08-high-contrast-accessible.png](../assets/08-high-contrast-accessible.png)

### Concepts I–N (added in this revision)

| Concept | Best for | Preview |
| --- | --- | --- |
| **I · Adaptive Light/Dark** | Apps that follow the OS theme from one token set | ![Adaptive Light/Dark](../assets/09-adaptive-light-dark.png) |
| **J · Arabic RTL** | Arabic-first setups: right-to-left flow and mirrored navigation | ![Arabic RTL](../assets/10-arabic-rtl.png) |
| **K · Update & Release Notes** | Updater screens: version, release notes, update or skip, data-preserved notice | ![Update and release notes](../assets/11-update-release-notes.png) |
| **L · Server Role Console** | Server or service installs with prerequisite and port preflight rows (pass, busy, download) | ![Server role console](../assets/12-server-role-console.png) |
| **M · Branded One-Click** | Consumer apps with one brand colour, one primary button and a custom-options link | ![Branded one-click](../assets/13-branded-one-click.png) |
| **N · Error & Recovery** | Failure screens: cause, next step, preserved state, log path, Retry or Cancel | ![Error and recovery](../assets/14-error-recovery.png) |

Editable HTML sources are in `assets/source/`. Each declares its text/background pairs in a `contrast-pairs` meta tag. A scratch script (not part of the skill) computed WCAG 2.x ratios for these declared pairs: all 29 are 4.5:1 or higher, lowest 5.22:1 (`#FFFFFF` on `#2F6FB0`). These are ratios of the declared values, not measured from the rendered PNGs, and the validator does not yet check them. Concepts I–N are layout mockups, not mapped to a shipping engine yet.

### How to pick a combination
- **Primary install flow:** Pick **one** of **A–F** matching your product type (e.g., **B** or **D** for simple desktop/CLI, **E** for dark dev tools, **F** for enterprise MSI, **A** or **C** for multi-role/service/DB).
- **Maintenance flow:** Always pair your primary layout with **G · Maintenance & Recovery Hub** patterns (Repair, Modify, Keep-Data Uninstall by default).
- **Accessibility verification:** Always verify your chosen theme against **H · High Contrast Accessible** semantics (Windows Contrast Themes + keyboard mnemonics + non-color status labels).

### Presenting options to the user
- For a new installer or explicit redesign with no established style, share 2–3 relevant previews using your channel's supported attachment or link mechanism. Do not invent external URLs or expose private local filesystem paths.
- Ask the user to pick a layout before building unless a design is already established. Do **not** compile the application just to show a concept preview.

## Reusable Brand & Semantic Token Schema (Fluent 2 Presets)

Define product appearance once as semantic tokens and reuse across Fresh, Update, Repair, and Uninstall screens (aligned with Windows 11 / WinUI 3 Fluent 2 roles — see [microsoft-platform-standards.md](microsoft-platform-standards.md)):

```json
{
  "schemaVersion": 1,
  "productName": "Example Workspace",
  "publisher": "Example Corp",
  "layout": "fluent-mica-win11",
  "iconIco": "branding/app.ico",
  "iconSizesPx": [16, 32, 48, 256],
  "logoSvg": "branding/logo.svg",
  "typography": {
    "display": "Segoe UI Variable Display, Segoe UI, sans-serif",
    "text": "Segoe UI Variable Text, Segoe UI, sans-serif",
    "mono": "Cascadia Mono, Consolas, monospace"
  },
  "radiusPx": { "window": 8, "card": 8, "control": 4 },
  "themes": {
    "light": {
      "SolidBackgroundFillColorBase": "#F3F6FA",
      "CardBackgroundFillColorDefault": "#FFFFFF",
      "TextFillColorPrimary": "#1A2024",
      "TextFillColorSecondary": "#52606D",
      "ControlStrokeColorDefault": "#C9D3DE",
      "AccentFillColorDefault": "#0067C0",
      "TextOnAccentFillColorPrimary": "#FFFFFF",
      "SystemFillColorSuccess": "#0F7B46",
      "SystemFillColorCaution": "#9A5B00",
      "SystemFillColorCritical": "#B42318"
    },
    "dark": {
      "SolidBackgroundFillColorBase": "#202020",
      "CardBackgroundFillColorDefault": "#2B2B2B",
      "TextFillColorPrimary": "#FFFFFF",
      "TextFillColorSecondary": "#B8C0C8",
      "ControlStrokeColorDefault": "#3D3D3D",
      "AccentFillColorDefault": "#60CDFF",
      "TextOnAccentFillColorPrimary": "#001B29",
      "SystemFillColorSuccess": "#6CCB5F",
      "SystemFillColorCaution": "#FCE100",
      "SystemFillColorCritical": "#FF99A4"
    },
    "highContrast": "system"
  }
}
```

Rules:
- Use **Mica** for opaque desktop-tinted window backdrops (shifting to neutral when unfocused) and reserve **Acrylic** strictly for transient menus/flyouts.
- Ship crisp multi-resolution `.ico` assets (16, 32, 48, and 256 px) plus SVG/vector logos where supported so icons stay sharp on 200% DPI monitors and Windows Explorer/ARP.
- Use neutral surfaces and a single restrained accent color. Avoid noisy full-bleed gradients that reduce legibility or clash with OS dialogs.
- Pair status colors with clear **text labels and icons** (`✓`, `!`, `×`, `[OK]`) — never convey pass/fail/warning through color alone.

## Mapping Concepts (A–H) to Installer Engines

Keep the existing working engine and map the chosen layout natively rather than rewriting the engine:

| Engine | A · Sidebar | B · Compact | C · Summary | D / E · Fluent 2 Light & Dark | F · Enterprise Tree | G · Maintenance | H · High Contrast |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Advanced Installer** | Modern / Graphite / Azure | Surface / App Installer | Serene / Spring | WinUI / Enhanced UI Light & Dark | FeatureTree dialog set | MaintenanceWelcomeDlg | OS system theme brushes |
| **WiX (v5/v7)** | `WixUI_InstallDir` / custom BA | Burn custom BA | Burn chain state BA | Burn WinUI 3 / WPF / WebView2 BA | `WixUI_FeatureTree` | `MaintenanceTypeDlg` | Forced-colors / `SystemColors` |
| **NSIS (v3.08+)** | `MUI2` + sidebar bitmap | Compact `nsDialogs` | Enhanced `InstFiles` list | Custom dark/light skin + `nsDialogs` | `MUI2` Components page | Custom maintenance page | Avoid hardcoded colors; native controls |
| **Inno Setup** | `WizardStyle=modern` | Streamlined modern pages | Pascal status checklist | Modern + dark-aware styles | `Types`/`Components` tree | Dedicated repair/uninstall entry | Native Win32 system palette |
| **Custom Native (Slint/WinUI/WPF)** | Token-driven sidebar | Single-card shell | Stage telemetry shell | Native Mica + Light/Dark tokens | Split tree + disk cost pane | Dedicated maintenance view | `highContrast: system` binding |

## Windows Accessibility, High-DPI & Localization Checklist

### Accessibility (WCAG 2.2 AA + Windows UIA)
- **UI Automation & Narrator:** Every button, input, checkbox, link, and progress bar must expose a clear programmatic name (`AutomationProperties.Name` or native label) and correct control type. Announce wizard page transitions, validation errors, and completion/failure via UIA live regions or headings. Test with **Accessibility Insights for Windows** and Windows **Narrator**.
- **Keyboard-only navigation:** Ensure predictable `Tab` / `Shift+Tab` order matching visual reading flow, visible high-contrast focus rectangles (never suppress them), zero keyboard traps, logical `Enter` (default action) and `Esc` (safe Cancel confirmation), and underlined mnemonics (e.g., `&Back`, `&Next`, `&Install`, `&Cancel`).
- **Contrast & Forced Colors:** Maintain at least **4.5:1** contrast for normal text and **3:1** for large text and interactive UI borders/icons across both Light and Dark themes. Use OS system color brushes or semantic dictionaries so **Windows Contrast Themes** (High Contrast) render legibly instead of disappearing against hardcoded `#FFFFFF`/`#000000` colors.

### High-DPI & Responsive Layout
- Declare **`PerMonitorV2`** DPI awareness in the installer executable manifest (`<dpiAwareness>PerMonitorV2, unaware</dpiAwareness>`) so windows rescale crisply when dragged between 100% and 200% monitors (see Microsoft Learn: [High DPI Desktop Development](https://learn.microsoft.com/windows/win32/hidpi/high-dpi-desktop-application-development-on-windows)).
- Test at **100%, 125%, 150%, and 200%** display scaling and on short work areas (**1280×720** with taskbar visible).
- Pin **Back / Cancel / Next / Finish** in a fixed footer and place step body content inside a **scrollable container** so validation errors never clip or push buttons off-screen. Full operational workspaces may resize cleanly to fill the viewport.

### Localization & RTL
- Allow **30–40% horizontal and vertical text expansion** for translated strings (e.g., German, French, Arabic); avoid fixed pixel widths on buttons and labels.
- Mirror layout direction (`FlowDirection`), navigation sidebar side, directional arrows, and alignment cleanly for **RTL languages** (Arabic, Hebrew).
- Use UTF-8 / Unicode (`Unicode true` in NSIS) and verify English + at least one RTL language when internationalized.
- Show real downloaded/copied **bytes and percentage** when total length is known, and stage label + indeterminate indicator when unknown. Keep Cancel safe and responsive.

## Visual Inspiration & Attribution

- [Advanced Installer Themes Gallery](https://www.advancedinstaller.com/themes.html) · [UI Themes Docs](https://docs.advancedinstaller.com/ui-themes.html) · [Screenshot Gallery](https://www.advancedinstaller.com/gallery.html) · [Enhanced UI & WinUI](https://docs.advancedinstaller.com/enhanced-ui.html)
- Microsoft Learn: [Mica Material](https://learn.microsoft.com/en-us/windows/apps/design/style/mica) · [Apply Mica in Win32](https://learn.microsoft.com/en-us/windows/apps/desktop/modernize/apply-mica)

These are design references only — do **not** copy proprietary assets or require a vendor license to use this skill. Recheck vendor documentation before proposing edition- or version-specific features.
