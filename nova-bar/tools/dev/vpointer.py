#!/usr/bin/env python3
"""Virtual absolute pointer for visually testing hover/click behaviour on Wayland.

Usage: vpointer.py ACTION [ACTION ...]
  move X Y                 jump to global position
  glide X1 Y1 X2 Y2 MS     smooth movement
  down|up left|right|middle
  click left|right|middle
  wheel N                  N notches (positive = up)
  sleep SECONDS
  shot PATH [X Y W H]      screenshot (optionally cropped) via spectacle
"""
import fcntl
import os
import struct
import subprocess
import sys
import time

DESKTOP_W, DESKTOP_H = 3840, 1080

UI_SET_EVBIT = 0x40045564
UI_SET_KEYBIT = 0x40045565
UI_SET_RELBIT = 0x40045566
UI_SET_ABSBIT = 0x40045567
UI_SET_PROPBIT = 0x4004556E
UI_DEV_SETUP = 0x405C5503
UI_ABS_SETUP = 0x401C5504
UI_DEV_CREATE = 0x5501
UI_DEV_DESTROY = 0x5502

EV_SYN, EV_KEY, EV_REL, EV_ABS = 0, 1, 2, 3
SYN_REPORT = 0
ABS_X, ABS_Y = 0, 1
REL_WHEEL = 8
BTN = {"left": 0x110, "right": 0x111, "middle": 0x112}
INPUT_PROP_POINTER = 0


class Pointer:
    def __init__(self):
        self.fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_KEY)
        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_ABS)
        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_REL)
        fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_SYN)
        for code in BTN.values():
            fcntl.ioctl(self.fd, UI_SET_KEYBIT, code)
        fcntl.ioctl(self.fd, UI_SET_RELBIT, REL_WHEEL)
        fcntl.ioctl(self.fd, UI_SET_ABSBIT, ABS_X)
        fcntl.ioctl(self.fd, UI_SET_ABSBIT, ABS_Y)
        fcntl.ioctl(self.fd, UI_SET_PROPBIT, INPUT_PROP_POINTER)
        for code, maximum in ((ABS_X, DESKTOP_W - 1), (ABS_Y, DESKTOP_H - 1)):
            fcntl.ioctl(self.fd, UI_ABS_SETUP, struct.pack("<HH6i", code, 0, 0, 0, maximum, 0, 0, 0))
        setup = struct.pack("<HHHH80sI", 0x06, 0x1234, 0x5678, 1, b"nova-test-pointer", 0)
        fcntl.ioctl(self.fd, UI_DEV_SETUP, setup)
        fcntl.ioctl(self.fd, UI_DEV_CREATE)
        time.sleep(0.8)  # let the compositor pick the device up
        self.x, self.y = 0, 0

    def emit(self, etype, code, value):
        os.write(self.fd, struct.pack("<qqHHi", 0, 0, etype, code, value))

    def syn(self):
        self.emit(EV_SYN, SYN_REPORT, 0)

    def move(self, x, y):
        self.x, self.y = int(x), int(y)
        self.emit(EV_ABS, ABS_X, self.x)
        self.emit(EV_ABS, ABS_Y, self.y)
        self.syn()

    def glide(self, x1, y1, x2, y2, ms):
        steps = max(2, int(ms / 7))
        for i in range(steps + 1):
            t = i / steps
            self.move(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)
            time.sleep(ms / 1000 / steps)

    def button(self, name, down):
        self.emit(EV_KEY, BTN[name], 1 if down else 0)
        self.syn()

    def wheel(self, n):
        for _ in range(abs(n)):
            self.emit(EV_REL, REL_WHEEL, 1 if n > 0 else -1)
            self.syn()
            time.sleep(0.05)

    def close(self):
        fcntl.ioctl(self.fd, UI_DEV_DESTROY)
        os.close(self.fd)


def shot(path, crop):
    tmp = "/tmp/_vp_shot.png"
    subprocess.run(["spectacle", "-b", "-n", "-f", "-o", tmp], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    from PIL import Image
    im = Image.open(tmp)
    if crop:
        x, y, w, h = crop
        im = im.crop((x, y, x + w, y + h))
    im.save(path)


def main(argv):
    p = Pointer()
    try:
        i = 0
        while i < len(argv):
            cmd = argv[i]
            if cmd == "move":
                p.move(float(argv[i + 1]), float(argv[i + 2])); i += 3
            elif cmd == "glide":
                p.glide(*[float(v) for v in argv[i + 1:i + 6]]); i += 6
            elif cmd in ("down", "up"):
                p.button(argv[i + 1], cmd == "down"); i += 2
            elif cmd == "click":
                p.button(argv[i + 1], True); time.sleep(0.06); p.button(argv[i + 1], False); i += 2
            elif cmd == "wheel":
                p.wheel(int(argv[i + 1])); i += 2
            elif cmd == "sleep":
                time.sleep(float(argv[i + 1])); i += 2
            elif cmd == "shot":
                path = argv[i + 1]
                crop = None
                if i + 5 < len(argv) + 1 and all(a.lstrip("-").isdigit() for a in argv[i + 2:i + 6]) and len(argv[i + 2:i + 6]) == 4:
                    crop = [int(a) for a in argv[i + 2:i + 6]]
                    i += 6
                else:
                    i += 2
                shot(path, crop)
            else:
                raise SystemExit(f"unknown action {cmd}")
    finally:
        p.close()


if __name__ == "__main__":
    main(sys.argv[1:])
