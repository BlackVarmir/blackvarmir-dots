-- Гарячі клавіші. https://wiki.hypr.land/configuring/core/binds/
-- Головний модифікатор — Super (клавіша Windows).
-- У віртуальній машині хост забирає Super собі (лаунчер хоста відкривається замість нашого),
-- тому там головним стає Alt.

local in_vm    = require("modules/vm")
local mod      = in_vm and "ALT" or "SUPER"
local terminal = "kitty"

-- desc — ключ перекладу (Strings.qml) для шпаргалки гарячих клавіш (Super + K, Keybinds.qml).
-- Шпаргалка читає hyprctl binds -j і показує лише прив'язки з описом, згрупованими
-- за другою частиною ключа: kb.<група>.<дія>.
local function bind(keys, action, flags, desc)
    if desc then
        flags = flags or {}
        flags.description = desc
    end
    hl.bind(keys, action, flags)
end

------------------------------------------------------------
-- Оболонка Quickshell (керується через qs ipc)
------------------------------------------------------------
bind(mod .. " + SPACE", hl.dsp.exec_cmd("qs ipc call spotlight toggle"), nil, "kb.shell.spotlight")
-- Інсталятор на live-ISO: сховати/показати його, щоб користуватися терміналом (F12 у самому інсталяторі
-- може не спрацювати, бо він тримає фокус клавіатури; ця комбінація обробляється композитором)
bind(mod .. " + F12",          hl.dsp.exec_cmd("qs ipc call installer peek"))

-- Огляд столів із доком: Super + A (у віртуальній машині Alt + A).
-- Super + Tab, як в Omarchy, перемикає столи, див. розділ «Робочі столи».
bind(mod .. " + A",            hl.dsp.exec_cmd("qs ipc call overview toggle"), nil, "kb.shell.overview")
bind(mod .. " + N",            hl.dsp.exec_cmd("qs ipc call control toggle"), nil, "kb.shell.control")
bind(mod .. " + comma",        hl.dsp.exec_cmd("qs ipc call settings toggle"), nil, "kb.shell.settings")
-- Шпаргалка гарячих клавіш
bind(mod .. " + K",            hl.dsp.exec_cmd("qs ipc call keybinds toggle"), nil, "kb.shell.keybinds")
-- Швидко повернутися на попередній стіл (без огляду)
bind(mod .. " + grave",        hl.dsp.focus({ workspace = "previous" }), nil, "kb.ws.previous")

