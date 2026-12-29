#!/usr/bin/env python3
"""Zero-dependency validator for the windows-setup-design Agent Skill repository."""

from __future__ import annotations

from datetime import datetime
import json
import re
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[2]
SKILL_DIR = ROOT / "skills" / "windows-setup-design"
SKILL_MD = SKILL_DIR / "SKILL.md"
REFS_DIR = SKILL_DIR / "references"
ASSETS_DIR = SKILL_DIR / "assets"

MAX_SKILL_LINES = 120
MAX_SKILL_BYTES = 6144
EXPECTED_PNG_SIZE = (1200, 780)
PRESERVED_ORIGINALS = (
    "01-guided-sidebar.png",
    "02-compact-fluent.png",
    "03-operational-summary.png",
)

FORBIDDEN_PATTERNS = [
    (re.compile(r"C:\\Users\\"), "Local Windows user path"),
    (re.compile(r"/Users/"), "Local macOS user path"),
    (re.compile(r"upload to Library", re.I), "Non-portable Library upload phrase"),
    (re.compile(r"our service/DB installer", re.I), "Narrow first-person product phrase"),
    (re.compile(r"Set up Master in product UI", re.I), "Product-specific Master UI phrase"),
    (re.compile(r"Client/Manager endpoint only", re.I), "Product-specific role phrase"),
    (re.compile(r"gho_[A-Za-z0-9]{20,}"), "GitHub token pattern"),
    (re.compile(r"BEGIN (RSA|EC|OPENSSH|PRIVATE) KEY"), "Private key material"),
]

ALLOWED_SKILL_EXTENSIONS = {".md", ".png", ".html", ".ps1", ".wxs", ".iss", ".nsi"}
HEX64_RE = re.compile(r"^[0-9A-Fa-f]{64}$")
HEX128_RE = re.compile(r"^[0-9A-Fa-f]{128}$")
FENCE_RE = re.compile(r"```([A-Za-z0-9_-]*)\s*\r?\n(.*?)\r?\n```", re.S)
LINK_RE = re.compile(r"!?\[[^\]]*\]\(([^)]+)\)")


def heading_slugs(md_text: str) -> set[str]:
    slugs: set[str] = set()
    in_code = False
    for line in md_text.splitlines():
        if line.lstrip().startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        m = re.match(r"^#{1,6}\s+(.+?)\s*$", line)
        if m:
            h = m.group(1).lower()
            h = re.sub(r"[^\w\s-]", "", h)
            h = re.sub(r"\s+", "-", h.strip())
            slugs.add(h)
    return slugs


def png_dimensions(path: Path) -> tuple[int, int]:
    data = path.read_bytes()
    if len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError(f"Not a valid PNG with IHDR header: {path.name}")
    width, height = struct.unpack(">II", data[16:24])
    return width, height


def validate_frontmatter(errors: list[str]) -> str:
    raw = SKILL_MD.read_bytes()
    text = raw.decode("utf-8")
    lines = text.splitlines()
    if len(lines) > MAX_SKILL_LINES:
        errors.append(f"SKILL.md too long: {len(lines)} lines (max {MAX_SKILL_LINES})")
    if len(raw) > MAX_SKILL_BYTES:
        errors.append(f"SKILL.md too large: {len(raw)} bytes (max {MAX_SKILL_BYTES})")

    m = re.match(r"^---\r?\n(.*?)\r?\n---", text, re.S)
    if not m:
        errors.append("SKILL.md missing YAML frontmatter delimiters")
        return text

    fm = m.group(1)
    name_m = re.search(r"^name:\s*(.+)$", fm, re.M)
    desc_m = re.search(r"^description:\s*(.+)$", fm, re.M)
    if not name_m or name_m.group(1).strip() != SKILL_DIR.name:
        errors.append(f"SKILL.md frontmatter name must match folder '{SKILL_DIR.name}'")
    if not desc_m or len(desc_m.group(1).strip()) < 20:
        errors.append("SKILL.md frontmatter description missing or too short")
    print(f"SKILL.md: {len(lines)} lines, {len(raw)} bytes, frontmatter OK")
    return text


