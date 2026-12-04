pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Композитор, у якому запущено оболонку: Hyprland або niri.
// Під niri стан (столи, вікна, розкладки) приходить із «niri msg -j event-stream»:
// одна довга команда, яка друкує по події JSON на рядок, без опитування.
// Під Hyprland решта оболонки й далі бере все з Quickshell.Hyprland напряму,
// а тут лише спільні дії (вихід, перемикання розкладки, активний монітор).
Singleton {
    id: comp

    readonly property bool niri: (Quickshell.env("NIRI_SOCKET") ?? "") !== ""

    // ── Стан niri ──
    // [{ id, idx, name, output, is_active, is_focused, active_window_id }]
    property var workspaces: []
    // [{ id, title, app_id, workspace_id, is_focused }]
    property var windows: []
    // Назви розкладок xkb («English (US)») і номер активної
    property var kbNames: []
    property int kbIdx: -1

    readonly property var focusedWindow: windows.find(w => w.is_focused) ?? null
    readonly property string focusedOutput: niri
        ? (workspaces.find(w => w.is_focused)?.output ?? "")
        : (Hyprland.focusedMonitor?.name ?? "")

    // Столи одного виходу за порядком (idx)
    function workspacesOn(output) {
        return workspaces.filter(w => w.output === output).sort((a, b) => a.idx - b.idx);
    }
    function windowCount(wsId) {
        let n = 0;
        for (const w of windows) if (w.workspace_id === wsId) n++;
        return n;
    }

    // ── Дії ──
    function action(args) {
        Quickshell.execDetached(["niri", "msg", "action"].concat(args));
    }
    function focusWorkspace(ws) {
        // Індекс у niri відносний до монітора: спершу фокус на потрібний вихід
        if (ws.output !== focusedOutput) action(["focus-monitor", ws.output]);
        action(["focus-workspace", String(ws.idx)]);
    }
    // idx — номер розкладки або "next"
    function switchLayout(idx) {
        if (niri) action(["switch-layout", String(idx)]);
        else Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(idx)]);
    }
    function logout() {
        if (niri) action(["quit", "--skip-confirmation"]);
        else Quickshell.execDetached(["sh", "-c", "command -v hyprshutdown >/dev/null && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"]);
    }

    // ── Події niri ──
    function upsertWindow(win) {
        const list = windows.filter(w => w.id !== win.id);
        if (win.is_focused) for (const w of list) w.is_focused = false;
        list.push(win);
        windows = list;
    }

    function handle(ev) {
        if (ev.WorkspacesChanged) {
            workspaces = ev.WorkspacesChanged.workspaces;
        } else if (ev.WorkspaceActivated) {
            const a = ev.WorkspaceActivated;
            const out = workspaces.find(w => w.id === a.id)?.output;
            workspaces = workspaces.map(w => Object.assign({}, w, {
                is_active: w.output === out ? w.id === a.id : w.is_active,
                is_focused: a.focused ? w.id === a.id : w.is_focused
            }));
        } else if (ev.WorkspaceActiveWindowChanged) {
            const a = ev.WorkspaceActiveWindowChanged;
            workspaces = workspaces.map(w => w.id === a.workspace_id ? Object.assign({}, w, { active_window_id: a.active_window_id }) : w);
        } else if (ev.WindowsChanged) {
            windows = ev.WindowsChanged.windows;
        } else if (ev.WindowOpenedOrChanged) {
            upsertWindow(ev.WindowOpenedOrChanged.window);
        } else if (ev.WindowClosed) {
            windows = windows.filter(w => w.id !== ev.WindowClosed.id);
        } else if (ev.WindowFocusChanged) {
            const id = ev.WindowFocusChanged.id;
            windows = windows.map(w => Object.assign({}, w, { is_focused: w.id === id }));
        } else if (ev.KeyboardLayoutsChanged) {
            kbNames = ev.KeyboardLayoutsChanged.keyboard_layouts.names;
            kbIdx = ev.KeyboardLayoutsChanged.keyboard_layouts.current_idx;
        } else if (ev.KeyboardLayoutSwitched) {
            kbIdx = ev.KeyboardLayoutSwitched.idx;
        }
    }

    Process {
        id: stream
        running: comp.niri
        command: ["niri", "msg", "-j", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                try { comp.handle(JSON.parse(line)); } catch (e) {}
            }
        }
        // niri перезапустився або потік обірвався: під'єднатися знову
        onExited: if (comp.niri) restart.start()
    }
    Timer {
        id: restart
        interval: 1000
        onTriggered: stream.running = true
    }
}