------------------------------------------------------------
-- Розкладка клавіатури: Alt + Shift у будь-якому порядку.
-- Прив'язки глобальні, тож у підмапі «alttab» (поки тримають Alt після Tab) вони
-- не діють. Інший спосіб перемикання ставить застосунок «Налаштування»
-- (~/.config/blackvarmir/hyprland-user.lua знімає ці прив'язки і ставить свої).
-- locked = true: інакше на екрані блокування розкладку не змінити і пароль не ввести.
------------------------------------------------------------
local next_layout = hl.dsp.exec_cmd("hyprctl switchxkblayout all next")
for i, keys in ipairs({ "ALT + Shift_L", "ALT + Shift_R", "SHIFT + Alt_L", "SHIFT + Alt_R" }) do
    bind(keys, next_layout, { locked = true }, i == 1 and "kb.sys.layout" or nil)
end

------------------------------------------------------------
-- Alt + Tab: перемикання вікон, як в Omarchy (omarchy.org).
-- Фокус переходить одразу, без вікна-перемикача. Так застосунок не бачить «чистого»
-- натискання Alt, яке відкривало б у ньому меню.
-- cycle_next ходить лише по вікнах поточного стола. Коли на столі одне вікно (а столи
-- часто саме такі), Alt + Tab переходить на останнє активне вікно, хоч на якому столі.
-- Назад (Alt + Shift + Tab) вікно, яке покидаємо, опускається, а не піднімається те, на яке
-- переходимо: bring_to_top ставить активне вікно в кінець того самого списку, який обходить
-- cycle_next, тож підняття на зворотному кроці ходило б туди й назад.
-- Shift, натиснутий при затиснутому Alt, перемикає розкладку (див. вище), тому Alt + Shift + Tab
-- ще й просить Quickshell скасувати це перемикання.
------------------------------------------------------------
local function windows_here()
    local ws = hl.get_active_workspace()
    if not ws then return 0 end
    local n = 0
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.id == ws.id then n = n + 1 end
    end
    return n
end

-- У monocle cycle_next не працює (так влаштований цей режим), а cyclenext / cycleprev
-- вважають групу вікон (вкладки) одним пунктом і пропускають її вкладки. Тому там вікна
-- стола обходимо самі, зокрема й вкладки груп: фокус на вкладку перемикає групу.
local function in_monocle()
    local ws = hl.get_active_workspace()
    return ws ~= nil and ws.tiled_layout == "monocle"
end

local function monocle_step(delta)
    local ws = hl.get_active_workspace()
    if not ws then return end
    local list = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.id == ws.id and w.mapped ~= false then
            list[#list + 1] = w
        end
    end
    table.sort(list, function(a, b) return tostring(a.address) < tostring(b.address) end)
    if #list < 2 then return end

    local active = hl.get_active_window()
    local index = 1
    for i, w in ipairs(list) do
        if active and w.address == active.address then index = i end
    end
    local target = list[(index - 1 + delta) % #list + 1]
    hl.dispatch(hl.dsp.focus({ window = "address:" .. tostring(target.address) }))
end

bind("ALT + TAB", function()
    if windows_here() > 1 then
        if in_monocle() then
            monocle_step(1)
        else
            hl.dispatch(hl.dsp.window.cycle_next())
            hl.dispatch(hl.dsp.window.bring_to_top())
        end
    else
        hl.dispatch(hl.dsp.focus({ last = true }))
    end
end, nil, "kb.win.cycle")

bind("ALT + SHIFT + TAB", function()
    if windows_here() > 1 then
        if in_monocle() then
            monocle_step(-1)
        else
            hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom" }))
            hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
        end
    else
        hl.dispatch(hl.dsp.focus({ last = true }))
    end
    hl.dispatch(hl.dsp.exec_cmd("qs ipc call layout undoSwitch"))
end, nil, "kb.win.cycleBack")

------------------------------------------------------------
-- Застосунки
------------------------------------------------------------
bind(mod .. " + RETURN",         hl.dsp.exec_cmd(terminal), nil, "kb.apps.terminal")
bind(mod .. " + SHIFT + RETURN", hl.dsp.exec_cmd(terminal .. " --class kitty-float"), nil, "kb.apps.terminalFloat")
bind(mod .. " + E",              hl.dsp.exec_cmd("nautilus --new-window"), nil, "kb.apps.files")
bind(mod .. " + V",              hl.dsp.exec_cmd("qs ipc call clipboard toggle"), nil, "kb.shell.clipboard")

------------------------------------------------------------
-- Вікна
------------------------------------------------------------
bind(mod .. " + Q",             hl.dsp.window.close(), nil, "kb.win.close")
bind(mod .. " + F",             hl.dsp.window.fullscreen({ action = "toggle" }), nil, "kb.win.fullscreen")
bind(mod .. " + M",             hl.dsp.window.fullscreen({ action = "toggle", mode = "maximized" }), nil, "kb.win.maximize")
bind(mod .. " + SHIFT + SPACE", hl.dsp.window.float({ action = "toggle" }), nil, "kb.win.float")
bind(mod .. " + C",             hl.dsp.window.center(), nil, "kb.win.center")
bind(mod .. " + J",             hl.dsp.layout("togglesplit"), nil, "kb.win.split")

-- Фокус і обмін місцями: стрілки
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    bind(mod .. " + " .. dir,         hl.dsp.focus({ direction = dir }), nil, "kb.win.focus")
    bind(mod .. " + SHIFT + " .. dir, hl.dsp.window.swap({ direction = dir }), nil, "kb.win.swap")
end

-- Перетягування і зміна розміру мишею
bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true }, "kb.win.drag")
bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true }, "kb.win.resize")

------------------------------------------------------------
-- Додаткові дії з вікнами (за мотивами Omarchy)
------------------------------------------------------------

-- Super + O: «відкріпити» вікно — плаваюче, 70% екрана, по центру, поверх усіх столів.
-- Повторне натискання повертає його назад у плитку.
bind(mod .. " + O", function()
    local w = hl.get_active_window()
    if not w then return end
    if w.pinned then
        hl.dispatch(hl.dsp.window.pin())
        hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
    else
        local m = hl.get_active_monitor()
        if not w.floating then
            hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
        end
        if m then
            local scale = m.scale or 1
            hl.dispatch(hl.dsp.window.resize({ x = math.floor(m.width / scale * 0.7), y = math.floor(m.height / scale * 0.7) }))
        end
        hl.dispatch(hl.dsp.window.center())
        hl.dispatch(hl.dsp.window.pin())
        hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
    end
end, nil, "kb.win.pop")

