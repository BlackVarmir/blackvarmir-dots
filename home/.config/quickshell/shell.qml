//@ pragma UseQApplication
//@ pragma StateDir $BASE/blackvarmir
//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell

// BlackVarmir Shell: точка входу Quickshell (~/.config/quickshell/shell.qml).
// Запуск: qs   ·   перезапуск після змін не потрібен — Quickshell перезавантажує файли сам.
ShellRoot {
    // Singleton у Quickshell створюється, лише коли на нього вперше посилаються. DotsUpdate
    // раніше згадувався тільки в Налаштуваннях → Система, тож його таймери (перевірка через
    // 2 хв після старту і раз на 3 год) і автооновлення не працювали, поки туди не зайдеш.
    // Compositor під niri тримає потік подій (столи, вікна, розкладки) — теж будимо одразу.
    Component.onCompleted: {
        DotsUpdate.check();
        if (Compositor.niri) Compositor.workspaces;
    }

    // Панель на кожному моніторі
    Variants {
        model: Quickshell.screens
        Bar {}
    }

    Spotlight {}
    Overview {}
    ControlCenter {}
    Notifications {}
    SettingsWindow {}
    Osd {}
    BtAudio {}
    AltTab {}
    Lock {}

    // Етап 6: знімки й запис, буфер обміну, календар і погода
    Variants {
        model: Quickshell.screens
        CaptureOverlay {}
    }
    CaptureToast {}
    Clipboard {}
    CalendarPopup {}
    Keybinds {}

    // Етап 7: оновлення і знімки системи
    UpdatesPopup {}
    SnapshotBanner {}

    // Етап 8: установник (живий сеанс: BV_INSTALLER=1, або qs ipc call installer open)
    Installer {}
}
