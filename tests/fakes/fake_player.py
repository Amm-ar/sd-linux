#!/usr/bin/env python3
"""A pretend music player: fake_player.py [SECONDS BETWEEN TRACKS] [TRACKS]. Each track has a cover of its own."""
import pathlib, sys, tempfile, zlib, struct
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

ROOT, PLAYER, PROPS = "org.mpris.MediaPlayer2", "org.mpris.MediaPlayer2.Player", "org.freedesktop.DBus.Properties"
every, tracks = float((sys.argv[1:] or [1])[0]), int((sys.argv[2:] or [40])[0])
covers = pathlib.Path(tempfile.mkdtemp())


def cover(n):
    size, row = 600, None
    raw = b"".join(b"\0" + bytes((x * n + y) % 256 if c == n % 3 else (y * 3 + n * 40) % 256 for x in range(size) for c in range(3)) if y % 60 == 0 else b"" for y in range(0, size, 60))
    rows = [raw[i:i + 1 + size * 3] for i in range(0, len(raw), 1 + size * 3)]
    data = zlib.compress(b"".join(r * 60 for r in rows), 1)
    part = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    f = covers / f"{n}.png"
    f.write_bytes(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)) + part(b"IDAT", data) + part(b"IEND", b""))
    return f.as_uri()


class Player(dbus.service.Object):
    n = 0

    def all(self, iface):
        if iface == ROOT:
            return dbus.Dictionary({"Identity": "Pretend player", "CanQuit": False, "CanRaise": False, "HasTrackList": False, "DesktopEntry": "pretend",
                                    "SupportedUriSchemes": dbus.Array([], "s"), "SupportedMimeTypes": dbus.Array([], "s")}, "sv")
        return dbus.Dictionary({"PlaybackStatus": "Playing", "Rate": 1.0, "MinimumRate": 1.0, "MaximumRate": 1.0, "Volume": 1.0, "Position": dbus.Int64(self.n * 1000000),
                                "Metadata": self.meta, **{k: True for k in ("CanGoNext", "CanGoPrevious", "CanPlay", "CanPause", "CanSeek", "CanControl")}}, "sv")

    def next(self):
        self.n += 1
        if self.n > tracks:
            return False
        self.meta = dbus.Dictionary({"mpris:trackid": dbus.ObjectPath(f"/t/{self.n}"), "mpris:length": dbus.Int64(180000000), "xesam:title": f"Track {self.n}",
                                     "xesam:artist": dbus.Array([f"Artist {self.n}"], "s"), "xesam:album": "Album", "mpris:artUrl": cover(self.n)}, "sv")
        self.PropertiesChanged(PLAYER, {"Metadata": self.meta}, [])
        return True

    Get = dbus.service.method(PROPS, "ss", "v")(lambda self, i, p: self.all(i)[p])
    GetAll = dbus.service.method(PROPS, "s", "a{sv}")(lambda self, i: self.all(i))

    @dbus.service.method(PROPS, "ssv")
    def Set(self, i, p, v): pass

    @dbus.service.signal(PROPS, "sa{sv}as")
    def PropertiesChanged(self, i, c, x): pass

    @dbus.service.method(PLAYER)
    def Next(self): self.next()

    @dbus.service.method(PLAYER)
    def PlayPause(self): pass


DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
player = Player.__new__(Player); player.meta = {}
dbus.service.Object.__init__(player, bus, "/org/mpris/MediaPlayer2"); player.next()
name = dbus.service.BusName("org.mpris.MediaPlayer2.pretend", bus)
GLib.timeout_add(int(every * 1000), player.next)
GLib.MainLoop().run()