-- Super + Ctrl + F: «на весь екран» лише для застосунку — він ховає свої панелі,
-- а вікно лишається в плитці (зручно для браузера чи відео поруч з іншим вікном)
bind(mod .. " + CTRL + F", hl.dsp.exec_cmd([[
if [ "$(hyprctl activewindow -j | jq -r '.fullscreenClient // 0')" = 2 ]; then c=0; else c=2; fi
hyprctl dispatch "hl.dsp.window.fullscreen_state({ internal = 0, client = $c })"
]]), nil, "kb.win.tiledFullscreen")

-- Ctrl + Alt + Delete: закрити всі вікна і перейти на перший стіл.
-- Застосунки з незбереженими змінами самі спитають, що з ними робити.
bind("CTRL + ALT + DELETE", function()
    for _, w in ipairs(hl.get_windows()) do
        hl.dispatch(hl.dsp.window.close({ window = "address:" .. tostring(w.address) }))
    end
    hl.dispatch(hl.dsp.focus({ workspace = 1 }))
end, nil, "kb.win.closeAll")

-- Зміна розміру клавіатурою: Super + - / = (ширина), з Shift — висота.
-- З Alt — дрібним кроком, з Ctrl — великим.
for _, step in ipairs({ { "", 100 }, { "ALT + ", 25 }, { "CTRL + ", 300 } }) do
    local prefix, px = step[1], step[2]
    bind(mod .. " + " .. prefix .. "minus",         hl.dsp.window.resize({ x = -px, y = 0, relative = true }), { repeating = true }, prefix == "" and "kb.win.narrower" or nil)
    bind(mod .. " + " .. prefix .. "equal",         hl.dsp.window.resize({ x = px,  y = 0, relative = true }), { repeating = true }, prefix == "" and "kb.win.wider" or nil)
    bind(mod .. " + SHIFT + " .. prefix .. "minus", hl.dsp.window.resize({ x = 0, y = -px, relative = true }), { repeating = true }, prefix == "" and "kb.win.shorter" or nil)
    bind(mod .. " + SHIFT + " .. prefix .. "equal", hl.dsp.window.resize({ x = 0, y = px,  relative = true }), { repeating = true }, prefix == "" and "kb.win.taller" or nil)
end

-- Кілька моніторів: Super + Shift + Alt + стрілка переносить весь стіл,
-- Super + Shift + Ctrl + стрілка — лише вікно (і фокус іде за ним)
local arrows = { left = "l", right = "r", up = "u", down = "d" }
for key, dir in pairs(arrows) do
    bind(mod .. " + SHIFT + ALT + " .. key, function()
        local target = hl.get_monitor(dir)
        if target then hl.dispatch(hl.dsp.workspace.move({ monitor = target.name })) end
    end, nil, "kb.ws.toMonitor")
    bind(mod .. " + SHIFT + CTRL + " .. key, function()
        local target = hl.get_monitor(dir)
        if target then hl.dispatch(hl.dsp.window.move({ monitor = target.name })) end
    end, nil, "kb.win.toMonitor")
end

-- Super + Shift + Backspace: прибрати відступи між вікнами і повернути їх
local saved_gaps = nil
bind(mod .. " + SHIFT + BACKSPACE", function()
    if saved_gaps then
        hl.config({ general = { gaps_in = saved_gaps[1], gaps_out = saved_gaps[2] } })
        saved_gaps = nil
    else
        saved_gaps = { hl.get_config("general.gaps_in"), hl.get_config("general.gaps_out") }
        hl.config({ general = { gaps_in = 0, gaps_out = 0 } })
    end
end, nil, "kb.win.gaps")

-- Super + Print: піпетка — колір під курсором іде в буфер обміну
bind(mod .. " + Print", hl.dsp.exec_cmd("pkill hyprpicker || hyprpicker -a"), nil, "kb.sys.picker")

-- Super + Ctrl + Print: розпізнати текст з виділеної області (англійська й українська) і скопіювати
bind(mod .. " + CTRL + Print", hl.dsp.exec_cmd([[
command -v tesseract >/dev/null || { notify-send -a BlackVarmir "OCR" "Потрібен пакет tesseract"; exit 1; }
area="$(slurp 2>/dev/null)" || exit 0
text="$(grim -g "$area" - | tesseract stdin stdout --oem 1 --psm 6 -l eng+ukr --dpi 300 -c preserve_interword_spaces=1 2>/dev/null)"
if [ -n "$text" ]; then printf '%s' "$text" | wl-copy; notify-send -a BlackVarmir "Текст скопійовано" "$(printf '%s' "$text" | head -c 120)"
else notify-send -a BlackVarmir "OCR" "Текст не знайдено"; fi
]]), nil, "kb.sys.ocr")

