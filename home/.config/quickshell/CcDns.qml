import QtQuick
import QtQuick.Layouts

// Підменю DNS: Авто (від мережі), Cloudflare, Quad9, Google або свої адреси.
// Зміна просить пароль (pkexec) і діє для всіх мереж.
ColumnLayout {
    id: page

    signal back()

    spacing: 10

    Component.onCompleted: Dns.refresh()

    PageHeader {
        Layout.fillWidth: true
        title: "DNS"
        onBack: page.back()
        Text {
            text: Dns.busy ? Tr.t("dns.working") : ""
            color: Theme.emerald
            font.family: Theme.mono
            font.pixelSize: 11
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentHeight: sections.implicitHeight

        ColumnLayout {
            id: sections
            width: parent.width
            spacing: 6

            // Cloudflare One / WARP перехоплює DNS, поки підключений
            Rectangle {
                visible: Warp.connected
                Layout.fillWidth: true
                Layout.bottomMargin: 6
                implicitHeight: warpCol.implicitHeight + 24
                radius: 12
                color: Theme.accentSoft
                border.width: 1
                border.color: Theme.accentBorder
                ColumnLayout {
                    id: warpCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: Tr.t("dns.warpOn", Warp.title)
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: 12
                    }
                    VButton {
                        Layout.alignment: Qt.AlignRight
                        variant: "secondary"
                        enabled: !Warp.busy
                        text: Warp.busy ? Tr.t("vpn.working") : Tr.t("warp.disconnect")
                        onClicked: Warp.toggle()
                    }
                }
            }

            Eyebrow { text: Tr.t("dns.servers") }

            Repeater {
                model: Dns.presets

                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool chosen: Dns.mode === modelData.id

                    Layout.fillWidth: true
                    implicitHeight: 52
                    radius: 12
                    color: chosen ? Theme.accentSoft : (rowArea.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                    border.width: chosen ? 1 : 0
                    border.color: Theme.accentBorder

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !Dns.busy && !row.chosen
                        onClicked: Dns.set(row.modelData.id)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            text: row.chosen ? "\uf192" : "\uf10c"
                            color: row.chosen ? Theme.emerald : Theme.textMuted
                            font.family: Theme.mono
                            font.pixelSize: 14
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: row.modelData.name
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: 14
                                font.weight: row.chosen ? Font.DemiBold : Font.Normal
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: row.modelData.desc
                                color: Theme.textMuted
                                font.family: Theme.font
                                font.pixelSize: 12
                            }
                        }
                    }
                }
            }

            // ───────── Свої адреси ─────────
            Eyebrow { Layout.topMargin: 12; text: Tr.t("dns.custom") }

            Text {
                visible: Dns.mode === "custom"
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: "\uf192  " + Dns.servers.replace(/,/g, ", ")
                color: Theme.emerald
                font.family: Theme.font
                font.pixelSize: 13
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: 8
                    color: Theme.inset
                    border.width: 1
                    border.color: input.activeFocus ? Theme.accentBorder : Theme.hairlineStrong
                    clip: true

                    TextInput {
                        id: input
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        selectByMouse: true
                        color: Theme.text
                        selectionColor: Theme.accentSoft
                        font.family: Theme.font
                        font.pixelSize: 13
                        onAccepted: applyButton.clicked()
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: input.text.length === 0
                            text: Tr.t("dns.customHint")
                            color: Theme.textMuted
                            font: input.font
                        }
                    }
                }
                VButton {
                    id: applyButton
                    variant: "primary"
                    enabled: !Dns.busy && input.text.trim() !== ""
                    text: Tr.t("dns.apply")
                    onClicked: Dns.set("custom", input.text)
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: Tr.t("dns.customDesc")
                color: Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 11
            }

            Text {
                visible: Dns.error !== ""
                Layout.fillWidth: true
                Layout.topMargin: 6
                wrapMode: Text.WordWrap
                text: Dns.error
                color: Theme.error
                font.family: Theme.font
                font.pixelSize: 12
            }

            Text {
                visible: Dns.current !== ""
                Layout.fillWidth: true
                Layout.topMargin: 12
                wrapMode: Text.WordWrap
                text: Tr.t("dns.now", Dns.current)
                color: Theme.textSubtle
                font.family: Theme.mono
                font.pixelSize: 11
            }
        }
    }
}
