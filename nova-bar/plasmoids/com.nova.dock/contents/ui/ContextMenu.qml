/*
    Nova Dock — task context menu (jump lists, window list, media, pinning, window ops).
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.taskmanager as TaskManager
import org.kde.plasma.private.mpris as Mpris

PlasmaExtras.Menu {
    id: menu

    property Item dock
    property Item task
    property var modelIndex
    property var tasksModel
    property var virtualDesktopInfo

    readonly property var atm: TaskManager.AbstractTasksModel

    visualParent: task
    placement: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge: return PlasmaExtras.Menu.RightPosedTopAlignedPopup;
        case PlasmaCore.Types.TopEdge: return PlasmaExtras.Menu.BottomPosedLeftAlignedPopup;
        case PlasmaCore.Types.RightEdge: return PlasmaExtras.Menu.LeftPosedTopAlignedPopup;
        default: return PlasmaExtras.Menu.TopPosedLeftAlignedPopup;
        }
    }

    onStatusChanged: {
        if (status === PlasmaExtras.Menu.Closed) {
            if (dock) {
                dock.menuOpen = false;
            }
            Qt.callLater(menu.destroy);
        }
    }

    function get(role: int): var {
        return tasksModel.data(modelIndex, role);
    }

    function elide(text: string): string {
        const t = String(text ?? "");
        return t.length > 56 ? t.substring(0, 54) + "…" : t;
    }

    function makeItem(parentMenu: var): var {
        return Qt.createQmlObject("import org.kde.plasma.extras as PlasmaExtras; PlasmaExtras.MenuItem {}", parentMenu);
    }

    function add(text: string, icon: var, handler: var, opts: var, parentMenu: var): var {
        const target = parentMenu ?? menu;
        const it = makeItem(target);
        it.text = text.replace(/&/g, "&&");
        if (icon) {
            it.icon = icon;
        }
        if (opts) {
            if (opts.checkable) {
                it.checkable = true;
                it.checked = !!opts.checked;
            }
            if (opts.enabled === false) {
                it.enabled = false;
            }
        }
        if (handler) {
            it.clicked.connect(handler);
        }
        target.addMenuItem(it);
        return it;
    }

    function separator(): void {
        const it = makeItem(menu);
        it.separator = true;
        menu.addMenuItem(it);
    }

    function section(text: string): void {
        const it = makeItem(menu);
        it.section = true;
        it.text = text;
        menu.addMenuItem(it);
    }

    function build(): void {
        const t = task;
        const idx = modelIndex;
        const launcherUrl = get(atm.LauncherUrlWithoutIcon);
        const url = String(launcherUrl ?? "");

        // Jump list (desktop actions)
        const jumps = dock.jumpLists[url] ?? [];
        if (jumps.length > 0) {
            section(i18n("Actions"));
            for (const a of jumps) {
                const id = a.id;
                add(a.name, a.icon || "", () => dock.runJumpAction(url, id));
            }
        }

        // Windows of a group
        if (t.isGroup) {
            section(i18n("Windows"));
            const n = tasksModel.rowCount(idx);
            for (let i = 0; i < n; ++i) {
                const ci = tasksModel.makeModelIndex(t.index, i);
                const active = tasksModel.data(ci, atm.IsActive) === true;
                const minimized = tasksModel.data(ci, atm.IsMinimized) === true;
                const title = (active ? "● " : "") + elide(tasksModel.data(ci, Qt.DisplayRole)) + (minimized ? "  " + i18n("(minimized)") : "");
                add(title, tasksModel.data(ci, Qt.DecorationRole), () => tasksModel.requestActivate(ci));
            }
        }

        // Media controls
        const player = dock.playerFor(launcherUrl, get(atm.AppPid) ?? 0);
        if (player && player.canControl && !t.isLauncher) {
            section(player.track ? elide(player.track) : i18n("Media"));
            const playing = player.playbackStatus === Mpris.PlaybackStatus.Playing;
            add(i18n("Previous Track"), "media-skip-backward", () => player.Previous(), { enabled: player.canGoPrevious });
            add(playing ? i18n("Pause") : i18n("Play"), playing ? "media-playback-pause" : "media-playback-start", () => player.PlayPause());
            add(i18n("Next Track"), "media-skip-forward", () => player.Next(), { enabled: player.canGoNext });
        }

        separator();

        if (t.isLauncher) {
            add(i18n("Open"), "system-run", () => dock.activateTask(t, 0));
        } else if (get(atm.CanLaunchNewInstance)) {
            add(i18n("New Window"), "window-new", () => dock.newInstance(t));
        }

        if (url !== "") {
            add(t.pinned ? i18n("Unpin from Dock") : i18n("Pin to Dock"), t.pinned ? "window-unpin" : "window-pin", () => dock.togglePinned(t));
        }

        if (t.isWindow) {
            if (!t.isGroup) {
                if (virtualDesktopInfo.numberOfDesktops > 1 && get(atm.IsVirtualDesktopsChangeable)) {
                    const deskItem = add(i18n("Move to Desktop"), "virtual-desktops", null);
                    const sub = Qt.createQmlObject("import org.kde.plasma.extras as PlasmaExtras; PlasmaExtras.Menu {}", deskItem);
                    sub.visualParent = deskItem.action;
                    const onAll = get(atm.IsOnAllVirtualDesktops) === true;
                    const current = get(atm.VirtualDesktops) ?? [];
                    add(i18n("All Desktops"), "", () => tasksModel.requestVirtualDesktops(idx, []), { checkable: true, checked: onAll }, sub);
                    const ids = virtualDesktopInfo.desktopIds;
                    const names = virtualDesktopInfo.desktopNames;
                    for (let i = 0; i < ids.length; ++i) {
                        const did = ids[i];
                        add((i + 1) + ". " + names[i], "", () => tasksModel.requestVirtualDesktops(idx, [did]),
                            { checkable: true, checked: !onAll && current.indexOf(did) !== -1 }, sub);
                    }
                    add(i18n("New Desktop"), "list-add", () => tasksModel.requestNewVirtualDesktop(idx), null, sub);
                }
                separator();
                add(i18n("Minimize"), "window-minimize", () => tasksModel.requestToggleMinimized(idx),
                    { checkable: true, checked: get(atm.IsMinimized) === true, enabled: get(atm.IsMinimizable) === true });
                add(i18n("Maximize"), "window-maximize", () => tasksModel.requestToggleMaximized(idx),
                    { checkable: true, checked: get(atm.IsMaximized) === true, enabled: get(atm.IsMaximizable) === true });
                add(i18n("Keep Above Others"), "window-keep-above", () => tasksModel.requestToggleKeepAbove(idx),
                    { checkable: true, checked: get(atm.IsKeepAbove) === true });
                add(i18n("Fullscreen"), "view-fullscreen", () => tasksModel.requestToggleFullScreen(idx),
                    { checkable: true, checked: get(atm.IsFullScreen) === true, enabled: get(atm.IsFullScreenable) === true });
            } else {
                separator();
                if (dock.windowViewAvailable) {
                    add(i18n("Show All Windows"), "window", () => dock.activateWindowView(t.winIds));
                }
                const allMin = get(atm.IsMinimized) === true;
                add(allMin ? i18n("Restore All") : i18n("Minimize All"), "window-minimize", () => tasksModel.requestToggleMinimized(idx));
            }
            separator();
            add(t.isGroup ? i18n("Close All %1 Windows", t.windowCount) : i18n("Close"), "window-close", () => tasksModel.requestClose(idx));
        }

        separator();
        add(i18n("Dock Settings…"), "configure", () => Plasmoid.internalAction("configure").trigger());
    }

    function show(): void {
        build();
        dock.menuOpen = true;
        openRelative();
    }
}
