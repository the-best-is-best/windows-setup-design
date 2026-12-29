# Themes, Branding, Accessibility, DPI & Localization

Choose the visual layout **before** writing installer UI code or compiling product binaries. Keep themes strictly visual: appearance tokens must never change privilege level, lifecycle behavior, or security checks.

## Visual Concept Catalog

These are original illustrative mockups for selecting layout shape, not screenshots of a shipping installer. Adapt icons, colors, product name, and publisher to the target product.

| Concept | Best for | Preview |
| --- | --- | --- |
| **A · Guided sidebar** (Modern/Graphite-inspired) | Multi-step setup with roles, target location, network settings, or optional components | ![Guided sidebar](../assets/01-guided-sidebar.png) |
| **B · Compact Fluent** (Surface/App Installer-inspired) | Small desktop apps or CLI tools with 1–3 simple choices (Recommended vs Custom) | ![Compact Fluent](../assets/02-compact-fluent.png) |
| **C · Operational summary** (Serene/Spring-inspired) | Service, runtime, and database-heavy installs needing clear status rows and real download/commissioning progress | ![Operational summary](../assets/03-operational-summary.png) |

Direct asset links (relative to this file):
- [01-guided-sidebar.png](../assets/01-guided-sidebar.png)
- [02-compact-fluent.png](../assets/02-compact-fluent.png)
- [03-operational-summary.png](../assets/03-operational-summary.png)

### Presenting options to the user
- For a new installer or explicit redesign with no established style, share 2–3 relevant previews using your channel's supported attachment or link mechanism. Do not invent external URLs or expose private local filesystem paths.
- Ask the user to pick a layout before building unless a design is already established. Do **not** compile the application just to show a concept preview.

## Reusable Brand & Theme Token Schema

Define product appearance once as declarative tokens and reuse it across Fresh, Update, Repair, and Uninstall screens:

```json
{
  "productName": "Example Workspace",
  "publisher": "Example Corp",
  "layout": "guided-sidebar",
  "iconIco": "branding/app.ico",
  "iconSizesPx": [16, 32, 48, 256],
  "logoSvg": "branding/logo.svg",
  "tokens": {
    "surface": "#FFFFFF",
    "surfaceSubtle": "#F5F7F6",
    "textPrimary": "#1A2024",
    "textSecondary": "#4A5560",
    "border": "#D2D9DE",
    "accent": "#156C50",
    "accentHover": "#10553F",
    "onAccent": "#FFFFFF",
    "success": "#156C50",
    "warning": "#9A5B00",
    "danger": "#B42318"
  },
  "highContrastMode": "system"
}
```

Rules:
- Ship crisp multi-resolution `.ico` assets (16, 32, 48, and 256 px) plus SVG/vector logos where supported so icons stay sharp on 200% DPI monitors and Windows Explorer/ARP.
- Use neutral surfaces and a single restrained accent color. Avoid noisy full-bleed gradients that reduce legibility or clash with OS dialogs.
- Pair status colors with clear **text labels and icons** (`✓`, `!`, `×`) — never convey pass/fail/warning through color alone.

## Mapping Concepts to Installer Engines

Keep the existing working engine and map the chosen layout natively rather than rewriting the engine:

| Engine | Concept A (Guided sidebar) | Concept B (Compact Fluent) | Concept C (Operational summary) |
| --- | --- | --- | --- |
| **Advanced Installer** | Modern / Graphite / Azure themes | Surface / App Installer / WinUI rendering | Serene / Spring / Enhanced UI custom progress |
| **WiX (v4/v5)** | `WixUI_InstallDir` / `WixUI_FeatureTree` with custom banner/dialog bitmaps | Burn custom Bootstrapper Application (WPF/WinUI/HTML) | Burn custom BA displaying per-package chain state & bytes |
| **NSIS (v3.08+)** | `MUI2` wizard pages + custom sidebar bitmap | Custom `nsDialogs` compact welcome + options page | `MUI2` `InstFiles` enhanced with structured status list |
| **Inno Setup** | `WizardStyle=modern` + `WizardImageFile` | Compact `WizardStyle=modern` with streamlined pages | Custom Pascal status checklist on `wpInstalling` page |
| **Custom Native (Slint/WinUI/WPF)** | Direct token-driven shell with pinned footer | Direct single-card shell | Direct stage-list shell with real transfer telemetry |

## Windows Accessibility, High-DPI & Localization Checklist

### Accessibility (WCAG 2.2 AA + Windows UIA)
- **UI Automation & Narrator:** Every button, input, checkbox, link, and progress bar must expose a clear programmatic name (`AutomationProperties.Name` or native label) and correct control type. Announce wizard page transitions, validation errors, and completion/failure via UIA live regions or headings. Test with **Accessibility Insights for Windows** and Windows **Narrator**.
- **Keyboard-only navigation:** Ensure predictable `Tab` / `Shift+Tab` order matching visual reading flow, visible high-contrast focus rectangles (never suppress them), zero keyboard traps, logical `Enter` (default action) and `Esc` (safe Cancel confirmation), and underlined mnemonics (e.g., `&Back`, `&Next`, `&Install`, `&Cancel`).
- **Contrast & Forced Colors:** Maintain at least **4.5:1** contrast for normal text and **3:1** for large text and interactive UI borders/icons. Use OS system color brushes or semantic dictionaries so **Windows Contrast Themes** (High Contrast) render legibly instead of disappearing against hardcoded `#FFFFFF`/`#000000` colors.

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

- [Advanced Installer Themes Gallery](https://www.advancedinstaller.com/themes.html)
- [Advanced Installer UI Themes Documentation](https://docs.advancedinstaller.com/ui-themes.html)
- [Advanced Installer UI Screenshot Gallery](https://www.advancedinstaller.com/gallery.html)
- [Advanced Installer Enhanced UI & WinUI](https://docs.advancedinstaller.com/enhanced-ui.html)

Official Advanced Installer themes include Modern, Graphite, Serene, Spring, Surface, Classic, Azure, and Light variations, plus App Installer and WinUI rendering. These are visual reference inspirations only — do **not** copy proprietary assets or require a vendor license to use this skill. Recheck vendor documentation before proposing edition- or version-specific features.
