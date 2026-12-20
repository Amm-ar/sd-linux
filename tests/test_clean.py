#!/usr/bin/env python3
"""scripts/inir-clean against a pretend keyboard (needs /dev/uinput): python3 tests/test_clean.py"""
import fcntl
import glob
import os
import pathlib
import select
import struct
import subprocess
import time
import unittest

SCRIPT = pathlib.Path(__file__).parent.parent / "scripts/inir-clean"
F24, LEFT, RIGHT = 194, 29, 97


@unittest.skipUnless(os.access("/dev/uinput", os.W_OK), "no /dev/uinput")
class Clean(unittest.TestCase):
    def setUp(self):
        self.ui = os.open("/dev/uinput", os.O_WRONLY)
        fcntl.ioctl(self.ui, 0x40045564, 1)  # UI_SET_EVBIT, keys
        for key in (F24, LEFT, RIGHT, 30):
            fcntl.ioctl(self.ui, 0x40045565, key)
        label = f"sd-linux test {os.getpid()}"
        fcntl.ioctl(self.ui, 0x405C5503, struct.pack("HHHH80sI", 3, 1, 1, 1, label.encode(), 0))
        fcntl.ioctl(self.ui, 0x5501)
        time.sleep(0.4)
        self.path = next("/dev/input/" + os.path.basename(p.split("/device")[0]) for p in glob.glob("/sys/class/input/event*/device/name")
                         if pathlib.Path(p).read_text().strip() == label)
        self.other = os.open(self.path, os.O_RDONLY | os.O_NONBLOCK)  # as the compositor listens

    def tearDown(self):
        os.close(self.other)
        os.close(self.ui)

    def key(self, code, value):
        os.write(self.ui, struct.pack("llHHi", 0, 0, 1, code, value) + struct.pack("llHHi", 0, 0, 0, 0, 0))

    def heard(self):
        out = b""
        while select.select([self.other], [], [], 0.2)[0]:
            out += os.read(self.other, 24 * 64)
        return [(c, v) for _, _, k, c, v in struct.iter_unpack("llHHi", out) if k == 1]

    def clean(self, seconds):
        return subprocess.Popen([str(SCRIPT), str(seconds), self.path], stdout=subprocess.PIPE, text=True)

    def test_holds_and_lets_go(self):
        self.key(F24, 1); self.key(F24, 0)
        self.assertEqual(self.heard(), [(F24, 1), (F24, 0)])
        start, p = time.monotonic(), self.clean(2)
        self.assertEqual(p.stdout.readline(), "on\n")
        self.key(F24, 1); self.key(F24, 0)
        self.assertEqual(self.heard(), [])
        self.assertEqual(p.wait(5), 0)
        self.assertAlmostEqual(time.monotonic() - start, 2, delta=0.7)
        self.key(F24, 1); self.key(F24, 0)
        self.assertEqual(self.heard(), [(F24, 1), (F24, 0)])
        p.stdout.close()

    def test_both_ctrl_end_it(self):
        p = self.clean(30)
        p.stdout.readline()
        self.key(LEFT, 1); self.key(RIGHT, 1); self.key(30, 1)  # a cloth: a third key with them
        time.sleep(3.4)
        self.assertIsNone(p.poll())
        self.key(30, 0)
        time.sleep(3.4)
        self.key(LEFT, 0); self.key(RIGHT, 0)
        self.assertEqual(p.wait(2), 0)
        self.assertEqual(self.heard(), [])
        p.stdout.close()

    def test_waits_for_keys_up_and_survives_a_kill(self):
        self.key(F24, 1)
        p = self.clean(30)
        self.assertEqual(select.select([p.stdout], [], [], 0.8)[0], [])
        self.key(F24, 0)
        self.assertEqual(p.stdout.readline(), "on\n")
        self.assertEqual(self.heard(), [(F24, 1), (F24, 0)])
        p.kill(); p.wait()
        self.key(F24, 1); self.key(F24, 0)
        self.assertEqual(self.heard(), [(F24, 1), (F24, 0)])
        p.stdout.close()


if __name__ == "__main__":
    unittest.main()
