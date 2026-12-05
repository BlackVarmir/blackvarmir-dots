import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

// Спливаючі картки праворуч під панеллю.
// Самі сповіщення живуть у NotifStore; тут лише ті, що зараз «спливли».
PanelWindow {
    id: root

    readonly property var popups: NotifStore.list.filter(n => NotifStore.popupIds.indexOf(n.id) !== -1)

    anchors {
        top: true
        right: true
    }
    margins {
        top: Theme.barMargin + Theme.barHeight + 10
        right: Theme.edge
    }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 380
    implicitHeight: Math.max(1, stack.implicitHeight)
    color: "transparent"
    // Коли відкритий центр керування, сповіщення вже видно там
    visible: popups.length > 0 && !Panels.controlOpen

    WlrLayershell.namespace: "varmir-notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    // niri: розмиття лише під картками, без проміжків між ними (у Hyprland це робить
    // layer_rule «varmir-glass» з ignore_alpha)
    property var cards: []
    BackgroundEffect.blurRegion: Compositor.niri ? glassShape : null
    Region { id: glassShape; regions: shapes.instances }
    Variants {
        id: shapes
        model: root.cards
        Region { required property var modelData; item: modelData; radius: Theme.radiusTile }
    }

    Column {
        id: stack
        width: parent.width
        spacing: 10

        Repeater {
            model: root.popups
            onItemAdded: (i, item) => root.cards = root.cards.concat([item])
            onItemRemoved: (i, item) => root.cards = root.cards.filter(c => c !== item)

            NotificationCard {
                id: card
                required property var modelData
                notification: modelData
                width: stack.width
                onCloseRequested: NotifStore.dismiss(modelData)

                // Картка ховається, але сповіщення лишається в історії
                Timer {
                    readonly property int timeout: NotifStore.popupTimeout(card.notification)
                    running: timeout > 0
                    interval: timeout
                    onTriggered: NotifStore.hidePopup(card.notification.id)
                }
            }
        }
    }
}
