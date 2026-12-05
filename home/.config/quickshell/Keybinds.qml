import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Шпаргалка гарячих клавіш: Super + K (qs ipc call keybinds toggle). Esc або клік повз — закрити.
// Список не записаний тут, а береться з hyprctl binds -j: показуються прив'язки, яким
// binds.lua дав опис — ключ перекладу kb.<група>.<дія>. Однакові описи зливаються в один рядок
// (стрілки, цифри столів). Під niri списку прив'язок через IPC немає: читаємо блок binds
// з конфігу niri і зіставляємо дії niri з тими самими описами (niriDesc).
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

    // ── niri ──
    // Дія niri → ключ опису; null — не показувати (медіаклавіші, службові дії)
    function niriDesc(action) {
        const name = action.split(/\s+/)[0];
        const arg = action.slice(name.length).trim();
        if (name === "spawn") {
            if (/spotlight/.test(arg)) return "kb.shell.spotlight";
            if (/"control"/.test(arg)) return "kb.shell.control";
            if (/"settings"/.test(arg)) return "kb.shell.settings";
            if (/clipboard/.test(arg)) return "kb.shell.clipboard";
            if (/keybinds/.test(arg)) return "kb.shell.keybinds";
            if (/lock/.test(arg)) return "kb.sys.lock";
            if (/kitty-float/.test(arg)) return "kb.apps.terminalFloat";
            if (/^"(kitty|foot|alacritty|wezterm|ghostty)"/.test(arg)) return "kb.apps.terminal";
            if (/^"(nautilus|thunar|dolphin|nemo)"/.test(arg)) return "kb.apps.files";
            return null;
        }
        if (name === "set-column-width") return arg.indexOf("-") !== -1 ? "kb.win.narrower" : "kb.win.wider";
        if (name === "set-window-height") return arg.indexOf("-") !== -1 ? "kb.win.shorter" : "kb.win.taller";
        const map = {
            "close-window": "kb.win.close",
            "fullscreen-window": "kb.win.fullscreen",
            "maximize-column": "kb.win.maximize",
            "toggle-window-floating": "kb.win.float",
            "center-column": "kb.win.center",
            "focus-column-left": "kb.win.focus", "focus-column-right": "kb.win.focus",
            "focus-window-up": "kb.win.focus", "focus-window-down": "kb.win.focus",
            "focus-window-or-workspace-up": "kb.win.focus", "focus-window-or-workspace-down": "kb.win.focus",
            "move-column-left": "kb.win.move", "move-column-right": "kb.win.move",
            "move-window-up": "kb.win.move", "move-window-down": "kb.win.move",
            "move-window-up-or-to-workspace-up": "kb.win.move", "move-window-down-or-to-workspace-down": "kb.win.move",
            "switch-preset-column-width": "kb.win.width",
            "consume-or-expel-window-left": "kb.win.stack", "consume-or-expel-window-right": "kb.win.stack",
            "toggle-column-tabbed-display": "kb.win.tabs",
            "toggle-overview": "kb.shell.overview",
            "focus-workspace": "kb.ws.switch",
            "move-column-to-workspace": "kb.ws.move",
            "focus-workspace-previous": "kb.ws.previous",
            "focus-workspace-down": "kb.ws.next",
            "focus-workspace-up": "kb.ws.prev",
            "screenshot": "kb.sys.capture",
            "screenshot-screen": "kb.sys.captureScreen",
            "switch-layout": "kb.sys.layout",
            "power-off-monitors": "kb.sys.monitorsOff",
            "quit": "kb.sys.exit"
        };
        return map[name] ?? null;
    }

    // Назви клавіш niri → назви, які знає keyText (як у hyprctl)
    readonly property var niriKeys: ({
        Return: "RETURN", Space: "SPACE", Tab: "TAB", Comma: "comma", Minus: "minus", Equal: "equal",
        Left: "left", Right: "right", Up: "up", Down: "down", Escape: "Esc",
        BracketLeft: "[", BracketRight: "]", Slash: "/", Period: ".", Grave: "grave",
        WheelScrollDown: "mouse_down", WheelScrollUp: "mouse_up",
        WheelScrollLeft: "mouse_down", WheelScrollRight: "mouse_up"
    })

    // config.kdl → [{ description, modmask, key, has_description }] у форматі hyprctl binds -j
    function parseNiri(text) {
        const out = [];
        let depth = 0, inBinds = false;
        for (let line of text.split("\n")) {
            line = line.replace(/\/\/.*$/, "");
            if (!inBinds) {
                if (/^\s*binds\s*\{/.test(line)) { inBinds = true; depth = 1; }
                continue;
            }
            const m = depth === 1 ? line.match(/^\s*([^\s{]+)[^{]*\{\s*([^}]*?)\s*;?\s*\}/) : null;
            depth += (line.match(/\{/g) ?? []).length - (line.match(/\}/g) ?? []).length;
            if (depth <= 0) break;
            if (!m) continue;
            const desc = niriDesc(m[2]);
            if (!desc) continue;
            const parts = m[1].split("+");
            const key = parts.pop();
            let mask = 0;
            for (const p of parts) {
                if (p === "Mod" || p === "Super" || p === "Win") mask |= 64;
                else if (p === "Ctrl" || p === "Control") mask |= 4;
                else if (p === "Alt") mask |= 8;
                else if (p === "Shift") mask |= 1;
            }
            out.push({ description: desc, has_description: true, modmask: mask, key: niriKeys[key] ?? key });
        }
        return out;
    }

    Process {
        id: probe
        command: Compositor.niri
            ? ["sh", "-c", 'cat "${NIRI_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl}"']
            : ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { kb.groups = kb.build(Compositor.niri ? kb.parseNiri(text) : JSON.parse(text)); } catch (e) { kb.groups = []; }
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
