-- Автозапуск разом із сесією.
-- https://wiki.hypr.land/configuring/core/autostart/
-- Усе тут подієве: жоден процес не опитує систему щосекунди.
-- Файли в ~/.config/blackvarmir/ створює застосунок «Налаштування»; якщо їх ще немає,
-- використовуються стандартні з цього репозиторію.

local cfg = "$HOME/.config/blackvarmir"

hl.on("hyprland.start", function()
    -- Оболонка: панель, Spotlight, огляд, центр керування, налаштування, сповіщення
    hl.exec_cmd("qs")
    -- Сторож: якщо гаряче перезавантаження оболонки не вдалося (буває після git pull),
    -- перезапускає її повністю. Журнал: journalctl --user -t bv-qs-watch
    hl.exec_cmd("$HOME/.config/hypr/scripts/bv-qs-watch")

    -- Шпалери з плавним переходом (вибрані в налаштуваннях або Varmir Aura)
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("sleep 1 && awww img \"$(cat " .. cfg .. "/wallpaper 2>/dev/null || echo ~/.local/share/blackvarmir/wallpapers/varmir-aura.png)\" --transition-type fade")

    -- Блокування і сон за бездіяльності
    -- (як служба systemd: перезапускається, якщо впаде; журнал — journalctl --user -u blackvarmir-idle)
    hl.exec_cmd("$HOME/.config/hypr/scripts/bv-daemon idle")

    -- Нічне світло за розкладом (керується з налаштувань і центру керування)
    hl.exec_cmd("$HOME/.config/hypr/scripts/bv-daemon sunset")

    -- Курсор Bibata і для самого Hyprland
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Classic 24")

    -- Темна тема GTK/портал при першому вході. install.sh записує ті самі значення в chroot, але там
    -- немає сеансу D-Bus, і запис міг не дійти (Chrome у режимі «Device» тоді білий). Один раз у
    -- справжньому сеансі, щоб не заважати подальшому вибору теми користувачем.
    hl.exec_cmd([[sh -c 'm="$HOME/.local/state/blackvarmir/gtk-theme-applied"; [ -f "$m" ] && exit 0
        gsettings set org.gnome.desktop.interface color-scheme prefer-dark
        gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark
        gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark
        mkdir -p "$(dirname "$m")" && touch "$m"']])

    -- Агент автентифікації (вікно пароля для pkexec, налаштувань системи тощо)
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    -- Агент Bluetooth: без нього миші/клавіатури (PIN, Just Works) не спарюються
    hl.exec_cmd("command -v bt-agent >/dev/null && exec bt-agent -c NoInputNoOutput")

    -- Історія буфера обміну (текст і картинки)
    -- Історія буфера: 500 записів (паролі, позначені менеджерами як приховані, не зберігаються)
    hl.exec_cmd("wl-paste --type text --watch cliphist -max-items 500 store")
    hl.exec_cmd("wl-paste --type image --watch cliphist -max-items 500 store")
end)
