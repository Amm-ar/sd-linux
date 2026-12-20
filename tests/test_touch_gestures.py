#!/usr/bin/env python3
"""Plays fingers into scripts/touch/inir-gestures as the kernel would send them: python3 tests/test_touch_gestures.py"""
import math
import os
import pathlib
import struct
import subprocess
import tempfile
import unittest

READER = pathlib.Path(__file__).parent.parent / "scripts/touch/inir-gestures"
W, H = 300, 170  # millimetres, as the reader takes a device that does not say
UNIT = 11


class Panel:
    def __init__(self):
        self.out, self.clock, self.down, self.sent, self.next = b"", 100.0, {}, {}, 1

    def event(self, kind, code, value):
        self.out += struct.pack("llHHi", int(self.clock), int(self.clock % 1 * 1e6), kind, code, value)

    def frame(self, points):
        """points: {slot: (x, y) in mm}. Like the kernel, only what changed is sent."""
        for slot in [s for s in self.down if s not in points]:
            self.event(3, 0x2F, slot)
            self.event(3, 0x39, -1)
            del self.down[slot]
        for slot, (x, y) in points.items():
            self.event(3, 0x2F, slot)
            if slot not in self.down:
                self.down[slot] = self.next
                self.event(3, 0x39, self.next)
                self.next += 1
            for code, value in ((0x35, round(x * UNIT)), (0x36, round(y * UNIT))):
                if self.sent.get((slot, code)) != value:
                    self.sent[slot, code] = value
                    self.event(3, code, value)
        self.event(0, 0, 0)
        self.clock += 0.01

    def move(self, start, end, frames=20, lift=True):
        for i in range(frames + 1):
            t = i / frames
            self.frame({s: tuple(a + (b - a) * t for a, b in zip(start[s], end[s])) for s in start})
        if lift:
            self.frame({})
        return self


def hand(count, x=150, y=85, spread=40, turn=0.0):
    return {i: (x + spread * math.cos(turn + i * 2 * math.pi / count), y + spread * math.sin(turn + i * 2 * math.pi / count))
            for i in range(count)}


def read(panel, *args):
    with tempfile.NamedTemporaryFile() as f:
        f.write(panel.out)
        f.flush()
        # poll() calls a regular file always ready, and its end is the end of the touchscreen
        done = subprocess.run([str(READER), f.name, *args], capture_output=True, text=True, timeout=20)
    assert not done.stderr, done.stderr
    return done.stdout.split()


class Gestures(unittest.TestCase):
    def swipe(self, count, dx, dy, *args, **more):
        return read(Panel().move(hand(count, spread=20), hand(count, 150 + dx, 85 + dy, 20), **more), *args)

    def one(self, a, b, *args, **more):
        return read(Panel().move({0: a}, {0: b}, **more), *args)

    def test_swipes(self):
        for count in (3, 4, 5):
            for (dx, dy), name in {(-40, 3): "swipeLeft", (40, -3): "swipeRight", (3, -40): "swipeUp", (0, 40): "swipeDown"}.items():
                self.assertEqual(self.swipe(count, dx, dy), [name])

    def test_not_swipes(self):
        self.assertEqual(self.swipe(2, -40, 0), [])      # apps scroll and zoom with two
        self.assertEqual(self.swipe(3, 8, 0), [])        # too short
        self.assertEqual(self.swipe(3, 40, 40), [])      # between two directions
        self.assertEqual(self.swipe(1, -80, 0), [])

    def test_distance(self):
        self.assertEqual(self.swipe(3, -14, 0, "short"), ["swipeLeft"])
        self.assertEqual(self.swipe(3, -14, 0, "medium"), [])
        self.assertEqual(self.swipe(3, -26, 0, "long"), [])

    def test_edges(self):
        for start, end, name in (((150, 1), (150, 50), "edgeTop"), ((40, 1), (40, 50), "edgeTopLeft"), ((280, 1), (280, 50), "edgeTopRight"),
                                 ((150, 169), (150, 120), "edgeBottom"), ((1, 80), (60, 80), "edgeLeft"), ((299, 80), (240, 80), "edgeRight")):
            self.assertEqual(self.one(start, end), [name])

    def test_not_edges(self):
        self.assertEqual(self.one((150, 12), (150, 60)), [])               # starts inside an app
        self.assertEqual(self.one((299, 20), (297, 120)), [])              # a scroll bar
        self.assertEqual(self.one((150, 169), (150, 160)), [])             # a tap that slips
        self.assertEqual(self.one((150, 1), (150, 50), frames=300), [])    # a slow drag
        self.assertEqual(self.one((20, 169), (120, 150)), [])              # along the Dock

    def test_edge_then_second_finger(self):
        p = Panel().move({0: (299, 80)}, {0: (290, 80)}, lift=False)
        self.assertEqual(read(p.move({0: (290, 80), 1: (200, 80)}, {0: (240, 80), 1: (150, 80)})), [])

    def test_pinches(self):
        for count, name in ((3, "pinch3"), (4, "pinch4"), (5, "pinch4")):
            self.assertEqual(read(Panel().move(hand(count), hand(count, spread=15))), [name])
            self.assertEqual(read(Panel().move(hand(count), hand(count, 160, 92, 15, 0.4))), [name])  # turning and drifting
        self.assertEqual(read(Panel().move(hand(2), hand(2, spread=10))), [])
        self.assertEqual(read(Panel().move(hand(3, spread=15), hand(3))), [])  # spreading does nothing

    def test_pinch_fingers_merge(self):
        p = Panel().move(hand(5), hand(5, spread=29), lift=False)
        p.move({i: v for i, v in hand(5, spread=29).items() if i < 4}, {i: v for i, v in hand(5, spread=10).items() if i < 4})
        self.assertEqual(read(p), ["pinch4"])

    def test_fingers_land_one_by_one(self):
        start, end = hand(3, spread=20), hand(3, 110, 85, 20)
        p = Panel()
        for count in (1, 2):
            for _ in range(4):
                p.frame({i: start[i] for i in range(count)})
        self.assertEqual(read(p.move(start, end)), ["swipeLeft"])

    def test_once_until_lifted(self):
        a, b = hand(3, spread=20), hand(3, 80, 85, 20)
        p = Panel().move(a, b, lift=False).move(b, a)
        self.assertEqual(read(p), ["swipeLeft"])
        self.assertEqual(read(p.move(a, b)), ["swipeLeft", "swipeLeft"])

    def test_same_place_twice(self):  # the kernel leaves out a position equal to the slot's last one
        p = Panel().move({0: (150, 1)}, {0: (150, 50)})
        p.frame({0: (150, 50)})
        p.frame({})
        self.assertEqual(read(p.move({0: (150, 1)}, {0: (150, 50)})), ["edgeTop", "edgeTop"])

    def test_events_lost(self):
        p = Panel().move(hand(3, spread=20), hand(3, 140, 85, 20), lift=False)
        p.event(0, 3, 0)
        p.frame(hand(3, 60, 85, 20))
        p.frame({})
        self.assertEqual(read(p), [])
        self.assertEqual(read(p.move({0: (150, 1)}, {0: (150, 50)})), ["edgeTop"])

    def test_turned_screen(self):
        self.assertEqual(self.one((150, 1), (150, 50), "medium", "2"), ["edgeBottom"])
        self.assertEqual(self.one((1, 80), (60, 80), "medium", "1"), ["edgeTop"])
        self.assertEqual(self.one((299, 80), (240, 80), "medium", "3"), ["edgeTop"])


if __name__ == "__main__":
    unittest.main()
