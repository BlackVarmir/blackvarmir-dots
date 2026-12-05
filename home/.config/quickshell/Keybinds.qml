import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Шпаргалка гарячих клавіш: Super + K (qs ipc call keybinds toggle). Esc або клік повз — закрити.
// Список не записаний тут, а береться з hyprctl binds -j: показуються прив'язки, яким
// binds.lua дав опис — ключ перекладу kb.<група>.<дія>. Однакові описи зливаються в один рядок
// (стрілки, цифри столів).
PanelWindow {
    id: kb

    screen: Quickshell.screens.find(s => s.name === Compositor.focusedOutput) ?? Quickshell.screens[0]
    visible: Panels.keybindsOpen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.rgba(0, 0, 0, 0.35)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "varmir-keybinds"
    // niri: розмиття лише під карткою, без прозорих ділянок навколо (у Hyprland це робить
    // layer_rule «varmir-glass» з ignore_alpha)
    BackgroundEffect.blurRegion: Compositor.niri ? glassShape : null
    Region { id: glassShape; item: card; radius: Theme.radiusOverlay }
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    readonly property var groupOrder: ["shell", "win", "ws", "apps", "sys"]
    property var groups: []      // [{ id, rows: [{ desc, keys }] }]

    onVisibleChanged: if (visible) { keys.forceActiveFocus(); probe.running = true; }

    Item { id: keys; anchors.fill: parent; focus: true; Keys.onEscapePressed: Panels.keybindsOpen = false }
    MouseArea { anchors.fill: parent; onClicked: Panels.keybindsOpen = false }

    function modsText(mask) {
        const out = [];
        if (mask & 64) out.push("Super");
        if (mask & 4) out.push("Ctrl");
        if (mask & 8) out.push("Alt");
        if (mask & 1) out.push("Shift");
        return out;
    }
    function keyText(key) {
        const map = {
            left: "←", right: "→", up: "↑", down: "↓",
            RETURN: "Enter", SPACE: "Space", TAB: "Tab", grave: "`", comma: ",",
            minus: "−", equal: "=", BACKSPACE: "Backspace", DELETE: "Del", Print: "Print",
            Shift_L: "Shift", Shift_R: "Shift", Alt_L: "Alt", Alt_R: "Alt",
            "mouse:272": Tr.t("kb.key.lmb"), "mouse:273": Tr.t("kb.key.rmb"),
            mouse_down: Tr.t("kb.key.wheel"), mouse_up: Tr.t("kb.key.wheel")
        };
        return map[key] ?? (key.length === 1 ? key.toUpperCase() : key);
    }

    // Рядки з однаковим описом і модифікаторами зливаються: «Super + 1…0», «Super + ← → ↑ ↓»
    function build(list) {
        const byDesc = {};
        const order = [];
        for (const b of list) {
            if (!b.has_description || !b.description.startsWith("kb.")) continue;
            const mods = modsText(b.modmask).join(" + ");
            const id = b.description + "|" + mods;
            if (!byDesc[id]) { byDesc[id] = { desc: b.description, mods: mods, keys: [] }; order.push(id); }
            const k = keyText(b.key);
            if (byDesc[id].keys.indexOf(k) === -1) byDesc[id].keys.push(k);
        }
        const groups = {};
        for (const id of order) {
            const e = byDesc[id];
            let keysText = e.keys.join(" ");
            if (e.keys.length > 4 && e.keys.every(k => /^[0-9]$/.test(k))) keysText = e.keys[0] + "…" + e.keys[e.keys.length - 1];
            const g = e.desc.split(".")[1];
            (groups[g] = groups[g] ?? []).push({ desc: e.desc, keys: (e.mods ? e.mods + " + " : "") + keysText });
        }
        const ids = groupOrder.filter(g => groups[g]).concat(Object.keys(groups).filter(g => groupOrder.indexOf(g) === -1));
        return ids.map(g => ({ id: g, rows: groups[g] }));
    }

    Process {
        id: probe
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { kb.groups = kb.build(JSON.parse(text)); } catch (e) { kb.groups = []; }
            }
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(1040, kb.width - 80)
        height: Math.min(grid.implicitHeight + 72, kb.height - 80)
        radius: Theme.radiusOverlay
        color: Theme.glassStrong
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)
        clip: true
        MouseArea { anchors.fill: parent }

        Text {
            id: title
            x: 28; y: 22
            text: Tr.t("kb.title")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }

        Flickable {
            anchors { fill: parent; topMargin: 60; leftMargin: 28; rightMargin: 28; bottomMargin: 12 }
            contentHeight: grid.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            GridLayout {
                id: grid
                width: parent.width
                columns: width > 760 ? 2 : 1
                columnSpacing: 36
                rowSpacing: 18

                Repeater {
                    model: kb.groups
                    ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        spacing: 0

                        Text {
                            Layout.bottomMargin: 6
                            text: Tr.t("kb.g." + modelData.id)
                            color: Theme.textSubtle
                            font.family: Theme.mono
                            font.pixelSize: 11
                            font.letterSpacing: 1.2
                        }
                        Repeater {
                            model: modelData.rows
                            Item {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 30
                                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - combo.implicitWidth - 16
                                    elide: Text.ElideRight
                                    text: Tr.t(modelData.desc)
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
                                Text {
                                    id: combo
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.right: parent.right
                                    text: modelData.keys
                                    color: Theme.emeraldLight
                                    font.family: Theme.mono
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
