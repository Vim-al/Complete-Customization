#!/usr/bin/env python3
"""Generates the KCM config.ui forms for the Fluid Motion effects."""
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent

def ms(key, label):
    return (key, label, "QSpinBox", {"suffix": " ms", "minimum": 0, "maximum": 5000, "singleStep": 10, "specialValueText": "Default"})

def dbl(key, label, lo, hi, step, decimals=2):
    return (key, label, "QDoubleSpinBox", {"minimum": lo, "maximum": hi, "singleStep": step, "decimals": decimals})

def px(key, label, hi):
    return (key, label, "QSpinBox", {"suffix": " px", "minimum": 0, "maximum": hi, "singleStep": 2})

def check(key, label):
    return (key, label, "QCheckBox", {})

FORMS = {
    "fluid_windows": ("FluidWindowsConfig", [
        ms("OpenDuration", "Open duration:"),
        ms("CloseDuration", "Close duration:"),
        dbl("OpenScale", "Open from scale:", 0.1, 1.0, 0.01),
        dbl("CloseScale", "Close to scale:", 0.1, 1.0, 0.01),
        check("Springy", "Spring overshoot when opening"),
        check("LaunchFromCursor", "Grow windows out of the cursor position"),
        dbl("OriginPull", "Cursor pull strength:", 0.0, 1.0, 0.01),
        px("MaxOriginOffset", "Max launch offset:", 1000),
        px("CloseSink", "Close sink distance:", 200),
        dbl("CloseSaturation", "Close saturation (1 = off):", 0.0, 1.0, 0.05),
        check("IconLaunchZoom", "Zoom apps out of the dock/menu icon they were launched from"),
        ms("IconLaunchDuration", "Icon zoom duration:"),
    ]),
    "fluid_geometry": ("FluidGeometryConfig", [
        ms("MaximizeDuration", "Maximize duration:"),
        check("AnimateTiling", "Animate tiling, snapping and moves between screens"),
        ms("TileDuration", "Tiling duration:"),
        ("ExcludedWindowClasses", "Excluded window classes (comma separated):", "QLineEdit", {}),
    ]),
}

def prop(name, value):
    if isinstance(value, str):
        return f'     <property name="{name}"><string>{escape(value)}</string></property>\n'
    if isinstance(value, float):
        return f'     <property name="{name}"><double>{value}</double></property>\n'
    return f'     <property name="{name}"><number>{value}</number></property>\n'

for effect_id, (cls, fields) in FORMS.items():
    rows = []
    for row, (key, label, widget, props) in enumerate(fields):
        if widget == "QCheckBox":
            rows.append(
                f'   <item row="{row}" column="0" colspan="2">\n'
                f'    <widget class="QCheckBox" name="kcfg_{key}">\n'
                f'     <property name="text"><string>{escape(label)}</string></property>\n'
                f'    </widget>\n   </item>\n')
            continue
        body = "".join(prop(k, v) for k, v in props.items())
        rows.append(
            f'   <item row="{row}" column="0">\n'
            f'    <widget class="QLabel" name="label_{key}">\n'
            f'     <property name="text"><string>{escape(label)}</string></property>\n'
            f'    </widget>\n   </item>\n'
            f'   <item row="{row}" column="1">\n'
            f'    <widget class="{widget}" name="kcfg_{key}">\n{body}    </widget>\n   </item>\n')
    ui = ('<?xml version="1.0" encoding="UTF-8"?>\n<ui version="4.0">\n'
          f' <class>{cls}</class>\n <widget class="QWidget" name="{cls}">\n'
          '  <layout class="QFormLayout" name="formLayout">\n'
          + "".join(rows) +
          '  </layout>\n </widget>\n <resources/>\n <connections/>\n</ui>\n')
    out = ROOT / effect_id / "contents" / "ui" / "config.ui"
    out.write_text(ui)
    print("wrote", out)
