-- Правила для окремих застосунків: Steam та ігри, JetBrains, Telegram, «картинка в картинці».
-- Більшість узято з Omarchy (default/hypr/apps/*.lua) і перекладено на hl.window_rule.
-- https://wiki.hypr.land/configuring/core/rules/

------------------------------------------------------------
-- Steam
------------------------------------------------------------

-- Другорядні вікна Steam (друзі, налаштування, діалоги) плавають, а головне
-- вікно стоїть плиткою, щоб не перекривати гру.
hl.window_rule({ name = "steam-float", match = { class = "^steam$" }, float = true })
hl.window_rule({ name = "steam-main", match = { class = "^steam$", title = "^Steam$" }, tile = true })
hl.window_rule({ name = "steam-friends", match = { class = "^steam$", title = "Friends List" }, size = { 460, 800 } })

------------------------------------------------------------
-- Ігри
------------------------------------------------------------

-- Ігри через Proton мають клас steam_app_<appid>. Вони плавають, а не стають
-- плиткою поруч з іншими вікнами: інакше гра, що на мить вийшла з повного
-- екрана (наприклад, при перемиканні столу), стискається до половини екрана
-- і так і лишається меншою після повернення.
hl.window_rule({ name = "proton-game", match = { class = "^steam_app_\\d+$" }, float = true, tag = "+game" })

-- Порожнє безіменне вікно 160×20, яке Ubisoft Connect та інші лаунчери
-- створюють поверх гри, не повинне забирати фокус, інакше гра не отримує
-- натискань клавіш.
hl.window_rule({
    name     = "proton-stub-no-focus",
    match    = { class = "^steam_app_\\d+$", title = "^$", float = true },
    no_focus = true,
})

hl.window_rule({ name = "game-content-type", match = { content = "game" }, tag = "+game" })
hl.window_rule({ name = "retroarch", match = { class = "^com\\.libretro\\.RetroArch$" }, fullscreen = true, tag = "+game" })
hl.window_rule({ name = "minecraft", match = { class = "^(com\\.mojang\\.minecraft|Minecraft\\*? \\d.*)$" }, tag = "+game" })

local function has_tag(window, name)
    for _, tag in ipairs(window.tags or {}) do
        if tag == name or tag == name .. "*" then
            return true
        end
    end
    return false
end

-- Рідні Linux-ігри зі Steam мають власний клас, але Steam передає кожній грі
-- (і ніколи самому клієнту) змінну SteamGameId. За нею такі вікна позначаються
-- як ігри й одразу відкриваються на весь екран.
local function steam_game_id(pid)
    local file = pid and pid > 0 and io.open("/proc/" .. tostring(pid) .. "/environ", "rb")
    if not file then
        return nil
    end
    local env = "\0" .. (file:read("*a") or "")
    file:close()
    local id = env:match("%zSteamGameId=(%d+)%z")
    return id ~= "0" and id or nil
end

local function is_browser_or_terminal(class)
    return class:match("^kitty") or class:match("[cC]hrom") or class:match("[fF]irefox")
end

hl.on("window.open", function(window)
    local class = window.class or ""
    if class == "steam" or class:match("^steam_app_") or is_browser_or_terminal(class) then
        return
    end
    -- Діалоги, що відкрилися плаваючими, не чіпаємо
    if window.floating or not steam_game_id(window.pid) then
        return
    end
    hl.dispatch(hl.dsp.window.tag({ tag = "+game", window = window }))
    if (window.fullscreen or 0) == 0 then
        hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = window }))
    end
end)

-- Коли тримаєш клавіші руху, тачпад вимикається «на час набору тексту», і в грі
-- ним не можна повернути камеру. Поки фокус у грі, вимикаємо цю опцію, а потім
-- повертаємо значення з конфігу.
local typing_setting = nil

local function follow_focus(window)
    local in_game = window ~= nil and has_tag(window, "game")
    if in_game and typing_setting == nil then
        typing_setting = hl.get_config("input.touchpad.disable_while_typing")
        if typing_setting then
            hl.config({ input = { touchpad = { disable_while_typing = false } } })
        end
    elseif not in_game and typing_setting ~= nil then
        if typing_setting then
            hl.config({ input = { touchpad = { disable_while_typing = true } } })
        end
        typing_setting = nil
    end
end

hl.on("window.active", follow_focus)
hl.on("config.reloaded", function()
    typing_setting = nil
    follow_focus(hl.get_active_window())
end)

------------------------------------------------------------
-- Інші застосунки
------------------------------------------------------------

-- JetBrains: фокус за мишею збиває підказки й випадні списки IDE
hl.window_rule({ name = "jetbrains-no-follow-mouse", match = { class = "^jetbrains-.*$" }, no_follow_mouse = true })

-- Telegram не забирає фокус при новому повідомленні
hl.window_rule({ name = "telegram-no-steal", match = { class = "^org\\.telegram\\.desktop$" }, focus_on_activate = false })

-- «Картинка в картинці» з браузера: маленьке закріплене вікно в правому верхньому куті
hl.window_rule({
    name              = "picture-in-picture",
    match             = { title = "^(Picture.?in.?[Pp]icture)$" },
    float             = true,
    pin               = true,
    size              = { 600, 338 },
    keep_aspect_ratio = true,
    border_size       = 0,
    move              = { "(monitor_w-window_w-40)", "(monitor_h*0.06)" },
})

-- Плашку браузера «… is sharing your screen» ховаємо на прихований стіл
hl.window_rule({ name = "hide-sharing-indicator", match = { title = ".*is sharing.*" }, workspace = "special silent" })
