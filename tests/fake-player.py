#!/usr/bin/env python3
"""Test-only stand-in music player. It announces a song over the standard
media connection (MPRIS) so the Now Playing card has something to show.
Never shipped in the OS; the speed check copies it in and runs it."""
import dbus, dbus.service, dbus.mainloop.glib
from gi.repository import GLib

ROOT, PLAYER, PROPS = "org.mpris.MediaPlayer2", "org.mpris.MediaPlayer2.Player", "org.freedesktop.DBus.Properties"
SONGS = [("Prototype", "OutKast", 326_000_000), ("Ms. Jackson", "OutKast", 270_000_000)]

class Player(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, "/org/mpris/MediaPlayer2")
        self.i, self.status = 0, "Playing"

    def meta(self):
        t, a, n = SONGS[self.i]
        return dbus.Dictionary({
            "mpris:trackid": dbus.ObjectPath(f"/xora/track/{self.i}"),
            "xesam:title": t, "xesam:artist": dbus.Array([a], signature="s"),
            "mpris:length": dbus.Int64(n), "mpris:artUrl": "file:///tmp/xora-test-art.png"}, signature="sv")

    def props(self, iface):
        if iface == ROOT:
            return {"Identity": "XORA Music", "CanQuit": False, "CanRaise": False,
                    "HasTrackList": False, "SupportedUriSchemes": dbus.Array([], signature="s"),
                    "SupportedMimeTypes": dbus.Array([], signature="s")}
        return {"PlaybackStatus": self.status, "Metadata": self.meta(), "Position": dbus.Int64(95_000_000),
                "Rate": 1.0, "MinimumRate": 1.0, "MaximumRate": 1.0, "Volume": 1.0, "LoopStatus": "None",
                "Shuffle": False, "CanGoNext": True, "CanGoPrevious": True, "CanPlay": True,
                "CanPause": True, "CanSeek": False, "CanControl": True}

    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, iface, prop): return self.props(iface)[prop]

    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, iface): return self.props(iface)

    @dbus.service.method(PROPS, in_signature="ssv")
    def Set(self, iface, prop, value): pass

    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, iface, changed, invalidated): pass

    def changed(self, *keys):
        p = self.props(PLAYER)
        self.PropertiesChanged(PLAYER, {k: p[k] for k in keys}, [])

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.status = "Paused" if self.status == "Playing" else "Playing"; self.changed("PlaybackStatus")
    @dbus.service.method(PLAYER)
    def Play(self): self.status = "Playing"; self.changed("PlaybackStatus")
    @dbus.service.method(PLAYER)
    def Pause(self): self.status = "Paused"; self.changed("PlaybackStatus")
    @dbus.service.method(PLAYER)
    def Next(self): self.i = (self.i + 1) % len(SONGS); self.changed("Metadata")
    @dbus.service.method(PLAYER)
    def Previous(self): self.i = (self.i - 1) % len(SONGS); self.changed("Metadata")
    @dbus.service.method(ROOT)
    def Raise(self): pass

dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
name = dbus.service.BusName("org.mpris.MediaPlayer2.xoratest", bus)
Player(bus)
GLib.MainLoop().run()
