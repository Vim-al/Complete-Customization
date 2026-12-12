#!/usr/bin/env python3
"""Runs the Fluid Motion effects inside Qt's QJSEngine against a mocked KWin API."""
import sys
from pathlib import Path
from PyQt6.QtCore import QCoreApplication
from PyQt6.QtQml import QJSEngine

ROOT = Path(__file__).resolve().parent.parent

MOCK = r"""
var failures = [];
function check(cond, msg) { if (!cond) failures.push(msg); }
var fakeNow = 1000000;
Date.now = function () { return fakeNow; };

function Signal() { this.handlers = []; }
Signal.prototype.connect = function (f) { this.handlers.push(f); };
Signal.prototype.emit = function () { var a = arguments; this.handlers.forEach(function (h) { h.apply(null, a); }); };

var Effect = { Opacity: 0, Brightness: 1, Saturation: 2, Scale: 3, Rotation: 4, Position: 5, Size: 6,
    Translation: 7, Clip: 8, Generic: 9, CrossFadePrevious: 10,
    WindowAddedGrabRole: 101, WindowClosedGrabRole: 102, WindowForceBlurRole: 103, WindowForceBackgroundContrastRole: 104 };
var QEasingCurve = { Linear: 0, OutQuad: 2, OutCubic: 6, OutQuart: 10, OutQuint: 14, InSine: 15, OutExpo: 22, OutBack: 34 };
var config = {};
var effect = {
    configChanged: new Signal(), animationEnded: new Signal(),
    readConfig: function (k, d) { return Object.prototype.hasOwnProperty.call(config, k) ? config[k] : undefined; },
    isGrabbed: function (w, r) { return !!(w.grabs && w.grabs[r]); }
};
var effects = { windowAdded: new Signal(), windowClosed: new Signal(), windowDataChanged: new Signal(),
    startupAdded: new Signal(), startupRemoved: new Signal(),
    stackingOrder: [], hasActiveFullScreenEffect: false, cursorPos: { x: 960, y: 1070 } };
function animationTime(ms) { return ms; }

var calls = [], active = {}, nextId = 1;
function isVal(v) {
    if (typeof v === "number") return isFinite(v);
    return v && typeof v.value1 === "number" && isFinite(v.value1) && typeof v.value2 === "number" && isFinite(v.value2);
}
function animate(o) {
    check(o.window, "animate without window");
    var list = o.animations || [o];
    var ids = [];
    list.forEach(function (a) {
        var duration = a.duration !== undefined ? a.duration : o.duration;
        check(typeof duration === "number" && duration > 0 && isFinite(duration), "bad duration " + duration);
        check(typeof a.type === "number", "animation type missing/undefined");
        var curve = ("curve" in a) ? a.curve : o.curve;
        check(curve === undefined || typeof curve === "number", "curve key present but not a number");
        if ("curve" in a || "curve" in o) check(typeof curve === "number", "undefined curve constant");
        check(!("from" in a) || isVal(a.from), "bad from for type " + a.type + ": " + JSON.stringify(a.from));
        check(!("to" in a) || isVal(a.to), "bad to for type " + a.type + ": " + JSON.stringify(a.to));
        check(a.duration === undefined, "per-animation duration breaks shared end frame");
        var id = nextId++; active[id] = true; ids.push(id);
    });
    calls.push({ window: o.window, animations: list, duration: o.duration, curve: o.curve, ids: ids });
    return ids;
}
function cancel(ids) { var ok = false; [].concat(ids).forEach(function (i) { if (active[i]) { delete active[i]; ok = true; } }); return ok; }
function retarget(ids, target, ms) { check(ids !== undefined, "retarget(undefined)"); return [].concat(ids).some(function (i) { return active[i]; }); }
function redirect() { return false; }

function makeWindow(props) {
    var w = { windowClass: "org.kde.dolphin org.kde.dolphin", tag: "", hasDecoration: true, popupWindow: false,
        lockScreen: false, outline: false, managed: true, normalWindow: true, dialog: false, modal: false, utility: false,
        visible: true, skipsCloseAnimation: false, deleted: false, minimized: false, onCurrentDesktop: true,
        fullScreen: false, move: false, resize: false, screen: null,
        geometry: { x: 400, y: 200, width: 1000, height: 700 }, data: {}, grabs: {},
        windowFrameGeometryChanged: new Signal(), windowMaximizedStateAboutToChange: new Signal(),
        windowMaximizedStateChanged: new Signal(), windowFullScreenChanged: new Signal(),
        windowStartUserMovedResized: new Signal(), windowFinishUserMovedResized: new Signal() };
    w.setData = function (r, v) { w.data[r] = v; };
    for (var k in props) w[k] = props[k];
    return w;
}
function last() { return calls[calls.length - 1]; }
function find(call, type) { return call.animations.filter(function (a) { return a.type === type; })[0]; }
"""

