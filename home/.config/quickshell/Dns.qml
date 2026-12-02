pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// DNS для всіх мереж: глобальний DNS NetworkManager у
// /etc/NetworkManager/conf.d/90-blackvarmir-dns.conf (пише blackvarmir-settings-helper через pkexec).
// Режим читається з самого файлу, тож окремого збереженого налаштування немає.
// Якщо підключено Cloudflare WARP / Cloudflare One (Warp.qml), DNS іде через нього
// (правила команди), а вибраний тут сервер діє, коли WARP відключено.
Singleton {
    id: dns

    // auto | cloudflare | quad9 | google | custom
    property string mode: "auto"
    // Адреси зі свого режиму («1.1.1.1,8.8.8.8»)
    property string servers: ""
    // Сервери, які зараз у /etc/resolv.conf
    property string current: ""

    property bool busy: false
    property string error: ""

    readonly property var presets: [
        { id: "auto",       name: Tr.t("dns.auto"),  desc: Tr.t("dns.autoDesc") },
        { id: "cloudflare", name: "Cloudflare",      desc: Tr.t("dns.cloudflareDesc") },
        { id: "quad9",      name: "Quad9",           desc: Tr.t("dns.quad9Desc") },
        { id: "google",     name: "Google",          desc: "8.8.8.8 · 8.8.4.4" }
    ]

    function label() {
        if (Warp.connected) return Warp.title;
        if (mode === "custom") return servers.split(",")[0];
        const p = presets.find(x => x.id === mode);
        return p ? p.name : Tr.t("dns.auto");
    }

    function refresh() {
        if (!probe.running) probe.running = true;
        Warp.refresh();
    }

    // «1.1.1.1 8.8.8.8;…» → «1.1.1.1,8.8.8.8»; порожньо, якщо щось схоже на сміття
    function normalize(text) {
        const list = String(text || "").split(/[\s,;]+/).filter(s => s !== "");
        if (list.length === 0 || list.length > 3) return "";
        for (const ip of list)
            if (!/^(\d{1,3}\.){3}\d{1,3}$/.test(ip) && !(ip.includes(":") && /^[0-9A-Fa-f:]{2,39}$/.test(ip))) return "";
        return list.join(",");
    }

    function set(newMode, text) {
        if (busy) return;
        error = "";
        const args = ["dns", newMode];
        if (newMode === "custom") {
            const list = normalize(text);
            if (list === "") { error = Tr.t("dns.badCustom"); return; }
            args.push(list);
        }
        busy = true;
        root.run(args);
    }

    // WARP підміняє /etc/resolv.conf: після його перемикання перечитати сервери
    Connections {
        target: Warp
        function onStatusChanged() { if (!probe.running) probe.running = true; }
    }

    RootAction {
        id: root
        onFinished: ok => {
            if (!ok) dns.error = Tr.t("dns.failed");
            // NetworkManager переписує resolv.conf не миттєво
            settle.restart();
        }
    }

    Timer {
        id: settle
        interval: 1500
        onTriggered: { dns.busy = false; dns.refresh(); }
    }

    Process {
        id: probe
        command: ["sh", "-c",
            'f=/etc/NetworkManager/conf.d/90-blackvarmir-dns.conf; ' +
            'echo "mode=$(sed -n "s/^# blackvarmir-dns=//p" "$f" 2>/dev/null)"; ' +
            'echo "servers=$(sed -n "s/^servers=//p" "$f" 2>/dev/null)"; ' +
            'echo "ns=$(awk "/^nameserver/ { print \\$2 }" /etc/resolv.conf 2>/dev/null | paste -sd, -)"']
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {};
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=");
                    if (i > 0) v[line.slice(0, i)] = line.slice(i + 1).trim();
                }
                dns.mode = v.mode || "auto";
                dns.servers = v.servers || "";
                dns.current = (v.ns || "").replace(/,/g, ", ");
            }
        }
    }
}
