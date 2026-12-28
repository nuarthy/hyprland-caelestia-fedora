pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property string helper: (Quickshell.env("HOME") ?? "") + "/.local/bin/hypr-monitors"
    readonly property var selectedMonitor: selectedIdx >= 0 && selectedIdx < monitors.length ? monitors[selectedIdx] : null
    readonly property string editResolution: editMode.includes("@") ? editMode.split("@")[0] : editMode
    readonly property string editRefresh: editMode.includes("@") ? editMode.split("@")[1] : ""
    readonly property var resolutionOptions: {
        const seen = {};
        const out = [];
        for (const m of editModes) {
            const res = resolutionOf(m.value);
            if (!seen[res]) {
                seen[res] = true;
                out.push(res);
            }
        }
        return out;
    }
    readonly property var refreshOptions: {
        const res = editResolution;
        const seen = {};
        const out = [];
        for (const m of editModes) {
            if (resolutionOf(m.value) !== res)
                continue;
            const hz = refreshOf(m.value);
            if (!hz || seen[hz])
                continue;
            seen[hz] = true;
            out.push({
                label: hz + " Hz",
                value: hz
            });
        }
        return out;
    }
    readonly property var layoutMetrics: {
        const mons = root.monitors;
        const fixed = root.dragMetrics;
        const w = layoutStage.width;
        const h = layoutStage.height;
        if (fixed)
            return fixed;
        return root.computeLayoutMetrics(mons, w, h);
    }

    readonly property list<MenuItem> rotationItems: [
        MenuItem {
            text: Tr.tr("Normal")
        },
        MenuItem {
            text: Tr.tr("90°")
        },
        MenuItem {
            text: Tr.tr("180°")
        },
        MenuItem {
            text: Tr.tr("270°")
        },
        MenuItem {
            text: Tr.tr("Flipped")
        },
        MenuItem {
            text: Tr.tr("Flipped 90°")
        },
        MenuItem {
            text: Tr.tr("Flipped 180°")
        },
        MenuItem {
            text: Tr.tr("Flipped 270°")
        }
    ]

    property var monitors: []
    property int selectedIdx: -1
    property var editModes: []
    property string editMode: ""
    property real editScale: 1
    property int editX: 0
    property int editY: 0
    property int editTransform: 0
    property bool editVrr: false
    property string statusText: ""
    property bool busy: false
    property var dragMetrics: null
    property var dragState: null

    title: Tr.tr("Displays")

    function resolutionOf(mode: string): string {
        return mode.includes("@") ? mode.split("@")[0] : mode;
    }

    function refreshOf(mode: string): string {
        return mode.includes("@") ? mode.split("@")[1] : "";
    }

    function monitorDimensions(m: var): var {
        let w = Number(m.width) || 1920;
        let h = Number(m.height) || 1080;
        if (m.mode) {
            const res = String(m.mode).split("@")[0].split("x");
            const pw = parseInt(res[0], 10);
            const ph = parseInt(res[1], 10);
            if (pw > 0 && ph > 0) {
                w = pw;
                h = ph;
            }
        }
        const s = Number(m.scale) > 0 ? Number(m.scale) : 1;
        return {
            w: w / s,
            h: h / s
        };
    }

    function computeLayoutMetrics(mons: var, stageW: real, stageH: real): var {
        if (!mons || mons.length === 0 || stageW <= 0 || stageH <= 0)
            return {
                minX: 0,
                minY: 0,
                scale: 1,
                offsetX: 0,
                offsetY: 0
            };

        let minX = Infinity;
        let minY = Infinity;
        let maxX = -Infinity;
        let maxY = -Infinity;
        for (const m of mons) {
            const dim = root.monitorDimensions(m);
            const x = Number(m.x) || 0;
            const y = Number(m.y) || 0;
            minX = Math.min(minX, x);
            minY = Math.min(minY, y);
            maxX = Math.max(maxX, x + dim.w);
            maxY = Math.max(maxY, y + dim.h);
        }

        const spanW = Math.max(1, maxX - minX);
        const spanH = Math.max(1, maxY - minY);
        const pad = 10;
        const scale = Math.max(0.0001, Math.min((stageW - pad * 2) / spanW, (stageH - pad * 2) / spanH));
        return {
            minX: minX,
            minY: minY,
            scale: scale,
            offsetX: (stageW - spanW * scale) / 2 - minX * scale,
            offsetY: (stageH - spanH * scale) / 2 - minY * scale
        };
    }

    function updateMonitor(index: int, patch: var): void {
        if (index < 0 || index >= root.monitors.length)
            return;
        const list = root.monitors.slice();
        list[index] = Object.assign({}, list[index], patch);
        root.monitors = list;
    }

    function patchSelected(patch: var): void {
        if (root.selectedIdx >= 0)
            root.updateMonitor(root.selectedIdx, patch);
    }

    function selectMonitor(idx: int): void {
        if (idx < 0 || idx >= root.monitors.length)
            return;

        root.selectedIdx = idx;
        const m = root.monitors[idx];
        root.editMode = m.mode ?? "";
        root.editModes = m.modes ?? [];
        root.editScale = m.scale ?? 1;
        root.editX = m.x ?? 0;
        root.editY = m.y ?? 0;
        root.editTransform = m.transform ?? 0;
        root.editVrr = (m.vrr ?? 0) !== 0;
    }

    function loadMonitors(raw: string): void {
        if (!raw || !raw.trim())
            return;

        try {
            const data = JSON.parse(raw);
            const prevSelector = root.selectedMonitor?.selector ?? "";
            root.dragState = null;
            root.dragMetrics = null;
            root.monitors = data.monitors ?? [];
            let idx = root.monitors.findIndex(m => m.selector === prevSelector);
            if (idx < 0)
                idx = 0;
            if (root.monitors.length > 0) {
                root.selectMonitor(idx);
            } else {
                root.selectedIdx = -1;
                root.editModes = [];
            }
        } catch (e) {
            root.statusText = Tr.tr("Failed to read monitors: %1").arg(String(e));
        }
    }

    function refresh(): void {
        listProc.running = false;
        listProc.running = true;
    }

    function setMode(mode: string): void {
        root.editMode = mode;
        root.patchSelected({
            mode: mode
        });
    }

    function setResolution(res: string): void {
        if (root.editResolution === res)
            return;

        let best = null;
        let bestHz = -1;
        for (const m of root.editModes) {
            if (root.resolutionOf(m.value) !== res)
                continue;
            const hz = parseFloat(root.refreshOf(m.value));
            if (best === null || (!isNaN(hz) && hz > bestHz)) {
                best = m.value;
                bestHz = hz;
            }
        }
        if (best)
            root.setMode(best);
    }

    function setRefresh(refresh: string): void {
        if (!root.editResolution || !refresh)
            return;
        root.setMode(root.editResolution + "@" + refresh);
    }

    function setPosition(x: int, y: int): void {
        root.editX = x;
        root.editY = y;
        root.patchSelected({
            x: x,
            y: y
        });
    }

    function beginMonitorDrag(index: int, mx: real, my: real): void {
        if (index < 0 || index >= root.monitors.length)
            return;

        if (root.selectedIdx !== index)
            root.selectMonitor(index);

        const metrics = root.computeLayoutMetrics(root.monitors, layoutStage.width, layoutStage.height);
        const m = root.monitors[index];
        root.dragMetrics = metrics;
        root.dragState = {
            index: index,
            mouseX: mx,
            mouseY: my,
            startX: Number(m.x) || 0,
            startY: Number(m.y) || 0,
            scale: metrics.scale
        };
    }

    function rectsOverlap(ax: real, ay: real, aw: real, ah: real, bx: real, by: real, bw: real, bh: real): bool {
        return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
    }

    function overlapsAny(index: int, x: real, y: real, w: real, h: real): bool {
        for (let i = 0; i < root.monitors.length; i++) {
            if (i === index)
                continue;
            const o = root.monitors[i];
            const od = root.monitorDimensions(o);
            const ox = Number(o.x) || 0;
            const oy = Number(o.y) || 0;
            if (root.rectsOverlap(x, y, w, h, ox, oy, od.w, od.h))
                return true;
        }
        return false;
    }

    function snapPosition(index: int, rawX: real, rawY: real): var {
        const m = root.monitors[index];
        if (!m)
            return {
                x: Math.round(rawX),
                y: Math.round(rawY)
            };

        const dim = root.monitorDimensions(m);
        const threshold = 30;
        const candX = [0];
        const candY = [0];
        for (let i = 0; i < root.monitors.length; i++) {
            if (i === index)
                continue;
            const o = root.monitors[i];
            const od = root.monitorDimensions(o);
            const ox = Number(o.x) || 0;
            const oy = Number(o.y) || 0;
            // Touch/adjacent edges and align matching edges.
            candX.push(ox - dim.w, ox + od.w, ox, ox + od.w - dim.w);
            candY.push(oy - dim.h, oy + od.h, oy, oy + od.h - dim.h);
        }

        let x = rawX;
        let y = rawY;
        let bestDx = threshold + 1;
        let bestDy = threshold + 1;
        for (const c of candX) {
            const d = Math.abs(rawX - c);
            if (d < bestDx) {
                bestDx = d;
                x = c;
            }
        }
        for (const c of candY) {
            const d = Math.abs(rawY - c);
            if (d < bestDy) {
                bestDy = d;
                y = c;
            }
        }

        // Overlap is never allowed: push the dragged monitor to the nearest
        // free side (snapping flush against the monitor it would overlap).
        if (root.overlapsAny(index, x, y, dim.w, dim.h)) {
            const candidates = [];
            for (let i = 0; i < root.monitors.length; i++) {
                if (i === index)
                    continue;
                const o = root.monitors[i];
                const od = root.monitorDimensions(o);
                const ox = Number(o.x) || 0;
                const oy = Number(o.y) || 0;
                if (!root.rectsOverlap(x, y, dim.w, dim.h, ox, oy, od.w, od.h))
                    continue;
                candidates.push({
                    x: ox - dim.w,
                    y: y
                });
                candidates.push({
                    x: ox + od.w,
                    y: y
                });
                candidates.push({
                    x: x,
                    y: oy - dim.h
                });
                candidates.push({
                    x: x,
                    y: oy + od.h
                });
            }

            let best = null;
            let bestDist = Infinity;
            for (const c of candidates) {
                if (root.overlapsAny(index, c.x, c.y, dim.w, dim.h))
                    continue;
                const dx = c.x - rawX;
                const dy = c.y - rawY;
                const dist = dx * dx + dy * dy;
                if (dist < bestDist) {
                    bestDist = dist;
                    best = c;
                }
            }
            if (best) {
                x = best.x;
                y = best.y;
            } else {
                // No free side (unlikely with two monitors): keep the last
                // valid position instead of allowing an overlap.
                x = Number(m.x) || 0;
                y = Number(m.y) || 0;
            }
        }

        return {
            x: Math.round(x),
            y: Math.round(y)
        };
    }

    function updateMonitorDrag(mx: real, my: real): void {
        const d = root.dragState;
        if (!d)
            return;

        const rawX = d.startX + (mx - d.mouseX) / d.scale;
        const rawY = d.startY + (my - d.mouseY) / d.scale;
        const snapped = root.snapPosition(d.index, rawX, rawY);
        const nx = snapped.x;
        const ny = snapped.y;
        const m = root.monitors[d.index];
        if (!m || (m.x === nx && m.y === ny))
            return;

        root.updateMonitor(d.index, {
            x: nx,
            y: ny
        });
        if (root.selectedIdx === d.index) {
            root.editX = nx;
            root.editY = ny;
        }
    }

    function endMonitorDrag(): void {
        root.dragState = null;
        root.dragMetrics = null;
    }

    function applySelected(): void {
        if (root.busy || root.monitors.length === 0)
            return;

        root.busy = true;
        root.statusText = Tr.tr("Applying...");

        const cmd = [root.helper, "apply-all"];
        for (const m of root.monitors) {
            cmd.push(
                "--rule",
                `${m.selector}|${m.mode}|${Math.round(m.x)}x${Math.round(m.y)}|${m.scale}|${m.transform}|${m.vrr ? 1 : 0}`
            );
        }
        applyProc.command = cmd;
        applyProc.running = true;
    }

    Component.onCompleted: root.refresh()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Item {
            id: workers

            visible: false
            width: 0
            height: 0

            Process {
                id: listProc

                command: [root.helper, "list"]
                stdout: StdioCollector {
                    onStreamFinished: root.loadMonitors(text)
                }
                stderr: StdioCollector {
                    id: listErr
                }
            }

            Process {
                id: applyProc

                stdout: StdioCollector {
                    id: applyOut
                }
                stderr: StdioCollector {
                    id: applyErr
                }
                onExited: code => {
                    root.busy = false;
                    let msg = "";
                    try {
                        const res = JSON.parse((applyOut.text ?? "").trim());
                        msg = res.ok ? (res.message ?? Tr.tr("Applied")) : (res.error ?? Tr.tr("Failed"));
                    } catch (e) {
                        msg = ((applyErr.text ?? "") || (applyOut.text ?? "") || `Exit code ${code}`).trim();
                    }
                    root.statusText = msg;
                    root.refresh();
                }
            }
        }

        SectionHeader {
            first: true
            text: Tr.tr("Monitors")
        }

        Repeater {
            model: root.monitors.length

            RowButton {
                required property int index

                readonly property var monitor: root.monitors[index] ?? ({})

                first: index === 0
                last: index === root.monitors.length - 1
                icon: "monitor"
                text: monitor.name ?? ""
                subtext: `${monitor.description ?? ""} • ${monitor.currentMode ?? ""}`
                trailingIcon: index === root.selectedIdx ? "check" : ""
                onClicked: root.selectMonitor(index)
            }
        }

        SectionHeader {
            text: Tr.tr("Layout")
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: 230
            radius: Tokens.rounding.extraLarge
            color: Colours.tPalette.m3surfaceContainer
            clip: true

            Item {
                id: layoutStage

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium

                Repeater {
                    model: root.monitors.length

                    Rectangle {
                        id: monitorBox

                        required property int index

                        readonly property var monitor: root.monitors[index] ?? ({})
                        readonly property var rect: {
                            const lm = root.layoutMetrics;
                            const m = root.monitors[index];
                            if (!m || !lm)
                                return {
                                    x: 0,
                                    y: 0,
                                    w: 0,
                                    h: 0
                                };
                            const dim = root.monitorDimensions(m);
                            const x = Number(m.x) || 0;
                            const y = Number(m.y) || 0;
                            return {
                                x: lm.offsetX + x * lm.scale,
                                y: lm.offsetY + y * lm.scale,
                                w: dim.w * lm.scale,
                                h: dim.h * lm.scale
                            };
                        }
                        readonly property bool selected: index === root.selectedIdx

                        x: rect.x
                        y: rect.y
                        width: Math.max(1, rect.w)
                        height: Math.max(1, rect.h)
                        z: selected ? 2 : 1
                        radius: Math.min(14, Math.max(4, Math.min(width, height) / 5))
                        color: selected ? Qt.alpha(Colours.palette.m3primaryContainer, 0.92) : Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.92)
                        border.width: selected ? 2 : 1
                        border.color: selected ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
                        clip: true

                        StyledText {
                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - 8)
                            horizontalAlignment: Text.AlignHCenter
                            text: monitorBox.monitor.name ?? ""
                            color: monitorBox.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            preventStealing: true
                            cursorShape: Qt.SizeAllCursor

                            onPressed: mouse => {
                                const p = mapToItem(layoutStage, mouse.x, mouse.y);
                                root.beginMonitorDrag(monitorBox.index, p.x, p.y);
                            }
                            onPositionChanged: mouse => {
                                if (!pressed)
                                    return;
                                const p = mapToItem(layoutStage, mouse.x, mouse.y);
                                root.updateMonitorDrag(p.x, p.y);
                            }
                            onReleased: root.endMonitorDrag()
                            onCanceled: root.endMonitorDrag()
                        }
                    }
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall
            Layout.leftMargin: Tokens.padding.small
            text: Tr.tr("Drag a monitor to arrange it. Negative X/Y moves it left/above the primary.")
            color: Colours.palette.m3outline
            font: Tokens.font.label.small
            wrapMode: Text.Wrap
        }

        SectionHeader {
            text: Tr.tr("Configuration")
        }

        Variants {
            id: resolutionVariants

            model: root.resolutionOptions

            MenuItem {
                required property string modelData
                property string resValue: modelData
                text: modelData
            }
        }

        Variants {
            id: refreshVariants

            model: root.refreshOptions

            MenuItem {
                required property var modelData
                property string refreshValue: modelData.value
                text: modelData.label
            }
        }

        SelectRow {
            first: true
            label: Tr.tr("Resolution")
            subtext: root.selectedMonitor ? root.selectedMonitor.selector : Tr.tr("No monitor selected")
            enabled: root.selectedMonitor !== null
            menuItems: resolutionVariants.instances
            active: resolutionVariants.instances.find(i => i.resValue === root.editResolution) ?? null
            fallbackText: root.editResolution
            onSelected: item => root.setResolution(item.resValue)
        }

        SelectRow {
            label: Tr.tr("Refresh rate")
            subtext: Tr.tr("Highest refresh is selected automatically when changing resolution")
            enabled: root.selectedMonitor !== null
            menuItems: refreshVariants.instances
            active: refreshVariants.instances.find(i => i.refreshValue === root.editRefresh) ?? null
            fallbackText: root.editRefresh ? root.editRefresh + " Hz" : ""
            onSelected: item => root.setRefresh(item.refreshValue)
        }

        StepperRow {
            label: Tr.tr("Scale")
            subtext: Tr.tr("Display scaling factor")
            value: root.editScale
            from: 0.5
            to: 4
            stepSize: 0.25
            enabled: root.selectedMonitor !== null
            onMoved: v => {
                root.editScale = v;
                root.patchSelected({
                    scale: v
                });
            }
        }

        SelectRow {
            label: Tr.tr("Rotation")
            subtext: Tr.tr("Output orientation")
            enabled: root.selectedMonitor !== null
            menuItems: root.rotationItems
            active: root.rotationItems[root.editTransform] ?? root.rotationItems[0]
            onSelected: item => {
                root.editTransform = root.rotationItems.indexOf(item);
                root.patchSelected({
                    transform: root.editTransform
                });
            }
        }

        TextFieldRow {
            label: Tr.tr("Horizontal position (X)")
            subtext: Tr.tr("Pixels; negative places the monitor left of the primary")
            value: String(root.editX)
            smallField: true
            validate: /^-?\d+$/
            enabled: root.selectedMonitor !== null
            onEditingFinished: value => {
                if (/^-?\d+$/.test(value))
                    root.setPosition(parseInt(value, 10), root.editY);
            }
        }

        TextFieldRow {
            label: Tr.tr("Vertical position (Y)")
            subtext: Tr.tr("Pixels; negative places the monitor above the primary")
            value: String(root.editY)
            smallField: true
            validate: /^-?\d+$/
            enabled: root.selectedMonitor !== null
            onEditingFinished: value => {
                if (/^-?\d+$/.test(value))
                    root.setPosition(root.editX, parseInt(value, 10));
            }
        }

        ToggleRow {
            first: true
            last: true
            text: Tr.tr("Variable refresh rate")
            subtext: Tr.tr("Enable VRR / FreeSync / Adaptive Sync for this monitor")
            checked: root.editVrr
            enabled: root.selectedMonitor !== null
            onToggled: {
                root.editVrr = checked;
                root.patchSelected({
                    vrr: checked ? 1 : 0
                });
            }
        }

        SectionHeader {
            text: Tr.tr("Save")
        }

        RowButton {
            first: true
            last: true
            icon: "save"
            text: root.busy ? Tr.tr("Applying...") : Tr.tr("Apply & save")
            subtext: root.statusText || Tr.tr("Saved per monitor by EDID, so it persists across reconnects and port changes")
            trailingIcon: "check"
            disabled: root.busy || root.monitors.length === 0
            onClicked: root.applySelected()
        }
    }
}
