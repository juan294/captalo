"""Scripts/shell-audit: verify build settings and built app contents."""
import plistlib
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class ShellAuditTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for folder in ("Scripts", "Captalo/Services/OCR", "Captalo.xcodeproj", "Packages/CaptaloOCR/Sources/CaptaloOCR"):
            (self.root / folder).mkdir(parents=True)
        shutil.copy(ROOT / "Scripts" / "shell-audit", self.root / "Scripts" / "shell-audit")
        self.products = self.root / ".local/build/DerivedData/Build/Products"
        for config in ("Debug", "Release"):
            contents = self.products / config / "Captalo.app/Contents"
            (contents / "MacOS").mkdir(parents=True)
            (contents / "Info.plist").write_bytes(plistlib.dumps({"LSUIElement": True}))
            (contents / "MacOS/Captalo").write_bytes(b"\0clean fixture binary\0")

    def audit(self, setting=""):
        (self.root / "Captalo.xcodeproj" / "project.pbxproj").write_text(f"\t\t\t\t{setting}\n")
        return subprocess.run([str(self.root / "Scripts" / "shell-audit")], capture_output=True, text=True)

    def test_no_is_accepted(self):
        for setting in ("ENABLE_OUTGOING_NETWORK_CONNECTIONS = NO;", 'ENABLE_OUTGOING_NETWORK_CONNECTIONS = "NO";'):
            result = self.audit(setting)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_any_other_value_or_spelling_is_refused(self):
        for setting in (
                "ENABLE_OUTGOING_NETWORK_CONNECTIONS = YES;", 'ENABLE_OUTGOING_NETWORK_CONNECTIONS = "YES";',
                '"ENABLE_OUTGOING_NETWORK_CONNECTIONS[sdk=macosx*]" = YES;',
                "ENABLE_INCOMING_NETWORK_CONNECTIONS = YES;", "ENABLE_OUTGOING_NETWORK_CONNECTIONS = 1;",
                'ENABLE_OUTGOING_NETWORK_CONNECTIONS = "$(NETWORK)";'):
            with self.subTest(setting=setting):
                result = self.audit(setting)
                self.assertEqual(result.returncode, 1)
                self.assertIn("NETWORK_CONNECTIONS", result.stderr)

    def test_test_bundle_is_refused_in_each_shared_build(self):
        for config in ("Debug", "Release"):
            with self.subTest(config=config):
                app = self.products / config / "Captalo.app"
                bundle = app / "Contents/PlugIns/Example.xctest"
                bundle.mkdir(parents=True)
                result = self.audit()
                self.assertEqual(result.returncode, 1)
                self.assertIn(str(bundle), result.stderr)
                self.assertIn(f"remove {app} and build again", result.stderr)
                bundle.rmdir()

    def test_test_host_marker_is_debug_only(self):
        for config in ("Debug", "Release"):
            with self.subTest(config=config):
                binary = self.products / config / "Captalo.app/Contents/MacOS/Captalo"
                binary.write_bytes(b"\0XCTestConfigurationFilePath\0")
                result = self.audit()
                if config == "Debug":
                    self.assertEqual(result.returncode, 0, result.stderr)
                else:
                    self.assertEqual(result.returncode, 1)
                    self.assertIn("XCTestConfigurationFilePath", result.stderr)

    def test_missing_release_executable_fails_inspection(self):
        binary = self.products / "Release/Captalo.app/Contents/MacOS/Captalo"
        binary.unlink()
        result = self.audit()
        self.assertEqual(result.returncode, 1)
        self.assertIn(str(binary), result.stderr)

    def test_entitlements_file_is_refused(self):
        (self.root / "Captalo" / "Captalo.entitlements").write_text("<key>com.apple.security.network.client</key>")
        result = self.audit("")
        self.assertEqual(result.returncode, 1)
        self.assertIn("Captalo.entitlements", result.stderr)


if __name__ == "__main__":
    unittest.main()
