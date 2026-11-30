"""Exercise generation, deterministic output and read-only drift rejection."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("brand_assets.py")


class BrandAssetsTest(unittest.TestCase):
    def test_generated_assets_repeat_and_check_rejects_missing_or_stale_files(self):
        with tempfile.TemporaryDirectory(prefix="anyq-brand-contract-") as temporary:
            output = Path(temporary)

            def run(*arguments):
                return subprocess.run(
                    [sys.executable, str(SCRIPT), "--output", str(output), *arguments],
                    capture_output=True,
                    text=True,
                    check=False,
                )

            def snapshot():
                return {
                    path.relative_to(output): path.read_bytes()
                    for path in output.rglob("*")
                    if path.is_file()
                }

            generated = run()
            self.assertEqual(generated.returncode, 0, generated.stderr)
            original = snapshot()
            verified = run("--check")
            self.assertEqual(verified.returncode, 0, verified.stderr)

            (output / "website/favicon.svg").write_text("stale")
            (output / "apps/desktop/icons/tray/24x24-template.png").unlink()
            changed = snapshot()

            rejected = run("--check")

            self.assertNotEqual(rejected.returncode, 0)
            self.assertIn("Stale brand asset: website/favicon.svg", rejected.stderr)
            self.assertIn("Missing brand asset:", rejected.stderr)
            self.assertEqual(snapshot(), changed)

            repeated = run()

            self.assertEqual(repeated.returncode, 0, repeated.stderr)
            self.assertEqual(snapshot(), original)


if __name__ == "__main__":
    unittest.main()
