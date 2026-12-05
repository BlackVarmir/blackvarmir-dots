import QtQuick
import QtQuick.Layouts

// Сповіщення: скільки висять спливаючі картки, чи показувати їх поверх вікон на весь екран
// і які застосунки важливі (їхні сповіщення показуються довше і навіть під час відео й «Не турбувати»).
SetPage {
    id: page

    title: Tr.t("set.notifications")
    subtitle: Tr.t("notifset.subtitle")

    function secs(v) {
        return v === 0 ? Tr.t("notifset.untilClosed") : Tr.t("unit.sec", v);
    }
    function opts(list) {
        return list.map(v => ({ value: v, label: secs(v) }));
    }

    // Застосунки, що вже надсилали сповіщення, плюс позначені раніше
    readonly property var apps: {
        const all = Settings.data.notifApps.slice();
        for (const a of Settings.data.notifImportantApps) if (all.indexOf(a) === -1) all.push(a);
        return all.sort((a, b) => a.localeCompare(b));
    }

    function setImportant(app, on) {
        const list = Settings.data.notifImportantApps.filter(a => a !== app);
        if (on) list.push(app);
        Settings.set("notifImportantApps", list);
    }

    SetCard {
        label: Tr.t("notifset.popupEyebrow")

        SetRow {
            divider: false
            stacked: true
            label: Tr.t("notifset.time")
            Segmented {
                options: page.opts([5, 10, 20])
                current: Settings.data.notifTime
                onPicked: v => Settings.set("notifTime", v)
            }
        }
        SetRow {
            stacked: true
            label: Tr.t("notifset.importantTime")
            hint: Tr.t("notifset.importantTimeHint")
            Segmented {
                options: page.opts([30, 60, 0])
                current: Settings.data.notifImportantTime
                onPicked: v => Settings.set("notifImportantTime", v)
            }
        }
        SetRow {
            label: Tr.t("notifset.fullscreen")
            hint: Tr.t("notifset.fullscreenHint")
            Toggle {
                checked: Settings.data.notifOverFullscreen
                onToggled: v => Settings.set("notifOverFullscreen", v)
            }
        }
    }

    SetCard {
        label: Tr.t("notifset.appsEyebrow")

        SetRow {
            divider: false
            label: Tr.t("notifset.appsHint")
            hint: page.apps.length === 0 ? Tr.t("notifset.appsEmpty") : ""
        }
        Repeater {
            model: page.apps
            SetRow {
                required property var modelData
                label: modelData
                Toggle {
                    checked: Settings.data.notifImportantApps.indexOf(modelData) !== -1
                    onToggled: v => page.setImportant(modelData, v)
                }
            }
        }
    }
}
