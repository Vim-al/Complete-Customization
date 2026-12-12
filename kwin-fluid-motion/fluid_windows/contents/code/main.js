/*
    Fluid Windows - macOS-style (and then some) open/close animations for KWin.

    Based on KWin's Scale effect:
    SPDX-FileCopyrightText: 2018, 2021 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

"use strict";

const blacklist = {
    // The logout screen has to be animated only by the logout effect.
    "ksmserver ksmserver": [],
    "ksmserver-logout-greeter ksmserver-logout-greeter": [],

    // KDE Plasma splash screen has to be animated only by the login effect.
    "ksplashqml ksplashqml": [],

    "spectacle org.kde.spectacle": ["region-editor"],
};

// readConfig() ignores its default once a main.xml exists and returns
// undefined for unknown keys, so validate everything we read.
function readNumber(key, fallback, zeroIsDefault) {
    const raw = effect.readConfig(key, fallback);
    if (raw === undefined || raw === null || raw === "") {
        return fallback;
    }
    const value = Number(raw);
    if (!Number.isFinite(value) || value < 0 || (zeroIsDefault && value === 0)) {
        return fallback;
    }
    return value;
}

function readBool(key, fallback) {
    const value = effect.readConfig(key, fallback);
    return typeof value === "boolean" ? value : fallback;
}

function clamp(value, min, max) {
    return Math.min(max, Math.max(min, value));
}

// Slow apps (Electron, Flatpak, first launch after boot) can take several
// seconds to map their first window.
const LAUNCH_TIMEOUT_MS = 15000;
// KWin may clear the launch feedback just before the window is announced to effects.
const LAUNCH_GRACE_MS = 1500;
const MAX_PENDING_LAUNCHES = 8;

class FluidWindowsEffect {
    constructor() {
        this.launches = [];

        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.cleanupForcedRoles.bind(this));
        effects.windowAdded.connect(this.slotWindowAdded.bind(this));
        effects.windowClosed.connect(this.slotWindowClosed.bind(this));
        effects.windowDataChanged.connect(this.slotWindowDataChanged.bind(this));
        effects.startupAdded.connect(this.slotStartupAdded.bind(this));
        effects.startupRemoved.connect(this.slotStartupRemoved.bind(this));

        this.loadConfig();
    }

    loadConfig() {
        this.openDuration = animationTime(readNumber("OpenDuration", 380, true));
        this.closeDuration = animationTime(readNumber("CloseDuration", 230, true));
        this.openScale = clamp(readNumber("OpenScale", 0.86, true), 0.1, 1.0);
        this.closeScale = clamp(readNumber("CloseScale", 0.88, true), 0.1, 1.0);
        this.springy = readBool("Springy", true);
        this.launchFromCursor = readBool("LaunchFromCursor", true);
        this.originPull = clamp(readNumber("OriginPull", 0.14, false), 0, 1);
        this.maxOriginOffset = readNumber("MaxOriginOffset", 140, false);
        this.closeSink = readNumber("CloseSink", 14, false);
        this.closeSaturation = clamp(readNumber("CloseSaturation", 0.5, false), 0, 1);
        this.iconLaunchZoom = readBool("IconLaunchZoom", true);
        this.iconLaunchDuration = animationTime(readNumber("IconLaunchDuration", 460, true));
        if (!this.iconLaunchZoom) {
            this.launches = [];
        }
    }

    // ---- Launch origin tracking ------------------------------------------
    // KWin emits startupAdded the moment an app launch is requested (e.g. a
    // dock icon is clicked). If the cursor is over a panel/dock or an app menu
    // popup at that moment, it is sitting on the icon that was clicked, so we
    // remember that spot and zoom the app's first window out of it.

    launchSourceAt(point) {
        for (const window of effects.stackingOrder) {
            if (window.deleted || !(window.dock || window.appletPopup)) {
                continue;
            }
            const g = window.geometry;
            if (point.x < g.x || point.x >= g.x + g.width || point.y < g.y || point.y >= g.y + g.height) {
                continue;
            }
            // Approximate the icon size from the panel thickness.
            const size = window.dock ? clamp(Math.min(g.width, g.height) * 0.7, 24, 96) : 40;
            return { size: size };
        }
        return null;
    }

    pruneLaunches(now) {
        this.launches = this.launches.filter(launch => {
            const age = now - launch.addedAt;
            if (age < 0 || age > LAUNCH_TIMEOUT_MS) {
                return false;
            }
            return !launch.removedAt || now - launch.removedAt <= LAUNCH_GRACE_MS;
        });
    }

    slotStartupAdded(id) {
        if (!this.iconLaunchZoom) {
            return;
        }
        const cursor = effects.cursorPos;
        if (!cursor) {
            return;
        }
        const source = this.launchSourceAt(cursor);
        if (!source) {
            return;
        }
        const now = Date.now();
        this.pruneLaunches(now);
        this.launches.push({ id: id, x: cursor.x, y: cursor.y, size: source.size, addedAt: now, removedAt: 0 });
        if (this.launches.length > MAX_PENDING_LAUNCHES) {
            this.launches.shift();
        }
    }

    slotStartupRemoved(id) {
        for (const launch of this.launches) {
            if (launch.id === id && !launch.removedAt) {
                launch.removedAt = Date.now();
            }
        }
    }

    // Most recent launch still waiting for its window. KWin itself only
    // tracks the latest launch, so newest wins.
    takeLaunch(window) {
        if (this.launches.length === 0 || !window.normalWindow || FluidWindowsEffect.isDialogLike(window)) {
            return null;
        }
        this.pruneLaunches(Date.now());
        return this.launches.pop() || null;
    }

    static isAnimatedWindow(window) {
        // Most plasmashell windows must not be animated, but decorated ones
        // (e.g. applet settings dialogs) should be.
        if (window.windowClass == "plasmashell plasmashell"
                || window.windowClass == "plasmashell org.kde.plasmashell") {
            return window.hasDecoration;
        }

        const blacklistedTags = blacklist[window.windowClass];
        if (blacklistedTags && (blacklistedTags.length === 0 || blacklistedTags.includes(window.tag))) {
            return false;
        }

        if (window.hasDecoration) {
            return true;
        }

        // Combobox popups, tooltips, popup menus, etc. have their own effects.
        if (window.popupWindow) {
            return false;
        }

        if (window.lockScreen || window.outline) {
            return false;
        }

        if (!window.managed) {
            return false;
        }

        return window.normalWindow || window.dialog;
    }

    static isDialogLike(window) {
        return window.dialog || window.modal || window.utility;
    }

    // Offset that makes the window appear to grow out of the spot the user
    // clicked (taskbar, launcher, a button inside the parent window...).
    originOffset(window) {
        if (!this.launchFromCursor || this.originPull <= 0) {
            return { x: 0, y: 0 };
        }
        const cursor = effects.cursorPos;
        const geometry = window.geometry;
        if (!cursor || !geometry) {
            return { x: 0, y: 0 };
        }

        // Ignore the cursor if it's on a different monitor than the window.
        const screen = window.screen;
        const screenGeometry = screen ? screen.geometry : null;
        if (screenGeometry && typeof screenGeometry.x === "number" && typeof screenGeometry.width === "number") {
            if (cursor.x < screenGeometry.x || cursor.x >= screenGeometry.x + screenGeometry.width
                    || cursor.y < screenGeometry.y || cursor.y >= screenGeometry.y + screenGeometry.height) {
                return { x: 0, y: 0 };
            }
        }

        let dx = (cursor.x - (geometry.x + geometry.width / 2)) * this.originPull;
        let dy = (cursor.y - (geometry.y + geometry.height / 2)) * this.originPull;
        const length = Math.hypot(dx, dy);
        if (!Number.isFinite(length) || length < 1) {
            return { x: 0, y: 0 };
        }
        if (length > this.maxOriginOffset) {
            dx *= this.maxOriginOffset / length;
            dy *= this.maxOriginOffset / length;
        }
        return { x: dx, y: dy };
    }

    setupForcedRoles(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, true);
        window.setData(Effect.WindowForceBlurRole, true);
    }

    cleanupForcedRoles(window) {
        window.setData(Effect.WindowForceBackgroundContrastRole, null);
        window.setData(Effect.WindowForceBlurRole, null);
    }

    slotWindowAdded(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (!FluidWindowsEffect.isAnimatedWindow(window)) {
            return;
        }
        if (!window.visible) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowAddedGrabRole)) {
            return;
        }

        const launch = this.takeLaunch(window);
        if (launch) {
            this.zoomFromIcon(window, launch);
            return;
        }

        const dialog = FluidWindowsEffect.isDialogLike(window);
        // All sub-animations share one duration so they finish on the same
        // frame; the "feel" comes from giving each property its own curve.
        const duration = dialog ? Math.round(this.openDuration * 0.85) : this.openDuration;
        const fromScale = dialog ? Math.max(this.openScale, 0.92) : this.openScale;
        const origin = this.originOffset(window);

        this.setupForcedRoles(window);
        window.fluidOpenAnimation = animate({
            window: window,
            duration: duration,
            animations: [
                {
                    // OutBack gives a gentle spring overshoot (~1.5%) before settling.
                    type: Effect.Scale,
                    curve: this.springy ? QEasingCurve.OutBack : QEasingCurve.OutQuint,
                    from: fromScale,
                    to: 1.0
                },
                {
                    type: Effect.Translation,
                    curve: QEasingCurve.OutQuint,
                    from: { value1: origin.x, value2: origin.y },
                    to: { value1: 0, value2: 0 }
                },
                {
                    // Front-loaded fade so the overshoot happens at full opacity.
                    type: Effect.Opacity,
                    curve: QEasingCurve.OutQuart,
                    from: 0.0,
                    to: 1.0
                }
            ]
        });
    }

    // The window starts as an icon-sized thumbnail (aspect ratio preserved)
    // on the clicked icon, flies out and expands to its real geometry.
    zoomFromIcon(window, launch) {
        const g = window.geometry;
        const fromScale = clamp(launch.size / Math.max(g.width, g.height, 1), 0.02, 0.6);
        const dx = launch.x - (g.x + g.width / 2);
        const dy = launch.y - (g.y + g.height / 2);

        this.setupForcedRoles(window);
        window.fluidOpenAnimation = animate({
            window: window,
            duration: this.iconLaunchDuration,
            animations: [
                {
                    // Translation leads and scale trails, so the thumbnail
                    // leaves the dock first and then blooms into the window.
                    type: Effect.Translation,
                    curve: QEasingCurve.OutQuint,
                    from: { value1: dx, value2: dy },
                    to: { value1: 0, value2: 0 }
                },
                {
                    type: Effect.Scale,
                    curve: QEasingCurve.OutCubic,
                    from: fromScale,
                    to: 1.0
                },
                {
                    type: Effect.Opacity,
                    curve: QEasingCurve.OutQuart,
                    from: 0.25,
                    to: 1.0
                }
            ]
        });
    }

    slotWindowClosed(window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (!FluidWindowsEffect.isAnimatedWindow(window)) {
            return;
        }
        if (!window.visible || window.skipsCloseAnimation) {
            return;
        }
        if (effect.isGrabbed(window, Effect.WindowClosedGrabRole)) {
            return;
        }
        if (window.fluidOpenAnimation) {
            cancel(window.fluidOpenAnimation);
            delete window.fluidOpenAnimation;
        }

        const dialog = FluidWindowsEffect.isDialogLike(window);
        const duration = dialog ? Math.round(this.closeDuration * 0.85) : this.closeDuration;
        const toScale = dialog ? Math.max(this.closeScale, 0.92) : this.closeScale;
        const sink = dialog ? this.closeSink / 2 : this.closeSink;

        this.setupForcedRoles(window);
        const animations = [
            {
                // Responds instantly, then eases off: feels like the window
                // "drops back" into the desktop.
                type: Effect.Scale,
                curve: QEasingCurve.OutQuad,
                from: 1.0,
                to: toScale
            },
            {
                type: Effect.Translation,
                curve: QEasingCurve.OutQuad,
                from: { value1: 0, value2: 0 },
                to: { value1: 0, value2: sink }
            },
            {
                type: Effect.Opacity,
                curve: QEasingCurve.InSine,
                from: 1.0,
                to: 0.0
            }
        ];
        if (this.closeSaturation < 1) {
            animations.push({
                type: Effect.Saturation,
                curve: QEasingCurve.OutQuad,
                from: 1.0,
                to: this.closeSaturation
            });
        }

        window.fluidCloseAnimation = animate({
            window: window,
            duration: duration,
            animations: animations
        });
    }

    slotWindowDataChanged(window, role) {
        if (role == Effect.WindowAddedGrabRole) {
            if (window.fluidOpenAnimation && effect.isGrabbed(window, role)) {
                cancel(window.fluidOpenAnimation);
                delete window.fluidOpenAnimation;
                this.cleanupForcedRoles(window);
            }
        } else if (role == Effect.WindowClosedGrabRole) {
            if (window.fluidCloseAnimation && effect.isGrabbed(window, role)) {
                cancel(window.fluidCloseAnimation);
                delete window.fluidCloseAnimation;
                this.cleanupForcedRoles(window);
            }
        }
    }
}

new FluidWindowsEffect();
