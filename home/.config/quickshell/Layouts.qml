pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Розкладки клавіатури: код xkb, назва для людей, коротка позначка і назва,
// яку Hyprland надсилає в події activelayout (niri — у KeyboardLayoutsChanged, див. Compositor.qml).
Singleton {
    id: root

    readonly property var catalog: [
        { value: "us", label: "English (US)", short: "EN", xkb: "English (US)" },
        { value: "gb", label: "English (UK)", short: "GB", xkb: "English (UK)" },
        { value: "ua", label: "Українська", short: "UK", xkb: "Ukrainian" },
        { value: "ru", label: "Русский", short: "RU", xkb: "Russian" },
        { value: "pl", label: "Polski", short: "PL", xkb: "Polish" },
        { value: "de", label: "Deutsch", short: "DE", xkb: "German" },
        { value: "fr", label: "Français", short: "FR", xkb: "French" },
        { value: "cz", label: "Čeština", short: "CZ", xkb: "Czech" }
    ]

    // Поточна розкладка (код xkb). Оновлюється з подій Hyprland.
    property string current: Settings.data.kbLayouts[0] ?? "us"
    property string previous: current
    property real switchedAt: 0
    property real quietUntil: 0
    signal switched()
    signal reverted()

    // Alt + Shift + Tab: Shift, натиснутий при затиснутому Alt, уже перемкнув мову,
    // перш ніж Hyprland побачив Tab. Прив'язка Alt + Shift + Tab кличе це (qs ipc call layout
    // undoSwitch), щоб повернути мову назад. Команда може прийти раніше за подію перемикання:
    // тоді запам'ятовуємо запит, і перемикання, що надійде найближчим часом, скасується.
    property real undoRequestedAt: 0
    function undoRecentSwitch() {
        if (Date.now() - switchedAt > 1500) { undoRequestedAt = Date.now(); return; }
        if (Settings.data.kbToggle !== "alt_shift") return;
        const idx = Array.from(Settings.data.kbLayouts).indexOf(previous);
        if (idx < 0) return;
        quietUntil = Date.now() + 600;
        switchedAt = 0;
        reverted();
        Compositor.switchLayout(idx);
    }

    function find(code) {
        return catalog.find(c => c.value === code) ?? { value: code, label: code, short: code.toUpperCase(), xkb: code };
    }

    // «English (US)» / «Ukrainian» / «Ukrainian (phonetic)» → код
    function fromXkb(name) {
        const exact = catalog.find(c => c.xkb === name);
        if (exact) return exact.value;
        const loose = catalog.find(c => name.startsWith(c.xkb.split(" (")[0]));
        return loose ? loose.value : name.slice(0, 2).toLowerCase();
    }

    // Застосувати розкладку: silent — без сигналу switched (початковий стан)
    function apply(code, silent) {
        if (code === current) return;
        previous = current;
        current = code;
        if (silent || Date.now() < quietUntil) return;
        switchedAt = Date.now();
        switched();
        if (Date.now() - undoRequestedAt < 600) { undoRequestedAt = 0; undoRecentSwitch(); }
    }

    IpcHandler {
        target: "layout"
        function undoSwitch(): void { root.undoRecentSwitch(); }
    }

    // Істина — активна розкладка основної клавіатури з hyprctl. Події activelayout
    // приходять від кожного пристрою окремо (кнопки живлення, віртуальні клавіатури…)
    // у довільному порядку, тож за останньою подією розкладку брати не можна.
    Process {
        id: probe
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards ?? [];
                    const main = kbs.find(k => k.main) ?? kbs[0];
                    if (!main?.active_keymap) return;
                    const code = root.fromXkb(main.active_keymap);
                    root.apply(code, settle.silent);
                    // Клавіатури розійшлися (скажімо, з'явився віртуальний пристрій): «next» для всіх
                    // тоді дає різні розкладки. Вирівнюємо всі до розкладки основної.
                    const idx = Array.from(Settings.data.kbLayouts).indexOf(code);
                    if (idx >= 0 && kbs.some(k => k.active_keymap !== main.active_keymap))
                        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(idx)]);
                } catch (e) {}
            }
        }
    }

    // Події від усіх клавіатур приходять майже разом: чекаємо, поки вляжуться
    Timer {
        id: settle
        property bool silent: false
        interval: 60
        onTriggered: probe.running = true
    }

    Component.onCompleted: {
        if (Compositor.niri) return;
        settle.silent = true;
        settle.restart();
    }

    // niri: розкладку надсилає сам композитор (KeyboardLayoutsChanged / KeyboardLayoutSwitched)
    property bool niriSeen: false
    function fromNiri() {
        const name = Compositor.kbNames[Compositor.kbIdx];
        if (!name) return;
        apply(fromXkb(name), !niriSeen);
        niriSeen = true;
    }
    Connections {
        target: Compositor
        enabled: Compositor.niri
        function onKbIdxChanged() { root.fromNiri(); }
        function onKbNamesChanged() { root.fromNiri(); }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // activelayout>>назва_клавіатури,Назва розкладки
            if (event.name !== "activelayout") return;
            settle.silent = false;
            settle.restart();
        }
    }
}
