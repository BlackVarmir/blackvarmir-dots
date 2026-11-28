import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Підключили Bluetooth-навушники — звук одразу йде на них.
// WirePlumber не завжди це робить, якщо вихід раніше вибирали вручну.
// При відключенні PipeWire сам повертає попередній вихід.
Scope {
    id: root

    property bool ready: false      // перші 3 с після запуску не чіпаємо вихід
    property var pending: null

    Timer { interval: 3000; running: true; onTriggered: root.ready = true }

    Connections {
        target: Pipewire.nodes
        ignoreUnknownSignals: true
        function onObjectInsertedPost(node) {
            if (root.ready && node && node.isSink && !node.isStream) {
                root.pending = node;
                settle.restart();
            }
        }
    }

    // Ім'я вузла приходить із реєстру не миттєво — перевіряємо з маленькою затримкою
    Timer {
        id: settle
        interval: 600
        onTriggered: {
            const n = root.pending;
            root.pending = null;
            if (n && String(n.name).startsWith("bluez_output")) Pipewire.preferredDefaultAudioSink = n;
        }
    }
}
