import QtQuick
import Quickshell
import Quickshell.Widgets

// Меню значка в треї, яке малює сама оболонка, замість системного меню Qt (item.display()).
// Системне меню Quickshell 0.3.2 валить усю оболонку (segfault), якщо програма прибирає
// свій значок, поки меню ще живе, наприклад після пунктів «Quit» або «Restart».
// Тут меню просто закривається. Підменю відкриваються в тому ж вікні, з кнопкою «назад».
PopupWindow {
    id: root

    property var trayItem: null       // SystemTrayItem, чиє меню показуємо
    property Item anchorItem: null    // значок на панелі, під яким з'являється меню
    property var stack: []            // відкриті підменю (QsMenuEntry), від верхнього до поточного
    readonly property var current: stack.length > 0 ? stack[stack.length - 1] : (trayItem ? trayItem.menu : null)

    function open(item, anchor) {
        stack = [];
        trayItem = item;
        anchorItem = anchor;
        visible = true;
    }
    // Коли меню закрив клік по самому значку, toggle() не має відкрити його знову
    property var closedItem: null
    property double closedAt: 0
    function close() {
        if (trayItem) { closedItem = trayItem; closedAt = Date.now(); }
        visible = false;
        stack = [];
        trayItem = null;
        anchorItem = null;
    }
    function toggle(item, anchor) {
        if (visible && trayItem === item) close();
        else if (closedItem === item && Date.now() - closedAt < 400) closedItem = null;
        else open(item, anchor);
    }
    function activate(entry) {
        if (!entry.enabled || entry.isSeparator) return;
        if (entry.hasChildren) {
            stack = stack.concat([entry]);
            return;
        }
        entry.triggered();
        close();
    }

    anchor.item: anchorItem
    anchor.rect.x: 0
    anchor.rect.y: 0
    anchor.rect.width: anchorItem ? anchorItem.width : 0
    anchor.rect.height: anchorItem ? anchorItem.height + 10 : 0
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    // Клік повз меню закриває його (по вікнах — сам композитор; по панелі — Bar.qml,
    // бо клік по іншій поверхні оболонки Wayland не вважає кліком «повз»)
    grabFocus: true
    onVisibleChanged: if (!visible && trayItem) close()

    implicitWidth: 260
    implicitHeight: card.height
    color: "transparent"

    QsMenuOpener {
        id: opener
        menu: root.visible ? root.current : null
    }

    Rectangle {
        id: card
        width: parent.width
        height: col.implicitHeight + 12
        radius: Theme.radiusTile
        color: Qt.rgba(17 / 255, 17 / 255, 19 / 255, 0.97)
        border.width: 1
        border.color: Theme.hairlineStrong

        focus: true
        Keys.onEscapePressed: {
            if (root.stack.length > 0) root.stack = root.stack.slice(0, -1);
            else root.close();
        }

        Column {
            id: col
            x: 6
            y: 6
            width: parent.width - 12

            // «Назад» у підменю
            Rectangle {
                visible: root.stack.length > 0
                width: col.width
                height: visible ? 34 : 0
                radius: 8
                color: backArea.containsMouse ? Theme.hover : "transparent"
                Text {
                    id: backGlyph
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    horizontalAlignment: Text.AlignHCenter
                    text: "‹"
                    color: Theme.textMuted
                    font.family: Theme.font
                    font.pixelSize: 16
                }
                Text {
                    anchors.left: backGlyph.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: root.stack.length > 0 ? root.stack[root.stack.length - 1].text.replace(/_/g, "") : ""
                    color: Theme.textSubtle
                    font.family: Theme.font
                    font.pixelSize: 13
                }
                MouseArea {
                    id: backArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.stack = root.stack.slice(0, -1)
                }
            }

            Repeater {
                model: opener.children

                Item {
                    id: row
                    required property var modelData
                    readonly property var entry: modelData
                    width: col.width
                    height: entry.isSeparator ? 11 : 34

                    Rectangle {
                        visible: row.entry.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        x: 4
                        width: parent.width - 8
                        height: 1
                        color: Theme.hairline
                    }

                    Rectangle {
                        visible: !row.entry.isSeparator
                        anchors.fill: parent
                        radius: 8
                        color: rowArea.containsMouse && row.entry.enabled ? Theme.hover : "transparent"
                        opacity: row.entry.enabled ? 1 : 0.45

                        // Позначка (прапорець, перемикач) або значок пункту
                        Item {
                            id: lead
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            Text {
                                anchors.centerIn: parent
                                visible: row.entry.buttonType !== QsMenuButtonType.None
                                text: row.entry.checkState === Qt.Checked
                                    ? (row.entry.buttonType === QsMenuButtonType.RadioButton ? "●" : "✓") : ""
                                color: Theme.emerald
                                font.family: Theme.font
                                font.pixelSize: 12
                            }
                            IconImage {
                                anchors.fill: parent
                                visible: row.entry.buttonType === QsMenuButtonType.None && row.entry.icon !== ""
                                source: row.entry.icon
                            }
                        }
                        Text {
                            anchors.left: lead.right
                            anchors.leftMargin: 10
                            anchors.right: arrow.left
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            // «_» у DBusMenu позначає клавішу-прискорювач, не показуємо його
                            text: row.entry.text.replace(/_(?=\S)/g, "")
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 13
                        }
                        Text {
                            id: arrow
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.entry.hasChildren ? "›" : ""
                            color: Theme.textSubtle
                            font.family: Theme.font
                            font.pixelSize: 16
                        }
                        MouseArea {
                            id: rowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: row.entry.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.activate(row.entry)
                        }
                    }
                }
            }
        }
    }
}
