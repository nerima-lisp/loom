from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[2] / "scripts/check-test-summary.py"


class CheckTestSummaryTests(unittest.TestCase):
    def run_check(self, log):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "loom-test.log"
            path.write_text(log)
            return subprocess.run(
                [sys.executable, "-B", str(SCRIPT), str(path)],
                capture_output=True,
                text=True,
            ).returncode

    def test_accepts_only_a_clean_summary(self):
        clean = "[PASS] a (0.001s)\n2360 passed, 0 skipped, 0 todo, 0 failed, 0 errored, 2360 total\n"
        self.assertEqual(self.run_check(clean), 0)

    def test_rejects_unclean_or_missing_summaries(self):
        for log in (
            "2359 passed, 1 skipped, 0 todo, 0 failed, 0 errored, 2360 total\n",
            "2360 passed, 0 skipped, 1 todo, 0 failed, 0 errored, 2361 total\n",
            "2359 passed, 0 skipped, 0 todo, 1 failed, 0 errored, 2360 total\n",
            "2359 passed, 0 skipped, 0 todo, 0 failed, 1 errored, 2360 total\n",
            "0 passed, 0 skipped, 0 todo, 0 failed, 0 errored, 0 total\n",
            "[PASS] a (0.001s)\n",
        ):
            with self.subTest(log=log):
                self.assertEqual(self.run_check(log), 1)


if __name__ == "__main__":
    unittest.main()
