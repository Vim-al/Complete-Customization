#!/usr/bin/env python3
"""Silent mock MPRIS player for visually testing Nova Media.

Usage: mock_mpris.py [seconds] [art-path]
"""
import sys
import time

import gi

gi.require_version("Gio", "2.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

XML = """
<node>
  <interface name="org.mpris.MediaPlayer2">
    <method name="Raise"/><method name="Quit"/>
    <property name="CanQuit" type="b" access="read"/>
    <property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/>
    <property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
    <property name="SupportedUriSchemes" type="as" access="read"/>
    <property name="SupportedMimeTypes" type="as" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="Next"/><method name="Previous"/><method name="Pause"/>
    <method name="PlayPause"/><method name="Stop"/><method name="Play"/>
    <method name="Seek"><arg direction="in" name="Offset" type="x"/></method>
    <method name="SetPosition"><arg direction="in" name="TrackId" type="o"/><arg direction="in" name="Position" type="x"/></method>
    <signal name="Seeked"><arg name="Position" type="x"/></signal>
    <property name="PlaybackStatus" type="s" access="read"/>
    <property name="LoopStatus" type="s" access="readwrite"/>
    <property name="Rate" type="d" access="readwrite"/>
    <property name="Shuffle" type="b" access="readwrite"/>
    <property name="Metadata" type="a{sv}" access="read"/>
    <property name="Volume" type="d" access="readwrite"/>
    <property name="Position" type="x" access="read"/>
    <property name="MinimumRate" type="d" access="read"/>
    <property name="MaximumRate" type="d" access="read"/>
    <property name="CanGoNext" type="b" access="read"/>
    <property name="CanGoPrevious" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/>
    <property name="CanPause" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/>
    <property name="CanControl" type="b" access="read"/>
  </interface>
</node>
"""

TRACKS = [
    ("Midnight City Lights With A Very Long Title To Test The Marquee", "Nova Ensemble", "Afterglow"),
    ("Second Wind", "The Panel Band", "Floating"),
]


class Player:
    def __init__(self, art):
        self.art = art
        self.track = 0
        self.status = "Playing"
        self.started = time.monotonic()
        self.offset = 42_000_000
        self.length = 215_000_000
        self.conn = None

    def position(self):
        if self.status == "Playing":
            return int(self.offset + (time.monotonic() - self.started) * 1e6) % self.length
        return self.offset

    def metadata(self):
        title, artist, album = TRACKS[self.track % len(TRACKS)]
        md = {
            "mpris:trackid": GLib.Variant("o", f"/nova/track/{self.track}"),
            "mpris:length": GLib.Variant("x", self.length),
            "xesam:title": GLib.Variant("s", title),
            "xesam:artist": GLib.Variant("as", [artist]),
            "xesam:album": GLib.Variant("s", album),
        }
        if self.art:
            md["mpris:artUrl"] = GLib.Variant("s", "file://" + self.art)
        return md

    def props(self, iface):
        if iface == "org.mpris.MediaPlayer2":
            return {
                "CanQuit": GLib.Variant("b", False), "CanRaise": GLib.Variant("b", False),
                "HasTrackList": GLib.Variant("b", False), "Identity": GLib.Variant("s", "Nova Test Player"),
                "DesktopEntry": GLib.Variant("s", "vlc"),
                "SupportedUriSchemes": GLib.Variant("as", []), "SupportedMimeTypes": GLib.Variant("as", []),
            }
        return {
            "PlaybackStatus": GLib.Variant("s", self.status), "LoopStatus": GLib.Variant("s", "None"),
            "Rate": GLib.Variant("d", 1.0), "Shuffle": GLib.Variant("b", False),
            "Metadata": GLib.Variant("a{sv}", self.metadata()), "Volume": GLib.Variant("d", 0.6),
            "Position": GLib.Variant("x", self.position()), "MinimumRate": GLib.Variant("d", 1.0),
            "MaximumRate": GLib.Variant("d", 1.0), "CanGoNext": GLib.Variant("b", True),
            "CanGoPrevious": GLib.Variant("b", True), "CanPlay": GLib.Variant("b", True),
            "CanPause": GLib.Variant("b", True), "CanSeek": GLib.Variant("b", True),
            "CanControl": GLib.Variant("b", True),
        }

    def changed(self, names):
        p = self.props("org.mpris.MediaPlayer2.Player")
        self.conn.emit_signal(None, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged",
                              GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", {n: p[n] for n in names}, [])))

    def call(self, conn, sender, path, iface, method, params, inv):
        if method in ("Play", "Pause", "PlayPause", "Stop"):
            self.offset = self.position()
            self.started = time.monotonic()
            if method == "PlayPause":
                self.status = "Paused" if self.status == "Playing" else "Playing"
            else:
                self.status = {"Play": "Playing", "Pause": "Paused", "Stop": "Stopped"}[method]
            self.changed(["PlaybackStatus"])
        elif method in ("Next", "Previous"):
            self.track += 1 if method == "Next" else -1
            self.offset, self.started = 0, time.monotonic()
            self.changed(["Metadata"])
        inv.return_value(None)

    def get(self, conn, sender, path, iface, name):
        return self.props(iface).get(name)

    def set(self, conn, sender, path, iface, name, value):
        return True


def main():
    seconds = float(sys.argv[1]) if len(sys.argv) > 1 else 60
    art = sys.argv[2] if len(sys.argv) > 2 else ""
    player = Player(art)
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    loop = GLib.MainLoop()

    def on_bus(conn, name):
        player.conn = conn
        for iface in node.interfaces:
            conn.register_object("/org/mpris/MediaPlayer2", iface, player.call, player.get, player.set)

    Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2.novatest", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
    GLib.timeout_add(int(seconds * 1000), loop.quit)
    loop.run()


if __name__ == "__main__":
    main()
