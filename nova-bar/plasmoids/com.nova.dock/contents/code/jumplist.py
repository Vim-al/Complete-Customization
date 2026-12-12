#!/usr/bin/env python3
"""Jump-list helper for Nova Dock.

  jumplist.py list <launcher-url>...      -> JSON {url: [{id, name, icon}]}
  jumplist.py run  <launcher-url> <action>
"""
import json
import os
import sys
from urllib.parse import unquote, urlparse

import gi

gi.require_version("Gio", "2.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

try:
    gi.require_version("GioUnix", "2.0")
    from gi.repository import GioUnix  # noqa: E402
    DesktopAppInfo = GioUnix.DesktopAppInfo
except (ValueError, ImportError):
    DesktopAppInfo = Gio.DesktopAppInfo


def load(url):
    try:
        if url.startswith("applications:"):
            return DesktopAppInfo.new(url[len("applications:"):])
        if url.startswith("file://"):
            return DesktopAppInfo.new_from_filename(unquote(urlparse(url).path))
        if url.endswith(".desktop"):
            if os.path.isabs(url):
                return DesktopAppInfo.new_from_filename(url)
            return DesktopAppInfo.new(url)
    except (TypeError, GLib.Error):
        pass
    return None


def action_icon(info, action):
    path = info.get_filename()
    if not path:
        return ""
    kf = GLib.KeyFile()
    try:
        kf.load_from_file(path, GLib.KeyFileFlags.NONE)
        return kf.get_string("Desktop Action " + action, "Icon")
    except GLib.Error:
        return ""


def main():
    if len(sys.argv) < 2:
        return 1
    cmd = sys.argv[1]
    if cmd == "list":
        out = {}
        for url in sys.argv[2:]:
            info = load(url)
            actions = []
            if info is not None:
                for action in info.list_actions():
                    actions.append({
                        "id": action,
                        "name": info.get_action_name(action) or action,
                        "icon": action_icon(info, action) or "",
                    })
            out[url] = actions
        print(json.dumps(out))
        return 0
    if cmd == "run" and len(sys.argv) >= 4:
        info = load(sys.argv[2])
        if info is None:
            return 2
        info.launch_action(sys.argv[3], None)
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