def validate_links(md_files: list[Path], errors: list[str]) -> None:
    total = 0
    external = 0
    slug_cache: dict[Path, set[str]] = {}
    for md in md_files:
        text = md.read_text(encoding="utf-8")
        slug_cache[md] = heading_slugs(text)

    for md in md_files:
        rel = md.relative_to(ROOT).as_posix()
        text = md.read_text(encoding="utf-8")
        no_code = re.sub(r"```.*?```", "", text, flags=re.S)
        for m in LINK_RE.finditer(no_code):
            target = m.group(1).strip().split()[0].strip("<>")
            total += 1
            if target.startswith(("http://", "https://", "mailto:")):
                external += 1
                continue
            if target.startswith("#"):
                anchor = target[1:].lower()
                if anchor not in slug_cache[md]:
                    errors.append(f"Broken same-file anchor in {rel}: {target}")
                continue
            path_part, _, frag = target.partition("#")
            resolved = (md.parent / path_part).resolve()
            if not resolved.exists():
                errors.append(f"Broken relative link in {rel}: {target}")
            elif frag and resolved.suffix == ".md":
                if frag.lower() not in slug_cache.get(resolved, heading_slugs(resolved.read_text(encoding="utf-8"))):
                    errors.append(f"Broken cross-file anchor in {rel}: {target}")
    print(f"Links checked across {len(md_files)} Markdown files: {total} ({external} external, {total - external} relative/anchor)")


def validate_assets_and_refs(skill_text: str, errors: list[str]) -> None:
    refs = sorted(REFS_DIR.glob("*.md"))
    for ref in refs:
        if f"references/{ref.name}" not in skill_text:
            errors.append(f"Reference not linked from SKILL.md: {ref.name}")
    print(f"References linked from SKILL.md: {len(refs)} ({', '.join(r.name for r in refs)})")

    themes_text = (REFS_DIR / "themes.md").read_text(encoding="utf-8")
    readme_text = (ROOT / "README.md").read_text(encoding="utf-8")
    pngs = sorted(ASSETS_DIR.glob("*.png"))
    for required in PRESERVED_ORIGINALS:
        if not (ASSETS_DIR / required).exists():
            errors.append(f"Preserved original theme missing: {required}")
    for png in pngs:
        try:
            w, h = png_dimensions(png)
            if (w, h) != EXPECTED_PNG_SIZE:
                errors.append(f"PNG {png.name} has dimensions {w}x{h}, expected {EXPECTED_PNG_SIZE[0]}x{EXPECTED_PNG_SIZE[1]}")
        except ValueError as exc:
            errors.append(str(exc))
        if png.name not in themes_text:
            errors.append(f"PNG not referenced in themes.md: {png.name}")
        if png.name not in readme_text:
            errors.append(f"PNG not referenced in README.md: {png.name}")
    print(f"PNG assets validated: {len(pngs)} (all expected {EXPECTED_PNG_SIZE[0]}x{EXPECTED_PNG_SIZE[1]})")


def validate_xml(body: str | bytes, rel: str, errors: list[str]) -> None:
    try:
        root = ET.fromstring(body)
    except ET.ParseError as exc:
        errors.append(f"Invalid XML in {rel}: {exc}")
        return

    for node in root.iter():
        tag = node.tag.rsplit("}", 1)[-1]
        attrs = node.attrib
        if tag == "RemotePayload":
            errors.append(f"Obsolete WiX RemotePayload in {rel}, use ExePackagePayload")
        elif tag == "ExePackage":
            for name in ("InstallCommand", "UninstallCommand", "RepairCommand"):
                if name in attrs:
                    errors.append(f"Obsolete WiX {name} in {rel}")
            children = node.findall("{*}ExePackagePayload")
            if len(children) > 1:
                errors.append(f"Multiple ExePackagePayload children in {rel}")
            if children:
                for name in ("SourceFile", "Name", "DownloadUrl", "Compressed"):
                    if name in attrs:
                        errors.append(f"ExePackage conflicts with child payload: {name} in {rel}")
            elif not (attrs.get("Name") or attrs.get("SourceFile")):
                errors.append(f"ExePackage requires Name, SourceFile or a payload in {rel}")
        elif tag == "ExePackagePayload":
            if "Hash" in attrs:
                if not HEX128_RE.fullmatch(attrs["Hash"]):
                    errors.append(f"Expected 128 hex digits for SHA-512 Hash in {rel}")
                for name in ("Name", "DownloadUrl", "Size"):
                    if not attrs.get(name, "").strip():
                        errors.append(f"ExePackagePayload with Hash requires {name} in {rel}")
                if "SourceFile" in attrs:
                    errors.append(f"SourceFile conflicts with Hash in {rel}")
                if "Size" in attrs and not re.fullmatch("[0-9]+", attrs["Size"]):
                    errors.append(f"Invalid remote Size in {rel}")
            else:
                if not (attrs.get("Name") or attrs.get("SourceFile")):
                    errors.append(f"ExePackagePayload requires Name or SourceFile in {rel}")
                for name in ("Size", "Version", "ProductName", "Description"):
                    if name in attrs:
                        errors.append(f"ExePackagePayload {name} requires Hash in {rel}")