WINDOWS_TESTS = r"""
// 1. normal window opens from the cursor with a spring
var w = makeWindow({});
effects.windowAdded.emit(w);
var c = last();
check(c && c.window === w, "open: no animation");
var s = find(c, Effect.Scale), t = find(c, Effect.Translation), o = find(c, Effect.Opacity);
check(s.from === 0.86 && s.to === 1.0 && s.curve === QEasingCurve.OutBack, "open: scale wrong " + JSON.stringify(s));
check(o.from === 0 && o.to === 1, "open: opacity wrong");
var len = Math.hypot(t.from.value1, t.from.value2);
check(len > 50 && len <= 140.0001, "open: launch offset not clamped/sane " + len);
check(t.from.value2 > 0, "open: should rise from the cursor below");
check(w.data[Effect.WindowForceBlurRole] === true, "open: blur role not forced");
effect.animationEnded.emit(w, 0);
check(w.data[Effect.WindowForceBlurRole] === null, "open: blur role not restored");

// 2. closing mid-open cancels the open animation and shrinks/fades/desaturates
var n = calls.length;
effects.windowAdded.emit(w);
var openIds = last().ids;
effects.windowClosed.emit(w);
check(openIds.every(function (i) { return !active[i]; }), "close: open animation not cancelled");
c = last();
check(calls.length === n + 2, "close: no animation");
check(find(c, Effect.Scale).to === 0.88, "close: scale");
check(find(c, Effect.Opacity).to === 0, "close: opacity");
check(find(c, Effect.Saturation) && find(c, Effect.Saturation).to === 0.5, "close: saturation");
check(find(c, Effect.Translation).to.value2 === 14, "close: sink");

// 3. dialogs are subtler and quicker
var d = makeWindow({ dialog: true, normalWindow: false });
effects.windowAdded.emit(d);
check(find(last(), Effect.Scale).from >= 0.92 && last().duration < 380, "dialog: not subtler");

// 4. popups, grabbed windows, fullscreen effects -> untouched
n = calls.length;
effects.windowAdded.emit(makeWindow({ hasDecoration: false, popupWindow: true }));
var g = makeWindow({}); g.grabs[Effect.WindowAddedGrabRole] = true; effects.windowAdded.emit(g);
effects.hasActiveFullScreenEffect = true; effects.windowAdded.emit(makeWindow({})); effects.hasActiveFullScreenEffect = false;
effects.windowAdded.emit(makeWindow({ windowClass: "ksplashqml ksplashqml" }));
effects.windowAdded.emit(makeWindow({ windowClass: "plasmashell plasmashell", hasDecoration: false }));
check(calls.length === n, "filters: animated something that should be skipped");

// 5. another effect grabbing after us cancels our animation
var sw = makeWindow({ modal: true, dialog: true, normalWindow: false });
effects.windowAdded.emit(sw);
var ids = last().ids;
sw.grabs[Effect.WindowAddedGrabRole] = true;
effects.windowDataChanged.emit(sw, Effect.WindowAddedGrabRole);
check(ids.every(function (i) { return !active[i]; }), "grab: animation not cancelled");

// 6. cursor on another monitor -> no launch offset
var m = makeWindow({ screen: { geometry: { x: 1920, y: 0, width: 1920, height: 1080 } }, geometry: { x: 2200, y: 200, width: 800, height: 600 } });
effects.windowAdded.emit(m);
t = find(last(), Effect.Translation);
check(t.from.value1 === 0 && t.from.value2 === 0, "multi-monitor: offset should be zero");

// 7. launching from a dock icon zooms the window out of that icon
var dock = makeWindow({ dock: true, normalWindow: false, hasDecoration: false, geometry: { x: 0, y: 1016, width: 1920, height: 64 } });
effects.stackingOrder = [dock];
effects.cursorPos = { x: 700, y: 1048 };
effects.startupAdded.emit("kwin-1", null);
fakeNow += 900;
var z = makeWindow({ geometry: { x: 460, y: 190, width: 1000, height: 700 } });
effects.windowAdded.emit(z);
c = last();
s = find(c, Effect.Scale); t = find(c, Effect.Translation);
check(c.window === z && c.duration === 460, "dock zoom: not used");
check(Math.abs(s.from - 64 * 0.7 / 1000) < 1e-9 && s.to === 1.0, "dock zoom: scale should start at icon size " + s.from);
check(t.from.value1 === 700 - 960 && t.from.value2 === 1048 - 540, "dock zoom: should start on the icon " + JSON.stringify(t.from));

// 8. a launch is consumed by exactly one window
effects.windowAdded.emit(makeWindow({}));
check(find(last(), Effect.Scale).from === 0.86, "dock zoom: launch reused by a second window");

// 9. dialogs don't consume the launch; the app's main window does
effects.startupAdded.emit("kwin-2", null);
effects.windowAdded.emit(makeWindow({ dialog: true, normalWindow: false }));
check(find(last(), Effect.Scale).from >= 0.92, "dock zoom: dialog took the launch");
effects.windowAdded.emit(makeWindow({}));
check(last().duration === 460, "dock zoom: main window after dialog not zoomed");

// 10. feedback cleared just before the window shows -> still zooms; long after -> not
effects.startupAdded.emit("kwin-3", null); effects.startupRemoved.emit("kwin-3"); fakeNow += 300;
effects.windowAdded.emit(makeWindow({}));
check(last().duration === 460, "dock zoom: grace period after startupRemoved not honoured");
effects.startupAdded.emit("kwin-4", null); effects.startupRemoved.emit("kwin-4"); fakeNow += 3000;
effects.windowAdded.emit(makeWindow({}));
check(last().duration !== 460, "dock zoom: stale launch used after feedback ended");

// 11. launches time out, and keyboard launches (cursor not on a dock) don't zoom
effects.startupAdded.emit("kwin-5", null); fakeNow += 16000;
effects.windowAdded.emit(makeWindow({}));
check(last().duration !== 460, "dock zoom: timed-out launch used");
effects.cursorPos = { x: 700, y: 500 };
effects.startupAdded.emit("kwin-6", null);
effects.windowAdded.emit(makeWindow({}));
check(last().duration !== 460, "dock zoom: launch with cursor off the dock zoomed");

// 12. app menu popups count as launch sources too
var menu = makeWindow({ appletPopup: true, normalWindow: false, hasDecoration: false, geometry: { x: 0, y: 400, width: 600, height: 600 } });
effects.stackingOrder = [menu];
effects.cursorPos = { x: 300, y: 600 };
effects.startupAdded.emit("kwin-7", null);
effects.windowAdded.emit(makeWindow({}));
check(last().duration === 460 && Math.abs(find(last(), Effect.Scale).from - 0.04) < 1e-9, "menu zoom: not used");
effects.stackingOrder = [];
effects.cursorPos = { x: 960, y: 1070 };

// 13. explicit config values are honoured, launch-from-cursor can be disabled
config = { OpenDuration: 500, CloseDuration: 0, OpenScale: 0.7, Springy: false, LaunchFromCursor: false, CloseSaturation: 1.0 };
effect.configChanged.emit();
var w2 = makeWindow({});
effects.windowAdded.emit(w2);
c = last();
check(c.duration === 500 && find(c, Effect.Scale).from === 0.7 && find(c, Effect.Scale).curve === QEasingCurve.OutQuint, "config: not applied");
check(find(c, Effect.Translation).from.value1 === 0, "config: LaunchFromCursor=false ignored");
effects.windowClosed.emit(w2);
check(last().duration === 230 && !find(last(), Effect.Saturation), "config: 0 duration should mean default / saturation 1 = off");

// 14. icon zoom can be switched off
config = { IconLaunchZoom: false };
effect.configChanged.emit();
effects.stackingOrder = [dock];
effects.cursorPos = { x: 700, y: 1048 };
effects.startupAdded.emit("kwin-8", null);
effects.windowAdded.emit(makeWindow({}));
check(find(last(), Effect.Scale).from === 0.86, "config: IconLaunchZoom=false ignored");
"""

