/*
    Fluid Geometry - smooth maximize, tiling, snapping and screen-move
    animations for KWin.

    Maximize handling is based on KWin's Maximize effect:
    SPDX-FileCopyrightText: 2012 Martin Gräßlin <mgraesslin@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

"use strict";

const DEFAULT_EXCLUDED = "krunner,yakuake,plasmashell,spectacle,xwaylandvideobridge";

// How long after a maximize/fullscreen/creation event we leave a window's
// geometry changes alone, so we never fight the dedicated effects.
const MAXIMIZE_QUIET_MS = 1000;
const FULLSCREEN_QUIET_MS = 1000;
const NEW_WINDOW_QUIET_MS = 500;
const INTERACTIVE_SETTLE_MS = 400;
const MIN_DELTA_PX = 4;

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

function msSince(timestamp, now) {
    if (!timestamp) {
        return Infinity;
    }
    const delta = now - timestamp;
    // Guard against wall-clock jumps.
    return delta < 0 ? Infinity : delta;
}

function copyRect(rect) {
    return { x: rect.x, y: rect.y, width: rect.width, height: rect.height };
}

function lerp(a, b, t) {
    return a + (b - a) * t;
}

// Same shape as QEasingCurve.OutQuint, used to find where a running tile
// animation currently is so a new one can continue from there seamlessly.
function outQuint(t) {
    const inv = 1 - Math.min(1, Math.max(0, t));
    return 1 - inv * inv * inv * inv * inv;
}

class FluidGeometryEffect {
    constructor() {
        this.loadConfig();

        effect.configChanged.connect(this.loadConfig.bind(this));
        effect.animationEnded.connect(this.restoreForceBlurState.bind(this));

        effects.windowAdded.connect(this.manage.bind(this));
        for (const window of effects.stackingOrder) {
            this.manage(window);
        }
    }

    loadConfig() {
        this.maximizeDuration = animationTime(readNumber("MaximizeDuration", 300, true));
        this.tileDuration = animationTime(readNumber("TileDuration", 320, true));
        this.animateTiling = readBool("AnimateTiling", true);

        let excluded = effect.readConfig("ExcludedWindowClasses", DEFAULT_EXCLUDED);
        if (typeof excluded !== "string") {
            excluded = DEFAULT_EXCLUDED;
        }
        this.excludedClasses = excluded.split(",")
            .map(entry => entry.trim().toLowerCase())
            .filter(entry => entry.length > 0);
    }

    manage(window) {
        window.fluidCreatedAt = Date.now();
        window.windowFrameGeometryChanged.connect(this.onWindowFrameGeometryChanged.bind(this));
        window.windowMaximizedStateAboutToChange.connect(this.onWindowMaximizedStateAboutToChange.bind(this));
        window.windowMaximizedStateChanged.connect(this.onWindowMaximizedStateChanged.bind(this));
        window.windowFullScreenChanged.connect(this.onWindowFullScreenChanged.bind(this));
        window.windowStartUserMovedResized.connect(this.onWindowStartUserMovedResized.bind(this));
        window.windowFinishUserMovedResized.connect(this.onWindowFinishUserMovedResized.bind(this));
    }

    restoreForceBlurState(window) {
        window.setData(Effect.WindowForceBlurRole, null);
    }

    // ---- Maximize ---------------------------------------------------------

    onWindowMaximizedStateAboutToChange(window) {
        window.fluidMaximizeRequestedAt = Date.now();
        this.cancelTileAnimation(window);

        if (!window.visible) {
            delete window.fluidMaximizeFrom;
            return;
        }

        window.fluidMaximizeFrom = copyRect(window.geometry);

        if (window.fluidMaximize1) {
            cancel(window.fluidMaximize1);
            delete window.fluidMaximize1;
        }
        let couldRetarget = false;
        if (window.fluidMaximize2) {
            couldRetarget = retarget(window.fluidMaximize2, 1.0, this.maximizeDuration);
        }
        if (!couldRetarget) {
            window.fluidMaximize2 = animate({
                window: window,
                duration: this.maximizeDuration,
                animations: [{
                    type: Effect.CrossFadePrevious,
                    from: 0.0,
                    to: 1.0,
                    curve: QEasingCurve.OutCubic
                }]
            });
        }
    }

    onWindowMaximizedStateChanged(window) {
        const now = Date.now();
        window.fluidMaximizeChangedAt = now;
        this.cancelTileAnimation(window);

        if (!window.visible || !window.fluidMaximizeFrom) {
            return;
        }

        const oldGeometry = window.fluidMaximizeFrom;
        const newGeometry = window.geometry;
        window.setData(Effect.WindowForceBlurRole, true);
        window.fluidMaximize1 = animate({
            window: window,
            duration: this.maximizeDuration,
            curve: QEasingCurve.OutQuint,
            animations: [{
                type: Effect.Size,
                from: { value1: oldGeometry.width, value2: oldGeometry.height },
                to: { value1: newGeometry.width, value2: newGeometry.height }
            }, {
                type: Effect.Translation,
                from: {
                    value1: oldGeometry.x - newGeometry.x - (newGeometry.width / 2 - oldGeometry.width / 2),
                    value2: oldGeometry.y - newGeometry.y - (newGeometry.height / 2 - oldGeometry.height / 2)
                },
                to: { value1: 0, value2: 0 }
            }]
        });
        window.fluidMaximizeEndsAt = now + this.maximizeDuration;

        // Make all animations end on the same frame so the forced blur role
        // isn't dropped early.
        if (window.fluidMaximize2) {
            retarget(window.fluidMaximize2, 1.0, this.maximizeDuration);
        }
    }

    cancelMaximizeAnimation(window) {
        let cancelled = false;
        if (window.fluidMaximize1) {
            cancelled = cancel(window.fluidMaximize1) || cancelled;
            delete window.fluidMaximize1;
        }
        if (window.fluidMaximize2) {
            cancelled = cancel(window.fluidMaximize2) || cancelled;
            delete window.fluidMaximize2;
        }
        delete window.fluidMaximizeEndsAt;
        if (cancelled) {
            this.restoreForceBlurState(window);
        }
    }

    // ---- Fullscreen / interactive bookkeeping -----------------------------

    onWindowFullScreenChanged(window) {
        // The fullscreen effect owns this transition.
        window.fluidFullScreenChangedAt = Date.now();
        this.cancelTileAnimation(window);
    }

    onWindowStartUserMovedResized(window) {
        window.fluidInteractive = true;
        this.cancelTileAnimation(window);
    }

    onWindowFinishUserMovedResized(window) {
        window.fluidInteractive = false;
        window.fluidInteractiveEndedAt = Date.now();
    }

    // ---- Geometry changes -------------------------------------------------

    onWindowFrameGeometryChanged(window, oldGeometry) {
        const now = Date.now();

        if (window.fluidMaximize1 && window.fluidMaximizeEndsAt && now < window.fluidMaximizeEndsAt) {
            const geometry = window.geometry;
            const sizeChanged = geometry.width != oldGeometry.width || geometry.height != oldGeometry.height;
            const from = window.fluidMaximizeFrom;
            const isMaximizeStep = from && from.width == oldGeometry.width && from.height == oldGeometry.height;
            // Cancel the maximize animation if the window got resized halfway through it.
            if (sizeChanged && !isMaximizeStep) {
                this.cancelMaximizeAnimation(window);
            }
            return;
        }

        if (this.shouldAnimateTiling(window, oldGeometry, now)) {
            this.animateTile(window, oldGeometry, now);
        }
    }

    isExcluded(window) {
        const windowClass = String(window.windowClass || "").toLowerCase();
        return windowClass.split(" ").some(part => this.excludedClasses.includes(part));
    }

    coversScreen(window, rect) {
        const screen = window.screen;
        const screenGeometry = screen ? screen.geometry : null;
        if (!screenGeometry || typeof screenGeometry.width !== "number") {
            return false;
        }
        return Math.abs(rect.x - screenGeometry.x) < 1
            && Math.abs(rect.y - screenGeometry.y) < 1
            && Math.abs(rect.width - screenGeometry.width) < 1
            && Math.abs(rect.height - screenGeometry.height) < 1;
    }

    shouldAnimateTiling(window, oldGeometry, now) {
        if (!this.animateTiling || effects.hasActiveFullScreenEffect) {
            return false;
        }
        if (!window.managed || !window.visible || window.deleted || window.minimized || !window.onCurrentDesktop) {
            return false;
        }
        if (!(window.normalWindow || window.dialog) || window.fullScreen) {
            return false;
        }
        // Interactive move/resize already follows the pointer 1:1.
        if (window.move || window.resize || window.fluidInteractive) {
            return false;
        }
        if (msSince(window.fluidMaximizeRequestedAt, now) < MAXIMIZE_QUIET_MS
                || msSince(window.fluidMaximizeChangedAt, now) < MAXIMIZE_QUIET_MS
                || msSince(window.fluidFullScreenChangedAt, now) < FULLSCREEN_QUIET_MS) {
            return false;
        }
        // Freshly mapped windows often get placed/resized right away; the
        // open animation covers that.
        if (msSince(window.fluidCreatedAt, now) < NEW_WINDOW_QUIET_MS) {
            return false;
        }
        if (this.isExcluded(window)) {
            return false;
        }

        const geometry = window.geometry;
        if (!(oldGeometry.width > 0 && oldGeometry.height > 0 && geometry.width > 0 && geometry.height > 0)) {
            return false;
        }
        const dx = geometry.x - oldGeometry.x;
        const dy = geometry.y - oldGeometry.y;
        const dw = geometry.width - oldGeometry.width;
        const dh = geometry.height - oldGeometry.height;
        if (Math.max(Math.abs(dx), Math.abs(dy), Math.abs(dw), Math.abs(dh)) < MIN_DELTA_PX) {
            return false;
        }
        if (this.coversScreen(window, oldGeometry) || this.coversScreen(window, geometry)) {
            return false;
        }

        // Right after an interactive resize, clients may still commit a
        // slightly different final size. Only animate real snaps (quick tile).
        if (msSince(window.fluidInteractiveEndedAt, now) < INTERACTIVE_SETTLE_MS) {
            const bigChange = Math.abs(dw) > oldGeometry.width * 0.15
                || Math.abs(dh) > oldGeometry.height * 0.15;
            if (!bigChange) {
                return false;
            }
        }
        return true;
    }

    // Where the window currently appears on screen if a tile animation is
    // in flight, so chained moves (e.g. Meta+Left, Meta+Left) don't jump.
    visualGeometry(window, oldGeometry, now) {
        const state = window.fluidTileState;
        if (!state || !window.fluidTile) {
            return copyRect(oldGeometry);
        }
        const t = (now - state.startedAt) / state.duration;
        if (!(t >= 0 && t < 1)) {
            return copyRect(oldGeometry);
        }
        const p = outQuint(t);
        return {
            x: lerp(state.from.x, state.to.x, p),
            y: lerp(state.from.y, state.to.y, p),
            width: lerp(state.from.width, state.to.width, p),
            height: lerp(state.from.height, state.to.height, p)
        };
    }

    animateTile(window, oldGeometry, now) {
        const from = this.visualGeometry(window, oldGeometry, now);
        const to = copyRect(window.geometry);

        if (window.fluidTile) {
            cancel(window.fluidTile);
            delete window.fluidTile;
        }

        const fromCenterX = from.x + from.width / 2;
        const fromCenterY = from.y + from.height / 2;
        const toCenterX = to.x + to.width / 2;
        const toCenterY = to.y + to.height / 2;

        window.setData(Effect.WindowForceBlurRole, true);
        window.fluidTile = animate({
            window: window,
            duration: this.tileDuration,
            curve: QEasingCurve.OutQuint,
            animations: [{
                type: Effect.Translation,
                from: { value1: fromCenterX - toCenterX, value2: fromCenterY - toCenterY },
                to: { value1: 0, value2: 0 }
            }, {
                type: Effect.Scale,
                from: { value1: from.width / to.width, value2: from.height / to.height },
                to: { value1: 1, value2: 1 }
            }]
        });
        window.fluidTileState = { from: from, to: to, startedAt: now, duration: this.tileDuration };
    }

    cancelTileAnimation(window) {
        if (window.fluidTile) {
            if (cancel(window.fluidTile)) {
                this.restoreForceBlurState(window);
            }
            delete window.fluidTile;
        }
        delete window.fluidTileState;
    }
}

new FluidGeometryEffect();
