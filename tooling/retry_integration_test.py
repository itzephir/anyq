"""Verify retry behavior through the runner's real command-line boundary."""

import json
import os
import signal
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

RUNNER = Path(__file__).with_name("retry_integration.py")
CHILD = """
import json
import os
import signal
import sys
from pathlib import Path

record = Path('attempts.json')
attempts = json.loads(record.read_text()) if record.exists() else []
statuses = json.loads(sys.argv[1])
status = statuses[min(len(attempts), len(statuses) - 1)]
attempts.append({
    'arguments': sys.argv[2:],
    'environment': os.environ['ANYQ_RETRY_FIXTURE'],
    'cwd': str(Path.cwd()),
    'fresh_output': not Path('evidence').exists(),
})
record.write_text(json.dumps(attempts))
Path('evidence').mkdir(exist_ok=True)
Path('evidence/stage.txt').write_text(str(len(attempts)))
print(f'child stdout {len(attempts)}', flush=True)
print(f'child stderr {len(attempts)}', file=sys.stderr, flush=True)
if status < 0:
    os.kill(os.getpid(), -status)
if os.name == 'nt' and status == 0xC000013A:
    import ctypes
    ctypes.windll.kernel32.ExitProcess(status)
sys.exit(status)
"""


class RetryIntegrationTests(unittest.TestCase):
    def run_command(self, statuses, *arguments, artifacts=False):
        with tempfile.TemporaryDirectory(prefix="anyq-retry-") as directory:
            result = subprocess.run(
                [
                    sys.executable,
                    str(RUNNER),
                    *(["--artifacts", "evidence"] if artifacts else []),
                    "--",
                    sys.executable,
                    "-c",
                    CHILD,
                    json.dumps(statuses),
                    *arguments,
                ],
                cwd=directory,
                env=os.environ | {"ANYQ_RETRY_FIXTURE": "inherited value"},
                capture_output=True,
                text=True,
                timeout=30,
            )
            attempts = json.loads((Path(directory) / "attempts.json").read_text())
            evidence = {
                str(path.parent.name): path.read_text()
                for path in Path(directory).glob("evidence*/stage.txt")
            }

            for attempt in attempts:
                self.assertEqual(attempt["arguments"], list(arguments))
                self.assertEqual(attempt["environment"], "inherited value")
                self.assertTrue(Path(attempt["cwd"]).samefile(directory))

            return result, attempts, evidence

    def test_first_success_preserves_command_context_and_output(self):
        arguments = ("argument with spaces", '--flag="quoted"', "$(literal); & *")

        result, attempts, _ = self.run_command([0], *arguments)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(attempts), 1)
        self.assertIn("Integration attempt 1/3:", result.stdout)
        self.assertIn("child stdout 1", result.stdout)
        self.assertIn("child stderr 1", result.stderr)

    def test_stops_on_second_or_third_success(self):
        for statuses in ([7, 0], [7, 8, 0]):
            with self.subTest(statuses=statuses):
                result, attempts, _ = self.run_command(statuses)

                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(len(attempts), len(statuses))
                for attempt in range(1, len(statuses) + 1):
                    self.assertIn(f"Integration attempt {attempt}/3:", result.stdout)
                    self.assertIn(f"child stdout {attempt}", result.stdout)
                    self.assertIn(f"child stderr {attempt}", result.stderr)

    def test_three_failures_preserve_last_status_without_fourth_attempt(self):
        result, attempts, _ = self.run_command([7, 8, 9, 0])

        self.assertEqual(result.returncode, 9, result.stderr)
        self.assertEqual(len(attempts), 3)
        self.assertIn("Integration attempt 3 failed with exit code 9", result.stdout)
        self.assertNotIn("Integration attempt 4/", result.stdout)

    def test_interruption_status_does_not_retry(self):
        statuses = [130, 143]
        if os.name == "nt":
            statuses.append(0xC000013A)
        else:
            statuses.extend([-signal.SIGINT, -signal.SIGTERM])

        for status in statuses:
            with self.subTest(status=status):
                result, attempts, _ = self.run_command([status, 0])

                expected = 130 if status == 0xC000013A else status
                if status < 0:
                    expected = 128 - status
                self.assertEqual(result.returncode, expected)
                self.assertEqual(len(attempts), 1)

    def test_failed_evidence_survives_and_each_attempt_has_fresh_output(self):
        for statuses in ([7, 8, 0], [7, 8, 9, 0]):
            with self.subTest(statuses=statuses):
                result, attempts, evidence = self.run_command(statuses, artifacts=True)

                self.assertEqual(result.returncode, statuses[2], result.stderr)
                self.assertEqual(len(attempts), 3)
                self.assertTrue(all(attempt["fresh_output"] for attempt in attempts))
                expected = {"evidence-attempt-1": "1", "evidence-attempt-2": "2"}
                expected["evidence" if statuses[2] == 0 else "evidence-attempt-3"] = "3"
                self.assertEqual(evidence, expected)

    def test_missing_command_is_an_error(self):
        result = subprocess.run(
            [sys.executable, str(RUNNER), "--"],
            capture_output=True,
            text=True,
            timeout=30,
        )

        self.assertEqual(result.returncode, 2)
        self.assertIn("a command is required", result.stderr)
        self.assertNotIn("Integration attempt", result.stdout)


if __name__ == "__main__":
    unittest.main()
