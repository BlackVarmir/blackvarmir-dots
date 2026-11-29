-- Розкладка стола і групи вікон (вкладки), за мотивами Omarchy (omarchy.org).
--
-- Розкладка стола: Super + Alt + L (далі) і Super + Alt + Shift + L (назад) обходять
--   мозаїка (dwindle) → прокручування (scrolling) → по одному (monocle).
-- Вибір кожного стола запам'ятовується в ~/.local/state/blackvarmir/workspace-layouts
-- (поза репозиторієм) і відновлюється після перезапуску Hyprland або hyprctl reload.
-- Super + L тут не використовується: він блокує екран (див. binds.lua).
--
-- Групи вікон: кілька вікон в одному місці з вкладками.
--   Super + G           згорнути вікно в групу / розгрупувати
--   Super + Ctrl + ← →  попередня / наступна вкладка
--   Super + Alt + Tab   наступна вкладка (з Shift — попередня)
--   Super + Alt + 1…5   вкладка за номером
--   Super + Alt + ← → ↑ ↓  втягнути вікно в сусідню групу
--   Super + Alt + G     витягти вікно з групи
-- У віртуальній машині mod = Alt, а комбінації з Super + Alt там недоступні:
-- діють лише Alt + G і Alt + Ctrl + ← →.

local in_vm = require("modules/vm")
local mod   = in_vm and "ALT" or "SUPER"

local function bind(keys, action, flags)
    hl.bind(keys, action, flags)
end

------------------------------------------------------------
-- Розкладка стола
------------------------------------------------------------
local order = { "dwindle", "scrolling", "monocle" }
local names = { dwindle = "мозаїка", scrolling = "прокручування", monocle = "по одному" }

local state_dir  = (os.getenv("HOME") or "") .. "/.local/state/blackvarmir"
local state_file = state_dir .. "/workspace-layouts"

-- Вибрані розкладки: номер стола → назва. Мозаїка (типова) тут не зберігається.
local modes = {}

local function is_known(mode)
    for _, m in ipairs(order) do
        if m == mode then return true end
    end
    return false
end

local function apply(id, mode)
    hl.workspace_rule({ workspace = tostring(id), layout = mode })
end

local function save()
    local f = io.open(state_file, "w")
    if not f then return end
    for id, mode in pairs(modes) do
        f:write(id, " ", mode, "\n")
    end
    f:close()
end

-- Відновити збережене
local f = io.open(state_file, "r")
if f then
    for line in f:lines() do
        local id, mode = line:match("^(%d+)%s+(%a+)$")
        if id and is_known(mode) then
            modes[tonumber(id)] = mode
            apply(id, mode)
        end
    end
    f:close()
end
hl.exec_cmd("mkdir -p '" .. state_dir .. "'")

local function cycle(step)
    local ws = hl.get_active_workspace()
    -- Спеціальні столи (чернетка) мають від'ємний номер: їм розкладку не міняємо
    if not ws or ws.id <= 0 then return end

    local index = 1
    for i, m in ipairs(order) do
        if m == (modes[ws.id] or "dwindle") then index = i end
    end
    local mode = order[(index - 1 + step) % #order + 1]

    modes[ws.id] = mode ~= "dwindle" and mode or nil
    apply(ws.id, mode)
    save()
    hl.exec_cmd("notify-send -t 1500 -a BlackVarmir 'Стіл " .. ws.id .. ": " .. names[mode] .. "'")
end

if not in_vm then
    bind("SUPER + ALT + L",          function() cycle(1) end)
    bind("SUPER + ALT + SHIFT + L",  function() cycle(-1) end)
end

------------------------------------------------------------
-- Групи вікон
------------------------------------------------------------
hl.config({
    group = {
        auto_group = false, -- групи створюємо самі, а не кожне нове вікно
        col = {
            border_active   = { colors = { "rgba(10b981ff)", "rgba(22d3eeff)" }, angle = 45 },
            border_inactive = "rgba(ffffff14)",
        },
        groupbar = {
            font_size           = 12,
            height              = 22,
            indicator_height    = 0,
            gradients           = true,
            rounding            = 8,
            text_color          = "rgb(f4f4f5)",
            text_color_inactive = "rgb(a1a1aa)",
            col = {
                active   = "rgba(10b98155)",
                inactive = "rgba(ffffff0d)",
            },
        },
    },
})

bind(mod .. " + G",             hl.dsp.group.toggle())
bind(mod .. " + CTRL + LEFT",   hl.dsp.group.prev())
bind(mod .. " + CTRL + RIGHT",  hl.dsp.group.next())

if not in_vm then
    bind("SUPER + ALT + TAB",         hl.dsp.group.next())
    bind("SUPER + ALT + SHIFT + TAB", hl.dsp.group.prev())
    bind("SUPER + ALT + G",           hl.dsp.window.move({ out_of_group = true }))

    bind("SUPER + ALT + LEFT",  hl.dsp.window.move({ into_group = "l" }))
    bind("SUPER + ALT + RIGHT", hl.dsp.window.move({ into_group = "r" }))
    bind("SUPER + ALT + UP",    hl.dsp.window.move({ into_group = "u" }))
    bind("SUPER + ALT + DOWN",  hl.dsp.window.move({ into_group = "d" }))

    bind("SUPER + ALT + mouse_down", hl.dsp.group.next())
    bind("SUPER + ALT + mouse_up",   hl.dsp.group.prev())

    for i = 1, 5 do
        bind("SUPER + ALT + " .. tostring(i), hl.dsp.group.active({ index = i }))
    end
end
