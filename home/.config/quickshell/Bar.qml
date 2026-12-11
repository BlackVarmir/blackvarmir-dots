import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Widgets

// Верхня панель: три скляні «острівці».
// Ліво: логотип (відкриває Spotlight) · робочі столи · активне вікно.
// Центр: годинник і дата. Право: трей · оновлення · розкладка · гучність · батарея.
// Усе оновлюється подіями (Hyprland IPC або niri event-stream, PipeWire, UPower, StatusNotifier),
// без опитування.
PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: Theme.barMargin
        left: Theme.edge
        right: Theme.edge
    }
    implicitHeight: Theme.barHeight
    color: "transparent"

    WlrLayershell.namespace: "varmir-bar"
    // niri: розмиття лише під карткою, без прозорих ділянок навколо (у Hyprland це робить
    // layer_rule «varmir-glass» з ignore_alpha)
    BackgroundEffect.blurRegion: Compositor.niri ? glassShape : null
    Region {
        id: glassShape
        Region { item: leftIsland; radius: Theme.radiusIsland }
        Region { item: recIsland.visible ? recIsland : null; radius: Theme.radiusIsland }
        Region { item: clockIsland; radius: Theme.radiusIsland }
        Region { item: trayIsland.visible ? trayIsland : null; radius: Theme.radiusIsland }
        Region { item: rightIsland; radius: Theme.radiusIsland }
    }
    WlrLayershell.layer: WlrLayer.Top

    // Стан, що потрібен кільком острівцям
    readonly property var monitor: Hyprland.monitorFor(bar.screen)
    readonly property string kbLayout: Layouts.find(Layouts.current).short

    // niri: номери столів цього монітора. Оновлюються лише коли змінився сам перелік,
    // бо новий масив перестворює крапки і зриває анімацію ширини.
    property var niriIds: []
    function refreshNiriIds() {
        const ids = Compositor.workspacesOn(bar.screen?.name ?? "").map(w => w.id);
        if (JSON.stringify(ids) !== JSON.stringify(niriIds)) niriIds = ids;
    }
    Connections {
        target: Compositor
        enabled: Compositor.niri
        function onWorkspacesChanged() { bar.refreshNiriIds(); }
    }
    Component.onCompleted: if (Compositor.niri) refreshNiriIds()

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    // ───────────── Ліво ─────────────
    Island {
        id: leftIsland
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        padding: 8
        spacing: 14

        // Логотип-хвиля: кнопка Spotlight
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 28
            radius: Theme.radiusChip
            color: logoArea.containsMouse ? Theme.accentBorder : Theme.accentSoft

            Behavior on color { ColorAnimation { duration: Theme.fast } }

            Row {
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: [16, 11, 6, 11, 16]
                    Rectangle {
                        required property int modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: modelData
                        radius: 1.5
                        gradient: Gradient {
                            GradientStop { position: 0; color: Theme.emerald }
                            GradientStop { position: 1; color: Theme.cyan }
                        }
                    }
                }
            }

            MouseArea {
                id: logoArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.toggleSpotlight()
            }
        }

        // Робочі столи (динамічні): активний — витягнута градієнтна пігулка,
        // зайнятий — яскрава крапка, порожній — тьмяна.
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Repeater {
                model: Compositor.niri ? bar.niriIds : Workspaces.ids

                Rectangle {
                    id: dot
                    required property int modelData
                    required property int index
                    readonly property int wsId: modelData
                    readonly property var ws: Compositor.niri ? null : Workspaces.find(wsId)
                    readonly property var nws: Compositor.niri ? (Compositor.workspaces.find(w => w.id === wsId) ?? null) : null
                    readonly property bool active: Compositor.niri ? (nws?.is_active ?? false) : bar.monitor?.activeWorkspace?.id === wsId
                    readonly property bool occupied: Compositor.niri ? Compositor.windowCount(wsId) > 0 : (ws?.toplevels?.values?.length ?? 0) > 0
                    // Порожній стіл наприкінці: пунктирна крапка «новий» (niri завжди тримає один такий)
                    readonly property bool fresh: !active && (Compositor.niri
                        ? index === bar.niriIds.length - 1 && !occupied
                        : Workspaces.trailing === wsId)

                    anchors.verticalCenter: parent.verticalCenter
                    width: active ? 26 : (occupied ? 8 : 6)
                    height: active || occupied ? 8 : 6
                    radius: height / 2
                    color: fresh ? "transparent" : (active ? Theme.emerald : (occupied ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.2)))
                    border.width: fresh ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, 0.35)
                    gradient: active ? activeGradient : null

                    Gradient {
                        id: activeGradient
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.emerald }
                        GradientStop { position: 1; color: Theme.cyan }
                    }

                    Behavior on width {
                        NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        // activate() сам підбирає синтаксис (Lua чи старий hyprlang)
                        onClicked: Compositor.niri ? (dot.nws && Compositor.focusWorkspace(dot.nws)) : Workspaces.go(dot.wsId)
                    }
                }
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 18
            color: Qt.rgba(1, 1, 1, 0.1)
            visible: windowTitle.text.length > 0
        }

        Text {
            id: windowTitle
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 360)
            elide: Text.ElideRight
            text: Compositor.niri ? (Compositor.focusedWindow?.title ?? "") : (Hyprland.activeToplevel?.title ?? "")
            color: Theme.textMuted
            font.family: Theme.font
            font.pixelSize: 13
        }
    }

    // ───────────── Центр (клік відкриває календар і погоду) ─────────────
    // Під час запису екрана ліворуч від годинника — острівець з часом запису
    Island {
        id: recIsland
        visible: Capture.recording
        anchors.right: clockIsland.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        padding: 14
        spacing: 10
        clickable: true
        onClicked: Capture.stop()

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 9
            height: 9
            radius: 5
            color: Theme.error
            SequentialAnimation on opacity {
                running: Capture.recording
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 700 }
                NumberAnimation { to: 1; duration: 700 }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const sec = Math.floor((recClock.date.getTime() - Capture.recordStart) / 1000);
                return String(Math.floor(sec / 60)).padStart(2, "0") + ":" + String(Math.max(0, sec) % 60).padStart(2, "0");
            }
            color: Theme.text
            font.family: Theme.mono
            font.pixelSize: 13
            SystemClock { id: recClock; precision: SystemClock.Seconds; enabled: Capture.recording }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: ""
            color: Theme.textMuted
            font.family: Theme.mono
            font.pixelSize: 11
        }
    }

    Island {
        id: clockIsland
        anchors.centerIn: parent
        padding: 18
        spacing: 10
        clickable: true
        highlighted: Panels.calendarOpen
        onClicked: Panels.toggleCalendar()

        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(clock.date, Settings.clock24 ? "HH:mm" : "h:mm AP")
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: clock.date.toLocaleDateString(Tr.locale, "ddd, d MMMM")
            color: Theme.textMuted
            font.family: Theme.font
            font.pixelSize: 13
        }

        Text {
            visible: Settings.data.weatherInBar && Weather.ready
            anchors.verticalCenter: parent.verticalCenter
            text: Weather.glyph(Weather.current?.code ?? 3, Weather.current?.isDay) + " " + Weather.deg(Weather.current?.temp ?? 0)
            color: Weather.stale ? Theme.textSubtle : Theme.textMuted
            font.family: Theme.mono
            font.pixelSize: 13
        }
    }

    // ───────────── Трей (StatusNotifierItem: Telegram, Steam, Discord…) ─────────────
    // Лівий клік — головна дія програми (або меню, якщо програма має лише меню),
    // правий — меню, середній — друга дія, колесо — прокрутка (гучність у плеєрах тощо).
    Island {
        id: trayIsland
        visible: SystemTray.items.values.length > 0
        anchors.right: rightIsland.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        padding: 10
        spacing: 10

        Repeater {
            model: SystemTray.items

            Item {
                id: trayItem
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18

                IconImage {
                    anchors.fill: parent
                    source: trayItem.modelData.icon
                    opacity: trayArea.containsMouse ? 1 : 0.85
                }

                MouseArea {
                    id: trayArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: mouse => {
                        const it = trayItem.modelData;
                        const menu = mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && it.onlyMenu);
                        if (menu && it.hasMenu) {
                            trayMenu.toggle(it, trayItem);
                        } else if (mouse.button === Qt.MiddleButton) {
                            it.secondaryActivate();
                        } else {
                            it.activate();
                        }
                    }
                    onWheel: wheel => trayItem.modelData.scroll(wheel.angleDelta.y / 120, false)
                }

                // Програма прибрала значок: її меню більше не потрібне
                Component.onDestruction: if (trayMenu.anchorItem === trayItem) trayMenu.close()
            }
        }
    }

    // Меню значків трею (своє, а не системне меню Qt, див. TrayMenu.qml)
    TrayMenu { id: trayMenu }
    // Будь-який клік по панелі, поки меню відкрите, закриває його і йде далі
    MouseArea {
        anchors.fill: parent
        z: 1000
        enabled: trayMenu.visible
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => { trayMenu.close(); mouse.accepted = false; }
    }

    // ───────────── Право (клік відкриває центр керування) ─────────────
    Island {
        id: rightIsland
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        padding: 12
        spacing: 14
        clickable: true
        highlighted: Panels.controlOpen
        onClicked: Panels.toggleControl()

        // Оновлення: лише коли вони є; клік — список (не центр керування)
        Rectangle {
            visible: Updates.count > 0
            anchors.verticalCenter: parent.verticalCenter
            width: updRow.implicitWidth + 14
            height: 22
            radius: 7
            color: Panels.updatesOpen || updArea.containsMouse ? Qt.rgba(16 / 255, 185 / 255, 129 / 255, 0.26) : Qt.rgba(16 / 255, 185 / 255, 129 / 255, 0.16)
            Row {
                id: updRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Updates.news.length > 0 ? "\uf071" : "\uf019"
                    color: Updates.news.length > 0 ? Theme.warning : Theme.emeraldLight
                    font.family: Theme.mono
                    font.pixelSize: 11
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Updates.count
                    color: Theme.emeraldLight
                    font.family: Theme.mono
                    font.pixelSize: 12
                }
            }
            MouseArea {
                id: updArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.toggleUpdates()
            }
        }

        // Розкладка
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: layoutText.implicitWidth + 14
            height: 20
            radius: 6
            color: Theme.hover

            Text {
                id: layoutText
                anchors.centerIn: parent
                text: bar.kbLayout
                color: Theme.textMuted
                font.family: Theme.mono
                font.pixelSize: 11
                font.letterSpacing: 1
            }
        }

        // Гучність (колесо миші змінює, клік вимикає звук)
        Item {
            id: volume
            readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: volumeRow.implicitWidth
            implicitHeight: volumeRow.implicitHeight
            visible: audio !== null

            Row {
                id: volumeRow
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (volume.audio?.muted ?? false) ? "" : ""
                    color: Theme.textMuted
                    font.family: Theme.mono
                    font.pixelSize: 15
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round((volume.audio?.volume ?? 0) * 100) + "%"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 13
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.toggleControl()
                onWheel: wheel => {
                    if (!volume.audio) return;
                    const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                    volume.audio.volume = Math.max(0, Math.min(1, volume.audio.volume + step));
                }
            }
        }

        // Батарея (лише на ноутбуці)
        Row {
            id: battery
            readonly property var dev: UPower.displayDevice
            readonly property real level: dev?.percentage ?? 0
            readonly property bool charging: dev?.state === UPowerDeviceState.Charging
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: dev?.isLaptopBattery ?? false

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: battery.charging ? ""
                    : battery.level > 0.85 ? ""
                    : battery.level > 0.6 ? ""
                    : battery.level > 0.35 ? ""
                    : battery.level > 0.15 ? "" : ""
                color: battery.level <= 0.15 && !battery.charging ? Theme.error : Theme.emerald
                font.family: Theme.mono
                font.pixelSize: 14
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(battery.level * 100) + "%"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 13
            }
        }

        // Сповіщення: крапка, якщо є непрочитані; перекреслений дзвінок у режимі «Не турбувати»
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16

            Text {
                anchors.centerIn: parent
                text: NotifStore.dnd ? "\uf1f6" : "\uf0f3"
                color: Theme.textMuted
                font.family: Theme.mono
                font.pixelSize: 14
            }
            Rectangle {
                visible: NotifStore.count > 0 && !NotifStore.dnd
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.rightMargin: -2
                width: 6
                height: 6
                radius: 3
                color: Theme.emerald
            }
        }
    }
}
