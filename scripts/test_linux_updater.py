#!/usr/bin/env python3
"""Private HOME/XDG tests of the real shared installer and update worker."""

import hashlib
import io
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tarfile
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
WORKER = ROOT / "scripts/linux_installer.py"


@unittest.skipIf(os.geteuid() == 0, "Requires an ordinary user.")
class TransactionTest(unittest.TestCase):
    def setUp(self):
        (ROOT / ".cache").mkdir(exist_ok=True)
        self.temp = tempfile.TemporaryDirectory(
            prefix="updater-test-", dir=ROOT / ".cache"
        )
        self.root = Path(self.temp.name)
        self.env = {
            **os.environ,
            "HOME": str(self.root / "home"),
            "XDG_DATA_HOME": str(self.root / "data"),
            "XDG_BIN_HOME": str(self.root / "bin"),
            "XDG_CACHE_HOME": str(self.root / "cache"),
        }
        self.base = self.root / "data/certifications"
        self.old = self.bundle("old", "2.1.3", 8)
        self.install(self.old)
        self.children = []

    def tearDown(self):
        for child in self.children:
            if child.poll() is None:
                child.terminate()
            child.communicate(timeout=5)
        self.temp.cleanup()

    def bundle(self, name, version, number, executable=None):
        bundle = self.root / name
        assets = bundle / "data/flutter_assets"
        assets.mkdir(parents=True)
        (assets / "version.json").write_text(
            json.dumps({"version": version, "build_number": number})
        )
        (bundle / "icon.png").write_bytes(b"fixture")
        program = bundle / "certifications"
        program.write_text(executable or "#!/bin/sh\nexit 0\n")
        program.chmod(0o755)
        return bundle

    def install(self, source, success=True):
        result = subprocess.run(
            [sys.executable, str(WORKER), "install", str(source)],
            env=self.env,
            text=True,
            capture_output=True,
        )
        self.assertEqual(result.returncode == 0, success, result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        return result

    def worker(self):
        child = subprocess.Popen(
            [sys.executable, "-u", str(WORKER), "worker"],
            env=self.env,
            text=True,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        self.children.append(child)
        event = json.loads(child.stdout.readline())
        self.assertEqual(event["phase"], "locked", event)
        return child, Path(event["work_directory"])

    def release(self, bundle, work):
        archive = work / "release.tar.gz"
        with tarfile.open(archive, "w:gz") as tar:
            tar.add(bundle, arcname="certifications")
        identity = json.loads((bundle / "data/flutter_assets/version.json").read_text())
        return {
            **identity,
            "size_bytes": archive.stat().st_size,
            "sha256": hashlib.sha256(archive.read_bytes()).hexdigest(),
            "filename": "certifications-linux-x64.tar.gz",
            "download_url": "/apps/certifications/v1/downloads/linux-x64/tar.gz",
        }

    def command(self, child, release):
        child.stdin.write(
            json.dumps({"operation": "install", "release": release}) + "\n"
        )
        child.stdin.flush()
        events = []
        while True:
            event = json.loads(child.stdout.readline())
            events.append(event)
            if event["phase"] in ("complete", "error"):
                break
        child.wait(timeout=5)
        return events

    def test_gui_lock_blocks_cli_and_second_gui_then_eof_releases(self):
        child, _ = self.worker()
        result = self.install(self.old, success=False)
        self.assertIn("Another installation", result.stderr)
        second = subprocess.run(
            [sys.executable, str(WORKER), "worker"],
            env=self.env,
            input="",
            text=True,
            capture_output=True,
        )
        self.assertEqual(json.loads(second.stdout)["code"], "busy")
        child.stdin.close()
        child.wait(timeout=5)
        child.stdin = None
        self.install(self.old)

    def test_no_downgrade_in_version_or_build_and_equal_reinstall(self):
        for version, number in [("2.1.2", 9), ("2.1.4", 7)]:
            result = self.install(
                self.bundle(f"{version}-{number}", version, number), success=False
            )
            self.assertIn("newer version or build", result.stderr)
        self.install(self.old)

    def test_corrupt_archive_preserves_existing_installation(self):
        child, work = self.worker()
        release = self.release(self.bundle("new", "2.1.4", 9), work)
        release["sha256"] = "0" * 64
        events = self.command(child, release)
        self.assertEqual(events[-1]["code"], "checksum")
        self.assertEqual(
            (self.base / "app/certifications").read_text(), "#!/bin/sh\nexit 0\n"
        )

    def test_failed_replacement_start_rolls_back_files_launcher_and_desktop(self):
        before = (
            self.root / "data/applications/com.asodya.certifications.desktop"
        ).read_bytes()
        child, work = self.worker()
        release = self.release(
            self.bundle("new", "2.1.4", 9, "#!/bin/sh\nexit 4\n"), work
        )
        events = self.command(child, release)
        self.assertEqual(events[-1]["code"], "restart")
        self.assertEqual(
            json.loads(
                (self.base / "app/data/flutter_assets/version.json").read_text()
            )["build_number"],
            8,
        )
        self.assertEqual(
            before,
            (
                self.root / "data/applications/com.asodya.certifications.desktop"
            ).read_bytes(),
        )
        self.assertTrue((self.root / "bin/certifications").is_symlink())
        self.assertFalse((self.base / ".transaction.json").exists())

    def test_verified_success_requires_ready_signal_and_reports_real_phases(self):
        program = '#!/usr/bin/env python3\nimport os,time\nos.write(int(os.environ["CERTIFICATIONS_UPDATE_READY_FD"]), b"R")\ntime.sleep(1)\n'
        child, work = self.worker()
        release = self.release(self.bundle("new", "2.1.4", 9, program), work)
        events = self.command(child, release)
        self.assertEqual(
            [item["phase"] for item in events],
            ["verifying", "extracting", "installing", "restarting", "complete"],
        )
        self.assertEqual(
            json.loads(
                (self.base / "app/data/flutter_assets/version.json").read_text()
            )["build_number"],
            9,
        )
        os.kill(events[-1]["process_id"], signal.SIGTERM)
        self.assertFalse((self.base / ".transaction.json").exists())

    def test_killed_transaction_recovers_at_next_cli_lock(self):
        # Stop after activation and before first-frame acknowledgement.
        marker = self.root / "started"
        program = f'#!/bin/sh\necho $$ > "{marker}"\nsleep 30\n'
        child, work = self.worker()
        release = self.release(self.bundle("new", "2.1.4", 9, program), work)
        child.stdin.write(
            json.dumps({"operation": "install", "release": release}) + "\n"
        )
        child.stdin.flush()
        for _ in range(100):
            if marker.exists():
                break
            time.sleep(0.02)
        self.assertTrue(marker.exists())
        child.kill()
        child.wait(timeout=5)
        self.assertTrue((self.base / ".transaction.json").exists())
        # The next official install recovers the old build before comparing versions.
        self.install(self.old)
        self.assertEqual(
            json.loads(
                (self.base / "app/data/flutter_assets/version.json").read_text()
            )["build_number"],
            8,
        )
        self.assertFalse(work.exists())
        # Kill only fixture children from the recorded private process environment.
        os.killpg(int(marker.read_text()), signal.SIGTERM)


if __name__ == "__main__":
    unittest.main(verbosity=2)
