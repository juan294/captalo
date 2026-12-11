import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
FIXTURES = Path(__file__).parent / "fixtures/app-test-report"


class AppTestReportTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.temp = Path(temp.name)
        self.bundle = self.temp / "app-debug.xcresult"
        self.bundle.mkdir()
        self.output = self.temp / "app-debug-summary.json"
        for name in ("summary.json", "coverage.json", "metadata.json"):
            shutil.copyfile(FIXTURES / name, self.bundle / name)

        # Stand in for Xcode's two readers at the process boundary.
        tool = self.temp / "xcrun"
        tool.write_text(
            '#!/bin/sh\n'
            'case "$*" in\n'
            '  "xcresulttool get test-results summary --path $6") cat "$6/summary.json" ;;\n'
            '  "xccov view --report --only-targets --json $6") cat "$6/coverage.json" ;;\n'
            '  "xcresulttool metadata get --path $5") cat "$5/metadata.json" ;;\n'
            '  *) echo "unexpected xcrun arguments: $*" >&2; exit 2 ;;\n'
            'esac\n'
        )
        tool.chmod(0o755)
        self.env = {**os.environ, "PATH": f"{self.temp}:{os.environ['PATH']}"}

    def report(self):
        return subprocess.run(
            [ROOT / "Scripts/app-test-report", self.bundle.name, "--summary", self.output],
            env=self.env, cwd=self.temp, capture_output=True, text=True,
        )

    def assert_rejected(self, reason):
        self.output.write_text('{"result": "old pass"}')
        result = self.report()
        self.assertEqual(result.returncode, 1, result)
        self.assertIn(str(self.bundle.resolve()), result.stderr)
        self.assertIn(reason, result.stderr)
        self.assertFalse(self.output.exists(), "a failed run left a passing summary")

    def test_pass_records_counts_commit_and_app_coverage(self):
        result = self.report()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "app-test-report: 3 passed, coverage 92.9% (Captalo.app)")
        summary = json.loads(self.output.read_text())
        self.assertEqual(summary["counts"], {
            "totalTestCount": 3, "passedTests": 3, "failedTests": 0,
            "skippedTests": 0, "expectedFailures": 0,
        })
        self.assertEqual(summary["coverage"], {"target": "Captalo.app", "lineCoverage": 13 / 14})
        self.assertEqual(summary["xcresult"], str(self.bundle.resolve()))
        self.assertIs(summary["dirty"], False)
        # The copied bundle came from a different revision than this checkout.
        self.assertEqual(summary["commit"], "0123456789abcdef0123456789abcdef01234567")

    def test_dirty_and_legacy_results_keep_their_recorded_provenance(self):
        metadata = self.bundle / "metadata.json"
        original = json.loads(metadata.read_text())
        source = original["externalLocations"][0]
        for description, dirty in (("dirty=true", True), (None, None)):
            with self.subTest(description=description):
                if description is None:
                    source.pop("description", None)
                else:
                    source["description"] = description
                metadata.write_text(json.dumps(original))
                result = self.report()
                self.assertEqual(result.returncode, 0, result.stderr)
                summary = json.loads(self.output.read_text())
                self.assertEqual(summary["commit"], "0123456789abcdef0123456789abcdef01234567")
                self.assertIs(summary["dirty"], dirty)

        source["description"] = "dirty=invalid"
        metadata.write_text(json.dumps(original))
        self.assert_rejected("dirty")

    def test_invalid_git_index_cannot_mark_a_run_clean(self):
        index = self.temp / "invalid-index"
        index.write_text("invalid")
        result = subprocess.run(
            ["make", "-n", "test-app"], cwd=ROOT, capture_output=True, text=True,
            env={**os.environ, "GIT_INDEX_FILE": str(index)},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("--description 'dirty=null'", result.stdout)

    def test_missing_or_ambiguous_source_commit(self):
        metadata = self.bundle / "metadata.json"
        source = json.loads(metadata.read_text())["externalLocations"][0]
        for locations in ([], [source, source], [{**source, "link": "invalid"}]):
            with self.subTest(locations=locations):
                metadata.write_text(json.dumps({"externalLocations": locations}))
                self.assert_rejected("source commit")

    def test_failing_and_malformed_summaries(self):
        original = json.loads((FIXTURES / "summary.json").read_text())
        cases = [
            ({"totalTestCount": 0, "passedTests": 0}, "totalTestCount"),
            ({"failedTests": 1, "passedTests": 2}, "failedTests"),
            ({"skippedTests": 1, "passedTests": 2}, "skippedTests"),
            ({"expectedFailures": 1}, "expectedFailures"),
            ({"result": "Failed"}, "Failed"),
            ({"passedTests": 1}, "passedTests"),
            ({"skippedTests": "0"}, "skippedTests"),
            ({"failedTests": False}, "failedTests"),
        ]
        for changes, reason in cases:
            with self.subTest(changes=changes):
                (self.bundle / "summary.json").write_text(json.dumps({**original, **changes}))
                self.assert_rejected(reason)
        del original["expectedFailures"]
        (self.bundle / "summary.json").write_text(json.dumps(original))
        self.assert_rejected("expectedFailures")

    def test_missing_bundle(self):
        shutil.rmtree(self.bundle)
        self.assert_rejected("bundle")

    def test_unreadable_tool_input_reports_tool_error(self):
        (self.bundle / "coverage.json").unlink()
        self.assert_rejected("coverage.json")

    def test_bad_json(self):
        (self.bundle / "summary.json").write_text("{")
        self.assert_rejected("xcresulttool")

    def test_missing_app_coverage(self):
        (self.bundle / "coverage.json").write_text('[{"name":"CaptaloTests.xctest","lineCoverage":1}]')
        self.assert_rejected("Captalo.app")

    def test_invalid_line_coverage(self):
        for value in (None, True, 1.01, -1):
            with self.subTest(value=value):
                (self.bundle / "coverage.json").write_text(json.dumps([{"name": "Captalo.app", "lineCoverage": value}]))
                self.assert_rejected("lineCoverage")
