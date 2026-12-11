import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

// Екран блокування через ext-session-lock: якщо оболонка впаде, екран лишиться
// заблокованим (Hyprland покаже суцільний колір), а не відкриється.
// Блокує hypridle: lock_cmd = qs ipc call lock lock (запасний варіант — hyprlock).
Scope {
    id: root

    property bool locked: false
    property string password: ""
    property bool checking: false
    property int failures: 0
    property string error: ""
    property bool capsLock: false
    signal failed()

    // Пульс перемальовування. Після довгого dpms off (екран гасне під блокуванням)
    // Hyprland робить повний modeset, і поверхня блокування може лишитися без кадру:
    // замість годинника і поля пароля видно тло, доки щось не змусить Qt намалювати
    // новий кадр (раніше рятувало лише Ctrl+Alt+F2 → F1). Поки заблоковано, раз на
    // секунду змінюємо непомітний піксель у LockSurface, тож новий кадр приходить
    // одразу після пробудження. hypridle може смикнути його й сам: qs ipc call lock wake
    property int wakeRev: 0
    Timer {
        interval: 1000
        repeat: true
        running: root.locked
        onTriggered: {
            root.wakeRev += 1;
            root.checkLock();
        }
    }

    // Композитор може зняти блокування сам (niri — якщо воно прийшло, коли сеанс уже
    // засинав). Тоді екран відкритий, а locked лишався true, і всі наступні блокування
    // мовчки нічого не робили. Але одразу після запиту блокування ще не підтверджене
    // (а під час засинання niri підтверджує його лише після пробудження), тож рахуємо
    // блокування знятим, лише коли воно вже діяло і потім зникло на 3 с поспіль.
    // Миттєве повторне блокування niri сприймав як помилку протоколу і відключав оболонку,
    // тому нова спроба — через 2 с, не більше трьох поспіль.
    property bool lockSeen: false
    property int lockMissing: 0
    property int relockTries: 0
    function checkLock() {
        if (sessionLock.locked) {
            lockSeen = true;
            lockMissing = 0;
        } else if (lockSeen && ++lockMissing >= 3) {
            dropped();
        }
    }
    function dropped() {
        console.warn("Lock: композитор зняв блокування, спроба " + (relockTries + 1));
        locked = false;
        if (relockTries >= 3) return;
        relockTries += 1;
        relockTimer.restart();
    }
    Timer { id: relockTimer; interval: 2000; onTriggered: if (!root.locked) root.lock() }

    // Перед блокуванням знімаємо кожен монітор (grim) — екран блокування показує
    // цей знімок сильно розмитим. Файли в $XDG_RUNTIME_DIR (tmpfs, доступ лише власнику),
    // після розблокування видаляються. Якщо знімок не встиг за 1,5 с — блокуємо без нього.
    readonly property string snapDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/blackvarmir-lock"
    property int snapRev: 0
    function snapshotOf(name) { return snapDir + "/" + name + ".png"; }

    function lock() {
        if (locked || snapper.running) return;
        Panels.closeAll();
        password = "";
        error = "";
        snapper.command = ["bash", "-c",
            'umask 077; mkdir -p "$1"; d="$1"; shift; for o in "$@"; do grim -l 0 -o "$o" "$d/$o.png" & done; wait',
            "lock", snapDir].concat(Quickshell.screens.map(s => s.name));
        snapper.running = true;
        snapTimeout.restart();
    }
    function engage() {
        snapTimeout.stop();
        if (locked) return;
        snapRev += 1;
        // Пароль майже завжди латиницею: на час блокування вмикаємо першу розкладку,
        // інакше пароль, набраний кирилицею, тричі не підходить і pam_faillock блокує
        // обліковий запис на 10 хв. Після розблокування повертаємо ту, що була.
        layoutBefore = Array.from(Settings.data.kbLayouts).indexOf(Layouts.current);
        if (layoutBefore > 0) Compositor.switchLayout(0);
        locked = true;
    }
    property int layoutBefore: -1
    onLockedChanged: {
        lockSeen = false;
        lockMissing = 0;
        if (locked) return;
        Quickshell.execDetached(["rm", "-rf", snapDir]);
        if (layoutBefore > 0) Compositor.switchLayout(layoutBefore);
        layoutBefore = -1;
    }

    Process {
        id: snapper
        onExited: root.engage()
    }
    Timer { id: snapTimeout; interval: 1500; onTriggered: root.engage() }

    function submit() {
        if (checking || password.length === 0) return;
        checking = true;
        error = "";
        if (!pam.start()) {
            checking = false;
            error = Tr.t("lock.pamError");
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.relockTries = 0; root.lock(); }
        function isLocked(): bool { return root.locked; }
        function wake(): void { root.wakeRev += 1; }
    }

    PamContext {
        id: pam
        // /etc/pam.d/login — той самий стек, що й у hyprlock (pam_faillock теж працює)
        onCompleted: result => {
            root.checking = false;
            if (result === PamResult.Success) {
                root.locked = false;
                root.relockTries = 0;
                root.failures = 0;
                root.password = "";
                return;
            }
            root.failures += 1;
            root.password = "";
            if (!root.error)
                root.error = result === PamResult.MaxTries ? Tr.t("lock.maxTries") : Tr.t("lock.wrong", root.failures);
            root.failed();
        }
        onPamMessage: {
            if (responseRequired) {
                respond(root.password);
                return;
            }
            // Наприклад, pam_faillock: «обліковий запис заблоковано на 10 хв»
            if (messageIsError) root.error = message;
        }
    }

    // Caps Lock: Hyprland знає стан основної клавіатури
    Process {
        id: capsProbe
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards ?? [];
                    const main = kb.find(k => k.main) ?? kb[0];
                    root.capsLock = main?.capsLock ?? false;
                } catch (e) {}
            }
        }
    }
    function checkCaps() { if (!capsProbe.running) capsProbe.running = true; }

    WlSessionLock {
        id: sessionLock
        locked: root.locked

        WlSessionLockSurface {
            id: lockSurface
            color: Theme.canvas
            LockSurface {
                anchors.fill: parent
                lock: root
                snapshot: lockSurface.screen ? "file://" + root.snapshotOf(lockSurface.screen.name) + "?rev=" + root.snapRev : ""
            }
        }
    }
}
