local cache = os.getenv("XDG_CACHE_HOME") or os.getenv("HOME") .. "/.cache"
local colors = {
    color5 = "rgba(107,122,134,1.0)",
    color8 = "rgba(110,106,90,1.0)",
}

-- Read pywal's current palette without executing the cache as Lua.
local palette = io.open(cache .. "/wal/colors-hyprland.conf", "r")
if palette then
    for line in palette:lines() do
        local name, color = line:match("^%s*%$(color[58])%s*=%s*(rgba%([%d.,]+%))%s*$")
        if name then
            colors[name] = color
        end
    end
    palette:close()
end

-- Identify the monitors by their EDID descriptions, independent of connector names.
hl.monitor({
    output = "desc:AOC 2250W FZUF8HA093370",
    mode = "1920x1080@60",
    position = "0x0",
    scale = 1,
})
hl.monitor({
    output = "desc:Samsung Electric Company LC24RG50 H4ZT100753",
    mode = "1920x1080@143.981",
    position = "1920x0",
    scale = 1,
})

hl.env("XCURSOR_THEME", "breeze_cursors")
hl.env("XCURSOR_SIZE", "24")

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,
        col = {
            active_border = colors.color5,
            inactive_border = colors.color8,
        },
        layout = "dwindle",
    },
    decoration = {
        rounding = 15,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        blur = {
            enabled = true,
            size = 8,
            passes = 4,
            new_optimizations = true,
            popups = false,
            ignore_opacity = true,
            xray = true,
        },
        shadow = {
            enabled = true,
            range = 4,
            render_power = 3,
            color = "rgba(1a1a1aee)",
        },
    },
    animations = { enabled = true },
    input = {
        kb_layout = "us,ru",
        kb_options = "grp:alt_shift_toggle",
        sensitivity = 0.0,
        accel_profile = "flat",
        touchpad = { natural_scroll = false },
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        focus_on_activate = true,
    },
})

-- Preserve the effective animation defaults from the working Hyprland session.
hl.curve("yarara-default", { type = "bezier", points = {{0, 0.75}, {0.15, 1}} })
hl.animation({ leaf = "global", enabled = true, speed = 8, bezier = "yarara-default" })
hl.animation({ leaf = "borderangle", enabled = false, speed = 1, bezier = "yarara-default" })
hl.animation({ leaf = "__internal_fadeCTM", enabled = true, speed = 5, bezier = "linear" })

for _, namespace in ipairs({"system-panel", "notifications", "rofi", "waybar"}) do
    hl.layer_rule({
        match = { namespace = namespace },
        blur = true,
        ignore_alpha = 0,
        no_anim = namespace ~= "notifications" or nil,
    })
end

hl.window_rule({
    match = { class = [[^(org\.gnome\.Nautilus|Nautilus)$]] },
    float = true,
    size = {"monitor_w * 0.60", "monitor_h * 0.70"},
    center = true,
})

local dsp = hl.dsp
local function bind(keys, dispatcher, options)
    hl.bind("SUPER + " .. keys, dispatcher, options)
end

local function launch(keys, command)
    bind(keys, dsp.exec_cmd(command))
end

launch("Q", "kitty")
launch("SPACE", "rofi -show drun")
launch("E", "nautilus")
launch("Z", "zeditor")
launch("X", "firefox")
launch("T", "Throne")
launch("G", "Telegram")
launch("SHIFT + V", "rofi-clipboard")
launch("SHIFT + RETURN", "rofi-power-menu")
launch("B", "pkill -SIGUSR1 waybar")
launch("SHIFT + B", "systemctl --user restart waybar.service")
launch("SHIFT + S", "grimblast copy area")
launch("L", "hyprlock")
launch("M", "systemctl poweroff")

bind("C", dsp.window.close())
bind("F", dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
bind("V", dsp.window.float({ action = "toggle" }))

for _, arrow in ipairs({
    { key = "left", x = -40, y = 0 },
    { key = "right", x = 40, y = 0 },
    { key = "up", x = 0, y = -40 },
    { key = "down", x = 0, y = 40 },
}) do
    bind(arrow.key, dsp.focus({ direction = arrow.key }))
    bind("SHIFT + " .. arrow.key, dsp.window.move({ direction = arrow.key }))
    bind("CTRL + " .. arrow.key, dsp.window.resize({
        x = arrow.x, y = arrow.y, relative = true,
    }), { repeating = true })
end

for workspace = 1, 9 do
    bind(workspace, dsp.focus({ workspace = workspace }))
    bind("SHIFT + " .. workspace, dsp.window.move({ workspace = workspace, follow = true }))
end

bind("mouse:272", dsp.window.drag(), { mouse = true })
bind("mouse:273", dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioRaiseVolume", dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMute", dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true })
hl.bind("XF86AudioMicMute", dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true })