------------------------------------------------------------
-- Робочі столи 1–10 (Super + 0 — десятий). Порожні створюються й зникають самі.
------------------------------------------------------------
for i = 1, 10 do
    local key = tostring(i % 10)
    bind(mod .. " + " .. key,           hl.dsp.focus({ workspace = i }), nil, "kb.ws.switch")
    bind(mod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = i }), nil, "kb.ws.move")
end

-- Тихо перенести вікно на стіл (лишаючись на поточному): Super + Shift + Alt + цифра.
-- У віртуальній машині mod = Alt, тож така комбінація там не потрібна.
if not in_vm then
    for i = 1, 10 do
        bind("SUPER + SHIFT + ALT + " .. tostring(i % 10), hl.dsp.window.move({ workspace = i, follow = false }), nil, "kb.ws.moveSilent")
    end
end

-- Наступний / попередній стіл і повернення на попередній відвіданий, як в Omarchy.
-- У віртуальній машині Alt + Tab зайнятий перемикачем вікон, тож там дужки.
if in_vm then
    bind("ALT + bracketright", hl.dsp.focus({ workspace = "m+1" }))
    bind("ALT + bracketleft",  hl.dsp.focus({ workspace = "m-1" }))
else
    bind("SUPER + TAB",          hl.dsp.focus({ workspace = "m+1" }), nil, "kb.ws.next")
    bind("SUPER + SHIFT + TAB",  hl.dsp.focus({ workspace = "m-1" }), nil, "kb.ws.prev")
    bind("SUPER + CTRL + TAB",   hl.dsp.focus({ workspace = "previous_per_monitor" }), nil, "kb.ws.previous")
end

bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Чернетка (прихований стіл): Super + S
bind(mod .. " + S",         hl.dsp.workspace.toggle_special("scratch"), nil, "kb.ws.scratch")
bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:scratch" }), nil, "kb.ws.toScratch")

------------------------------------------------------------
-- Система
------------------------------------------------------------
-- Напряму, а не через loginctl lock-session: той сигнал обробляє лише hypridle, і без нього блокування не спрацює
bind(mod .. " + L",           hl.dsp.exec_cmd("qs ipc call lock lock || pidof hyprlock || hyprlock"), nil, "kb.sys.lock")
bind(mod .. " + SHIFT + R",   hl.dsp.reload_config(), nil, "kb.sys.reload")
bind(mod .. " + SHIFT + E",   hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"), nil, "kb.sys.exit")

-- Знімки екрана: область → буфер обміну і ~/Pictures/Screenshots
-- Print — панель знімків і запису (область / вікно / екран); під час запису — зупинити.
-- Shift + Print — одразу весь екран з фокусом. Файли: ~/Pictures/Screenshots, ~/Videos/Recordings
bind("Print",         hl.dsp.exec_cmd("qs ipc call capture open"), nil, "kb.sys.capture")
bind("SHIFT + Print", hl.dsp.exec_cmd("qs ipc call capture screen"), nil, "kb.sys.captureScreen")

-- Мультимедійні клавіші ноутбука (працюють і на заблокованому екрані)
local media = { locked = true, repeating = true }
bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), media)
bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      media)
bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  media)
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  media)
-- З Alt — крок 1%; Shift + яскравість — одразу максимум чи мінімум
bind("ALT + XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 1%+"), media)
bind("ALT + XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-"),      media)
bind("ALT + XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -n2 set 1%+"),                     media)
bind("ALT + XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -n2 set 1%-"),                     media)
bind("SHIFT + XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 100%"), { locked = true })
bind("SHIFT + XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -n2 set 1%"), { locked = true })
-- Підсвітка клавіатури (на багатьох ноутбуках Fn-клавіша міняє її сама — індикатор покаже і це)
bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -d '*::kbd_backlight' set +1"),     media)
bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("brightnessctl -d '*::kbd_backlight' set 1-"),     media)
bind("XF86KbdLightOnOff",     hl.dsp.exec_cmd([[d='*::kbd_backlight'; if [ "$(brightnessctl -d "$d" get)" -gt 0 ]; then brightnessctl -d "$d" set 0; else brightnessctl -d "$d" set 100%; fi]]), { locked = true })
bind("XF86AudioPlay",         hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
bind("XF86AudioPause",        hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
bind("XF86AudioNext",         hl.dsp.exec_cmd("playerctl next"),       { locked = true })
bind("XF86AudioPrev",         hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
