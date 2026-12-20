#!/usr/bin/env python3
"""scripts/inir-last-good in a throwaway home, with a pretend systemctl: python3 tests/test_last_good.py"""
import os
import pathlib
import subprocess
import tempfile
import time
import unittest

SCRIPT = pathlib.Path(__file__).parent.parent / "scripts/inir-last-good"


class LastGood(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = pathlib.Path(self.tmp.name)
        self.live = self.home / ".config/quickshell/inir"
        self.plugin = self.home / ".local/share/inir/plugins/iris"
        self.state = self.home / ".local/state/inir"
        for d in (self.live, self.plugin, self.home / "bin"):
            d.mkdir(parents=True)
        (self.live / "shell.qml").write_text("good")
        (self.plugin / "Bar.qml").write_text("good")
        self.exit, self.active = "255", "failed"
        for name in ("systemctl", "notify-send"):
            tool = self.home / "bin" / name
            tool.write_text('#!/bin/sh\necho "${0##*/} $*" >> "$HOME/calls"\n'
                            'case "$*" in *ActiveState*) echo $ACTIVE ;; *ExecMainStatus*) echo $EXIT ;; esac\n')
            tool.chmod(0o755)

    def tearDown(self):
        self.tmp.cleanup()

    def run_it(self, *args, script=SCRIPT):
        env = {"HOME": str(self.home), "PATH": f"{self.home}/bin:{os.environ['PATH']}", "EXIT": self.exit, "ACTIVE": self.active}
        return subprocess.run([str(script), *args], env=env, capture_output=True, text=True)

    def calls(self):
        f = self.home / "calls"
        return f.read_text() if f.exists() else ""

    def test_puts_back(self):
        self.assertEqual(self.run_it("save").stdout, "kept\n")
        (self.live / "shell.qml").write_text("bad")
        (self.live / "extra.qml").write_text("bad")
        (self.plugin / "Bar.qml").unlink()
        self.assertIn("restored", self.run_it("restore", script=self.state / "last-good/rescue").stdout)
        self.assertEqual((self.live / "shell.qml").read_text(), "good")
        self.assertFalse((self.live / "extra.qml").exists())
        self.assertTrue((self.plugin / "Bar.qml").exists())
        self.assertEqual((self.state / "set-aside/shell/shell.qml").read_text(), "bad")
        self.assertIn("start --no-block inir", self.calls())
        self.run_it("save")
        self.assertIn("notify-send", self.calls())
        self.assertFalse((self.state / "restored").exists())

    def test_no_loop(self):
        self.run_it("save")
        self.assertEqual(self.run_it("restore").returncode, 1)
        self.assertNotIn("start --no-block", self.calls())

    def test_nothing_kept(self):
        (self.live / "shell.qml").write_text("bad")
        self.assertEqual(self.run_it("restore").returncode, 1)
        self.assertEqual((self.live / "shell.qml").read_text(), "bad")

    def test_restarted_too_often_by_hand(self):
        self.run_it("save")
        (self.live / "shell.qml").write_text("new")
        self.exit = "0"
        self.run_it("restore")
        self.assertEqual((self.live / "shell.qml").read_text(), "new")
        self.assertIn("start --no-block inir", self.calls())

    def test_one_crash_is_left_to_systemd(self):
        self.run_it("save")
        (self.live / "shell.qml").write_text("new")
        self.active = "activating"
        self.assertEqual(self.run_it("restore").returncode, 0)
        self.assertEqual((self.live / "shell.qml").read_text(), "new")

    def test_untried_files_are_not_kept(self):
        # Files copied just before the start, as an update does, have been tried.
        time.sleep(0.05)
        shell = subprocess.Popen(["sleep", "60"])
        self.addCleanup(lambda: (shell.kill(), shell.wait()))
        time.sleep(0.05)
        self.assertEqual(self.run_it("save", str(shell.pid)).stdout, "kept\n")
        (self.live / "shell.qml").write_text("untried")
        self.assertIn("not kept", self.run_it("save", str(shell.pid)).stdout)
        self.assertEqual((self.state / "last-good/shell/shell.qml").read_text(), "good")

    def test_checkout_is_left_alone(self):
        self.live.rename(self.home / "clone")
        self.live.symlink_to(self.home / "clone")
        self.run_it("save")
        self.assertFalse((self.state / "last-good").exists())


if __name__ == "__main__":
    unittest.main()
