#!/usr/bin/env python3
"""Rewire the bottom Plasma panel into the Nova layout.

Run with plasmashell stopped (see apply.sh). Idempotent: existing applets whose plugin
appears in the target layout are reused (keeping their config); others are removed.
"""
import os
import re
import sys

APPLETS_RC = os.path.expanduser("~/.config/plasma-org.kde.plasma.desktop-appletsrc")
SHELL_RC = os.path.expanduser("~/.config/plasmashellrc")

# Ordered layout, left to right. "spacer" entries become expanding panel spacers.
LAYOUT = [
    "org.kde.plasma.kickoff",
    "com.nova.spaces",
    "com.nova.pulse",
    "spacer",
    "com.nova.dock",
    "spacer",
    "com.nova.media",
    "org.kde.plasma.systemtray",
    "com.nova.clock|org.kde.plasma.digitalclock",
    "org.kde.plasma.showdesktop",
]

PANEL_VIEW = {
    "floating": "1",
    "panelLengthMode": "0",   # fill width
    "panelOpacity": "2",      # translucent
    "panelVisibility": "0",   # always visible
}
THICKNESS = "58"
PLASMOID_DIR = os.path.expanduser("~/.local/share/plasma/plasmoids")


def available(plugin):
    if not plugin.startswith("com.nova."):
        return True
    return os.path.isfile(os.path.join(PLASMOID_DIR, plugin, "metadata.json"))


def resolve(entry):
    if entry == "spacer":
        return "org.kde.plasma.panelspacer"
    for candidate in entry.split("|"):
        if available(candidate):
            return candidate
    return None


def parse(path):
    sections = []  # [name, [lines]]
    current = [None, []]
    sections.append(current)
    with open(path, encoding="utf-8") as fh:
        for raw in fh.read().splitlines():
            if raw.startswith("[") and raw.endswith("]"):
                current = [raw, []]
                sections.append(current)
            else:
                current[1].append(raw)
    return sections


def dump(sections, path):
    out = []
    for name, lines in sections:
        if name is not None:
            out.append(name)
        out.extend(lines)
    text = "\n".join(out).rstrip("\n") + "\n"
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)


def get(lines, key):
    for line in lines:
        if line.startswith(key + "="):
            return line[len(key) + 1:]
    return None


def set_key(lines, key, value):
    for i, line in enumerate(lines):
        if line.startswith(key + "="):
            lines[i] = f"{key}={value}"
            return
    # insert before trailing blank lines
    idx = len(lines)
    while idx > 0 and lines[idx - 1].strip() == "":
        idx -= 1
    lines.insert(idx, f"{key}={value}")


def main():
    sections = parse(APPLETS_RC)
    by_name = {name: lines for name, lines in sections if name}

    # Find the panel containment.
    panel_id = None
    for name, lines in sections:
        m = re.fullmatch(r"\[Containments\]\[(\d+)\]", name or "")
        if m and get(lines, "plugin") == "org.kde.panel":
            if panel_id is None or get(lines, "location") == "4":
                panel_id = m.group(1)
    if panel_id is None:
        sys.exit("no panel containment found")

    prefix = f"[Containments][{panel_id}][Applets]["
    applets = {}  # id -> plugin
    for name, lines in sections:
        m = re.fullmatch(re.escape(prefix) + r"(\d+)\]", name or "")
        if m:
            applets[m.group(1)] = get(lines, "plugin")

    # Harvest launchers from any existing task manager before it is removed.
    launchers = None
    for aid, plugin in applets.items():
        if plugin in ("org.kde.plasma.icontasks", "org.kde.plasma.taskmanager", "com.nova.dock"):
            cfg = by_name.get(f"{prefix}{aid}][Configuration][General]")
            if cfg is not None and get(cfg, "launchers"):
                launchers = get(cfg, "launchers")
                if plugin == "com.nova.dock":
                    break

    all_ids = [int(x) for x in re.findall(r"\]\[(\d+)\]", "\n".join(n for n, _ in sections if n))]
    next_id = max(all_ids + [0]) + 1

    order = []
    used = set()
    new_sections = []
    for entry in LAYOUT:
        real = resolve(entry)
        if real is None:
            continue
        found = None
        for aid, p in applets.items():
            if p == real and aid not in used:
                found = aid
                break
        if found is None:
            found = str(next_id)
            next_id += 1
            new_sections.append([f"{prefix}{found}]", ["immutability=1", f"plugin={real}", ""]])
            if real == "com.nova.dock" and launchers:
                new_sections.append([f"{prefix}{found}][Configuration][General]", [f"launchers={launchers}", ""]])
        used.add(found)
        order.append(found)

    removed = [aid for aid in applets if aid not in used]
    kept = []
    for name, lines in sections:
        drop = False
        for aid in removed:
            if name and name.startswith(f"{prefix}{aid}]"):
                drop = True
                break
        if not drop:
            kept.append([name, lines])

    # Insert new applet sections right after the panel's last applet section.
    insert_at = len(kept)
    for i, (name, _) in enumerate(kept):
        if name and name.startswith(prefix):
            insert_at = i + 1
    kept[insert_at:insert_at] = new_sections

    general = f"[Containments][{panel_id}][General]"
    gen = None
    for name, lines in kept:
        if name == general:
            gen = lines
    if gen is None:
        gen = [""]
        kept.append([general, gen])
    set_key(gen, "AppletOrder", ";".join(order))

    # Nova Media replaces the tray's media controller; drop the duplicate tray entry.
    for aid in order:
        if applets.get(aid) == "org.kde.plasma.systemtray":
            for name, lines in kept:
                if name == f"{prefix}{aid}][General]":
                    extra = get(lines, "extraItems")
                    if extra is not None:
                        items = [x for x in extra.split(",") if x and x != "org.kde.plasma.mediacontroller"]
                        set_key(lines, "extraItems", ",".join(items))

    dump(kept, APPLETS_RC)

    # Panel view settings.
    shell = parse(SHELL_RC)
    view = f"[PlasmaViews][Panel {panel_id}]"
    defaults = f"[PlasmaViews][Panel {panel_id}][Defaults]"
    names = [n for n, _ in shell]
    if view not in names:
        shell.append([view, [""]])
    if defaults not in names:
        shell.append([defaults, [""]])
    for name, lines in shell:
        if name == view:
            for k, v in PANEL_VIEW.items():
                set_key(lines, k, v)
        elif name == defaults:
            set_key(lines, "thickness", THICKNESS)
    dump(shell, SHELL_RC)

    print(f"panel {panel_id}: order {order}; removed {removed}")


if __name__ == "__main__":
    main()
