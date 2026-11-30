import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth

// Рядок пристрою Bluetooth: підключити / відключити / з'єднати, а для запам'ятованих ще й «Забути»
// (з підтвердженням, щоб не видалити пристрій випадковим кліком).
Rectangle {
    id: row

    required property var device
    property string glyph: ""

    readonly property bool busy: device.pairing || device.state === BluetoothDeviceState.Connecting
    readonly property bool known: device.paired || device.bonded
    property bool confirmForget: false

    implicitHeight: 56
    radius: 12
    color: device.connected ? Theme.accentSoft : (area.containsMouse ? Theme.hover : "transparent")
    border.width: device.connected ? 1 : 0
    border.color: Theme.accentBorder

    // Після спарювання одразу підключаємо — інакше миша/навушники лишаються «спареними», але не працюють
    Connections {
        target: row.device
        function onPairedChanged() {
            if (row.device.paired && !row.device.connected) {
                row.device.trusted = true;
                row.device.connect();
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 12

        Text {
            text: row.glyph
            color: row.device.connected ? Theme.emerald : Theme.textMuted
            font.family: Theme.mono
            font.pixelSize: 16
            Layout.preferredWidth: 18
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: row.device.name || row.device.address
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 14
                font.weight: row.device.connected ? Font.DemiBold : Font.Normal
            }
            Text {
                text: row.busy ? Tr.t("bt.connecting")
                    : row.device.connected
                        ? (row.device.batteryAvailable ? Tr.t("bt.connectedBattery", Math.round(row.device.battery * 100)) : Tr.t("bt.connected"))
                    : row.device.paired ? Tr.t("bt.notConnected") : Tr.t("bt.ready")
                color: Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 12
            }
        }

        // Забути (видалити спарювання в BlueZ). Після цього пристрій зникає зі списку або з'являється в «Поруч»
        IconButton {
            visible: !row.busy && row.known && !row.confirmForget
            glyph: ""
            tip: Tr.t("bt.forgetTip")
            onClicked: row.confirmForget = true
        }
        VButton {
            visible: row.confirmForget
            variant: "ghost"
            text: Tr.t("common.cancel")
            onClicked: row.confirmForget = false
        }
        VButton {
            visible: row.confirmForget
            variant: "danger"
            text: Tr.t("bt.forget")
            onClicked: {
                row.confirmForget = false;
                row.device.forget();
            }
        }

        VButton {
            visible: !row.busy && !row.confirmForget
            // Підключений, але не спарений (так буває, коли пристрій сам пристукав раніше за агент):
            // звуку/введення не буде, поки не спарити — тож пропонуємо саме це
            readonly property bool needsPair: !row.device.paired
            variant: row.device.connected && !needsPair ? "ghost" : "secondary"
            text: needsPair ? Tr.t("bt.pair") : row.device.connected ? Tr.t("bt.disconnect") : Tr.t("bt.connect")
            onClicked: {
                if (needsPair) {
                    row.device.trusted = true;
                    row.device.pair();
                } else if (row.device.connected) {
                    row.device.disconnect();
                } else {
                    row.device.connect();
                }
            }
        }
    }
}
