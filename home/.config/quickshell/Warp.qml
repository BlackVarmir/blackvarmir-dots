pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Cloudflare WARP / Cloudflare One (Zero Trust): стан і підключення через warp-cli.
// Root не потрібен: warp-cli говорить зі службою warp-svc.
// Нічого не опитується постійно: refresh() — при відкритті центру керування,
// після connect/disconnect стан перевіряється щосекунди, доки не встановиться.
Singleton {
    id: warp

    // false — warp-cli не встановлено
    property bool installed: false
    // Connected | Disconnected | Connecting | … (як друкує warp-cli status)
    property string status: ""
    // Назва команди Zero Trust (порожньо для звичайного WARP)
    property string org: ""
    property string error: ""

    readonly property bool connected: status === "Connected"
    readonly property bool busy: op.running || settle.running
    readonly property string title: org !== "" ? "Cloudflare One" : "Cloudflare WARP"

    function refresh() {
        if (!probe.running) probe.running = true;
    }

    function toggle() {
        if (busy || !installed) return;
        error = "";
        op.command = ["sh", "-c", 'timeout 15 warp-cli --accept-tos "$1" 2>&1', "sh", connected ? "disconnect" : "connect"];
        op.wanted = connected ? "Disconnected" : "Connected";
        op.running = true;
    }

    Process {
        id: op
        property string wanted: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (!/^\s*Success/m.test(text) && text.trim() !== "") warp.error = text.trim().split("\n")[0];
                settle.tries = 0;
                settle.restart();
            }
        }
    }

    // Після команди WARP ще кілька секунд у стані «Connecting»
    Timer {
        id: settle
        property int tries: 0
        interval: 1000
        repeat: true
        onTriggered: {
            warp.refresh();
            tries++;
            if (warp.status === op.wanted || tries >= 12) stop();
        }
    }

    Process {
        id: probe
        command: ["sh", "-c",
            'command -v warp-cli >/dev/null || exit 0; echo installed; ' +
            'timeout 3 warp-cli --accept-tos status 2>/dev/null | sed -n "s/^Status update: *//p" | head -n1 | sed "s/^/status=/"; ' +
            'timeout 3 warp-cli --accept-tos registration show 2>/dev/null | sed -n "s/^Organization: *//p" | head -n1 | sed "s/^/org=/"']
        stdout: StdioCollector {
            onStreamFinished: {
                warp.installed = /^installed$/m.test(text);
                const s = text.match(/^status=(.*)$/m);
                const o = text.match(/^org=(.*)$/m);
                warp.status = s ? s[1].trim() : "";
                warp.org = o ? o[1].trim() : "";
            }
        }
    }
}
