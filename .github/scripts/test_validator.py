"""Exercise the real CLI in a private copy, including CI file discovery."""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VALIDATOR = Path(".github/scripts/validate_skill.py")
BAD = """<Wix xmlns="http://wixtoolset.org/schemas/v4/wxs">
<Bundle><Chain><ExePackage InstallCommand="/quiet"><RemotePayload />
</ExePackage></Chain></Bundle></Wix>"""
REMOTE = ('Name="setup.exe" DownloadUrl="https://downloads.example.com/setup.exe" '
          'Size="123" Hash="' + "a" * 128 + '" Version="1.2.3.4"')


class ValidatorTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        shutil.copytree(ROOT / ".github", self.root / ".github")
        shutil.copytree(ROOT / "skills", self.root / "skills")
        shutil.copy(ROOT / "LICENSE", self.root)
        for doc in ROOT.glob("*.md"):
            shutil.copy(doc, self.root)
        self.skill = self.root / "skills/windows-setup-design"
        self.fixture = self.skill / "examples/wix/Fixture.wxs"

    def check(self, *errors):
        result = subprocess.run([sys.executable, str(self.root / VALIDATOR)],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, int(bool(errors)), result.stderr)
        for message in errors:
            self.assertIn(message, result.stderr)

    def test_namespace(self):
        for fenced in (False, True):
            path = self.root / "fixture.md" if fenced else self.fixture
            def save(xml):
                text = "```xml\n" + xml + "\n```" if fenced else xml
                path.write_text(text, encoding="utf8")
            save(BAD)
            self.check("InstallCommand", "RemotePayload", path.name)
            save(BAD.replace("InstallCommand", "InstallArguments").replace(
                "<RemotePayload />", f"<ExePackagePayload {REMOTE} />"))
            self.check()
            path.unlink()

    def test_payload(self):
        def save(attrs, parent=""):
            self.fixture.write_text(
                f'<w:ExePackage xmlns:w="http://wixtoolset.org/schemas/v4/wxs" {parent}>'
                f'<w:ExePackagePayload {attrs}/></w:ExePackage>', encoding="utf8")
        save('SourceFile="local.exe" Version="1.0"')
        self.check("Version")
        save('SourceFile="local.exe"')
        self.check()
        save('Hash="bad" SourceFile="local.exe"')
        self.check("Name", "DownloadUrl", "Size", "SourceFile", "SHA-512")
        for attr in ("SourceFile", "Name", "DownloadUrl", "Compressed"):
            save(REMOTE, f'{attr}="x"')
            self.check(attr)
        save("<")
        self.check("Invalid XML")

    def test_feed(self):
        path = self.skill / "references/updater.md"
        original = path.read_text(encoding="utf8")
        for old, new in [('"product_id"', '"command"'), ('"url"', '"arguments"'),
                         ('"https://downloads.', '"http://downloads.'),
                         ('"release_sequence": 42', '"release_sequence": true')]:
            path.write_text(original.replace(old, new), encoding="utf8")
            self.check("manifest")
        path.write_text(original.replace('"schema_version": 1,', '"schema_version": 1,' * 2),
                        encoding="utf8")
        self.check("duplicate JSON field")


if __name__ == "__main__":
    unittest.main()
