pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

// Сервер сповіщень і їхня історія.
// Кожне сповіщення лишається в історії центру керування, доки його не закрити.
// Спливаюча картка — окремий стан: вона зникає через 5 с, а запис в історії лишається.
Singleton {
    id: store

    // «Не турбувати»: картки не спливають, але все потрапляє в історію
    property bool dnd: false
    // Скільки сповіщень прийшло, поки панель була закрита, а DND увімкнено
    property int hiddenCount: 0
    // id сповіщень, що зараз показуються спливаючими картками
    property var popupIds: []
    // Скільки карток показувати одночасно; старіші ховаються, але лишаються в історії
    readonly property int maxPopups: 3

    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length

    function hidePopup(id) {
        popupIds = popupIds.filter(x => x !== id);
    }

    function dismiss(n) {
        hidePopup(n.id);
        n.dismiss();
    }

    function clearAll() {
        const all = list.slice();
        for (let i = 0; i < all.length; i++) all[i].dismiss();
        popupIds = [];
        hiddenCount = 0;
    }

    onDndChanged: if (!dnd) hiddenCount = 0

    // Важливе: термінове від самої програми або від застосунку, позначеного в «Налаштуваннях»
    function isImportant(n) {
        return n.urgency === NotificationUrgency.Critical || Settings.data.notifImportantApps.indexOf(n.appName) !== -1;
    }
    // Скільки мс висить картка; 0 — доки не закрити
    function popupTimeout(n) {
        if (isImportant(n)) return Settings.data.notifImportantTime * 1000;
        return n.expireTimeout > 0 ? n.expireTimeout : Settings.data.notifTime * 1000;
    }

    // Активне вікно на весь екран (відео, гра, презентація): картки не спливають, крім важливих,
    // а ті, що вже на екрані, ховаються. Усе лишається в історії центру керування.
    // Вимикається в «Налаштуваннях» (notifOverFullscreen).
    readonly property bool fullscreen: ToplevelManager.activeToplevel?.fullscreen ?? false
    readonly property bool quietFullscreen: fullscreen && !Settings.data.notifOverFullscreen
    onQuietFullscreenChanged: {
        if (quietFullscreen)
            popupIds = popupIds.filter(id => { const n = list.find(x => x.id === id); return n ? isImportant(n) : false; });
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: false
        actionsSupported: false

        onNotification: n => {
            n.tracked = true;
            // Запам'ятати застосунок, щоб його можна було позначити важливим у «Налаштуваннях»
            const app = n.appName;
            if (app && Settings.data.notifApps.indexOf(app) === -1)
                Settings.set("notifApps", Settings.data.notifApps.concat([app]).slice(-40));
            const important = store.isImportant(n);
            if (store.dnd && !important) {
                store.hiddenCount += 1;
            } else if (store.quietFullscreen && !important) {
                // лише в історію
            } else {
                store.popupIds = store.popupIds.concat([n.id]).slice(-store.maxPopups);
            }
        }
    }
}