def validate_manifest(data: object, rel: str, errors: list[str]) -> None:
    numbers = {"schema_version", "release_sequence", "size_bytes"}
    strings = {"key_id", "product_id", "channel", "version", "arch", "expires_at",
               "url", "sha256", "expected_signer_subject"}
    optional = {"published_at", "min_supported_version", "package_type", "release_notes_url"}
    if (not isinstance(data, dict) or set(data) - numbers - strings - optional
            or any(type(data.get(k)) is not int or data[k] <= 0 for k in numbers)
            or any(not isinstance(data.get(k), str) or not data[k].strip()
                   for k in strings | (optional & data.keys()))):
        errors.append(f"Invalid manifest fields or types in {rel}")
        return
    if (data["schema_version"] != 1 or not HEX64_RE.fullmatch(data["sha256"])
            or data["size_bytes"] > 2**30 or data.get("package_type", "full") != "full"):
        errors.append(f"Invalid manifest schema, hash, size or package type in {rel}")
    for key in ("expires_at", "published_at"):
        if key in data:
            try:
                datetime.strptime(data[key], "%Y-%m-%dT%H:%M:%SZ")
            except ValueError:
                errors.append(f"Invalid manifest {key} in {rel}")
    for key, host in (("url", "downloads.example.com"), ("release_notes_url", "example.com")):
        if key in data:
            try:
                url = urlsplit(data[key])
                if (url.scheme != "https" or url.netloc != host or url.fragment
                        or re.search(r"[\\\s\x00-\x1f]", data[key])):
                    raise ValueError
            except ValueError:
                errors.append(f"Unsafe manifest {key} in {rel}")


def unique_fields(pairs: list[tuple]) -> dict:
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("duplicate JSON field")
    return result


def validate_code_examples(md_files: list[Path], errors: list[str]) -> None:
    json_count = 0
    sources = sorted(ROOT.rglob("*.wxs"))
    for source in sources:
        validate_xml(source.read_bytes(), source.relative_to(ROOT).as_posix(), errors)
    xml_count = len(sources)
    yaml_count = 0

    for md in md_files:
        rel = md.relative_to(ROOT).as_posix()
        text = md.read_text(encoding="utf-8")
        for lang, body in FENCE_RE.findall(text):
            lang = lang.lower()
            if lang == "json":
                json_count += 1
                try:
                    data = json.loads(body, object_pairs_hook=unique_fields)
                except ValueError as exc:
                    errors.append(f"Invalid JSON block in {rel}: {exc}")
                    continue
                if rel.endswith("themes.md") and "themes" in data:
                    for req in ("schemaVersion", "productName", "publisher", "layout", "themes"):
                        if req not in data:
                            errors.append(f"Brand token JSON in {rel} missing '{req}'")
                if rel.endswith("updater.md"):
                    validate_manifest(data, rel, errors)

            elif lang in ("xml", "wxs"):
                xml_count += 1
                validate_xml(body, rel, errors)

            elif lang == "yaml":
                yaml_count += 1
                if "PackageIdentifier:" in body:
                    if "$schema=https://aka.ms/winget-manifest.installer.1.28.0.schema.json" not in body:
                        errors.append(f"WinGet installer YAML in {rel} missing 1.28.0 schema header")
                    for req in ("PackageIdentifier:", "PackageVersion:", "Installers:", "ManifestType: installer", "ManifestVersion: 1.28.0"):
                        if req not in body:
                            errors.append(f"WinGet installer YAML in {rel} missing '{req}'")
                    sha_m = re.search(r"InstallerSha256:\s*(\S+)", body)
                    if not sha_m or not HEX64_RE.match(sha_m.group(1)):
                        errors.append(f"WinGet InstallerSha256 in {rel} must be 64 hex chars")

    print(f"Code examples validated: {json_count} JSON, {xml_count} XML/WiX, {yaml_count} YAML/WinGet")


def validate_purity_and_hygiene(md_files: list[Path], errors: list[str]) -> None:
    for item in SKILL_DIR.rglob("*"):
        if item.is_file() and item.suffix.lower() not in ALLOWED_SKILL_EXTENSIONS:
            errors.append(f"Unexpected non-doc/asset file inside skill directory: {item.relative_to(ROOT).as_posix()}")

    for md in md_files:
        rel = md.relative_to(ROOT).as_posix()
        text = md.read_text(encoding="utf-8")
        for pat, label in FORBIDDEN_PATTERNS:
            if pat.search(text):
                errors.append(f"Hygiene issue [{label}] in {rel}")


def main() -> int:
    errors: list[str] = []
    md_files = sorted(p for p in ROOT.rglob("*.md") if ".git" not in p.parts)
    skill_text = validate_frontmatter(errors)
    validate_links(md_files, errors)
    validate_assets_and_refs(skill_text, errors)
    validate_code_examples(md_files, errors)
    validate_purity_and_hygiene(md_files, errors)

    if errors:
        print(f"\nVALIDATION FAILED ({len(errors)} errors):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\nALL VALIDATION CHECKS PASSED (0 errors)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