GEOMETRY_TESTS = r"""
var existing = makeWindow({});
effects.stackingOrder = [existing];
"""  # stackingOrder must be set before the effect is constructed

GEOMETRY_TESTS_AFTER = r"""
function age(w) { w.fluidCreatedAt = fakeNow - 5000; }
function setGeo(w, g) { var old = w.geometry; w.geometry = g; w.windowFrameGeometryChanged.emit(w, old); }

// 1. maximize: crossfade + size/translation, no tile animation on top
var w = makeWindow({}); effects.windowAdded.emit(w); age(w);
var n = calls.length;
w.windowMaximizedStateAboutToChange.emit(w, true, true);
check(find(last(), Effect.CrossFadePrevious), "maximize: no crossfade");
setGeo(w, { x: 0, y: 0, width: 1920, height: 1040 });
check(calls.length === n + 1, "maximize: tile animation fired during maximize");
w.windowMaximizedStateChanged.emit(w, true, true);
var c = last();
var sz = find(c, Effect.Size);
check(sz && sz.from.value1 === 1000 && sz.to.value1 === 1920 && c.curve === QEasingCurve.OutQuint, "maximize: size anim wrong");
check(c.duration === 300, "maximize: duration");

// 2. geometry change long after maximize -> tiling animation (quick tile right)
var t2 = makeWindow({}); effects.windowAdded.emit(t2); age(t2);
fakeNow += 100;
setGeo(t2, { x: 960, y: 0, width: 960, height: 1040 });
c = last();
check(c.window === t2, "tile: no animation");
var tr = find(c, Effect.Translation), sc = find(c, Effect.Scale);
// old center (900,550) new center (1440,520)
check(Math.abs(tr.from.value1 - (900 - 1440)) < 0.01 && Math.abs(tr.from.value2 - (550 - 520)) < 0.01, "tile: translation " + JSON.stringify(tr.from));
check(Math.abs(sc.from.value1 - 1000 / 960) < 1e-6 && Math.abs(sc.from.value2 - 700 / 1040) < 1e-6, "tile: scale " + JSON.stringify(sc.from));

// 3. chained tile mid-animation continues from the on-screen position
fakeNow += 80; // part way through 320ms
var firstIds = c.ids;
setGeo(t2, { x: 0, y: 0, width: 960, height: 1040 });
c = last();
check(firstIds.every(function (i) { return !active[i]; }), "chain: previous not cancelled");
tr = find(c, Effect.Translation);
// visual centre must lie between old (900) and the intermediate target (1440), not jump to 1440
var visualCenterX = tr.from.value1 + 480;
check(visualCenterX > 900 && visualCenterX < 1440, "chain: should start from visual position, got centre " + visualCenterX);

// 4. interactive move/resize -> no animation; late small commit ignored; big snap animated
var i = makeWindow({}); effects.windowAdded.emit(i); age(i);
n = calls.length;
i.windowStartUserMovedResized.emit(i); i.move = true;
setGeo(i, { x: 500, y: 300, width: 1000, height: 700 });
i.move = false; i.windowFinishUserMovedResized.emit(i);
setGeo(i, { x: 500, y: 300, width: 1010, height: 705 });
check(calls.length === n, "interactive: animated a user move or a late commit");
setGeo(i, { x: 0, y: 0, width: 960, height: 1040 });
check(calls.length === n + 1, "interactive: quick-tile snap after drag not animated");

// 5. fullscreen transitions are left to the fullscreen effect
var f = makeWindow({ screen: { geometry: { x: 0, y: 0, width: 1920, height: 1080 } } }); effects.windowAdded.emit(f); age(f);
n = calls.length;
setGeo(f, { x: 0, y: 0, width: 1920, height: 1080 });
f.fullScreen = true; f.windowFullScreenChanged.emit(f);
f.fullScreen = false; setGeo(f, { x: 400, y: 200, width: 1000, height: 700 });
f.windowFullScreenChanged.emit(f);
check(calls.length === n, "fullscreen: animated a fullscreen transition");

// 6. tiny jitter, excluded classes, brand new windows, minimized, overview -> untouched
var j = makeWindow({}); effects.windowAdded.emit(j); age(j);
var k = makeWindow({ windowClass: "yakuake org.kde.yakuake" }); effects.windowAdded.emit(k); age(k);
var nw = makeWindow({}); effects.windowAdded.emit(nw);
var mn = makeWindow({ minimized: true }); effects.windowAdded.emit(mn); age(mn);
var ov = makeWindow({}); effects.windowAdded.emit(ov); age(ov);
n = calls.length;
setGeo(j, { x: 402, y: 201, width: 1001, height: 700 });
setGeo(k, { x: 0, y: 0, width: 1920, height: 500 });
setGeo(nw, { x: 0, y: 0, width: 800, height: 600 });
setGeo(mn, { x: 0, y: 0, width: 800, height: 600 });
effects.hasActiveFullScreenEffect = true; setGeo(ov, { x: 0, y: 0, width: 800, height: 600 }); effects.hasActiveFullScreenEffect = false;
check(calls.length === n, "filters: animated something that should be skipped");

// 7. pre-existing windows are managed too
age(existing); n = calls.length;
setGeo(existing, { x: 10, y: 10, width: 600, height: 400 });
check(calls.length === n + 1, "existing windows not managed");

// 8. resize half-way through a maximize cancels it
var r = makeWindow({}); effects.windowAdded.emit(r); age(r);
r.windowMaximizedStateAboutToChange.emit(r, true, true);
setGeo(r, { x: 0, y: 0, width: 1920, height: 1040 });
r.windowMaximizedStateChanged.emit(r, true, true);
var maxIds = last().ids;
fakeNow += 50;
setGeo(r, { x: 0, y: 0, width: 1700, height: 1040 });
check(maxIds.every(function (i) { return !active[i]; }), "maximize: not cancelled on mid-way resize");
"""


def run(effect_id, pre, post):
    engine = QJSEngine()
    def ev(src, name):
        res = engine.evaluate(src, name)
        if res.isError():
            raise SystemExit(f"[{effect_id}] JS error in {name}: {res.toString()} (line {res.property('lineNumber').toInt()})")
    ev(MOCK, "mock.js")
    ev(pre, "pre.js")
    ev((ROOT / effect_id / "contents/code/main.js").read_text(), f"{effect_id}/main.js")
    ev(post, "tests.js")
    failures = engine.evaluate("failures").toVariant()
    count = engine.evaluate("calls.length").toInt()
    if failures:
        print(f"[{effect_id}] FAIL ({len(failures)}):")
        for f in failures:
            print("   -", f)
        return False
    print(f"[{effect_id}] all checks passed ({count} animate() calls validated)")
    return True


app = QCoreApplication(sys.argv)
ok = run("fluid_windows", "", WINDOWS_TESTS)
ok = run("fluid_geometry", GEOMETRY_TESTS, GEOMETRY_TESTS_AFTER) and ok
sys.exit(0 if ok else 1)
