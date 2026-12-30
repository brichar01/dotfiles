-- $mainMod = SUPER # Sets "Windows" key as main modifier
--
-- ## basic launch/lock/kill
-- bind = $mainMod, E, exec, $fileManager
-- bind = $mainMod, T, exec, $terminal
-- bind = $mainMod, L, exec, hyprlock --grace 20
-- bind = $mainMod, Q, killactive,
-- bind = $mainMod, M, exec, command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit
local mainMod = "SUPER"
-- ROFI
hl.bind(
  mainMod .. " + D",
  hl.dsp.exec_cmd('rofi -show combi -combi-modi "drun,run,window" -modi "combi,ssh,drun,run,window"')
)
hl.bind(
  mainMod .. " + V",
  hl.dsp.exec_cmd("cliphist list | rofi -dmenu -display-columns 2 | cliphist decode | wl-copy")
)
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("rofi -show calc -modi calc -no-show-match -no-sort"))
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd('grim -g "$(slurp)" - | swappy -f -'))
hl.bind(mainMod .. " + Y", hl.dsp.exec_cmd("hyprpicker -a"))

-- Windows start and stop
-- FILE_MANAGER is set per machine in ~/.zshrc, which only an interactive zsh reads.
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("zsh -ic 'exec ${FILE_MANAGER:-dolphin}'"))
-- TERMINAL is set per machine in ~/.config/uwsm/env.
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("${TERMINAL:-kitty}"))
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock --grace 20"))
hl.bind(
  mainMod .. "+ SHIFT + F1",
  hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'")
)
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + X", function() hl.plugin.closebuttons.toggle() end)

-- Move and modify window
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Navigation
-- Focus switch
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Focus next/last workspace
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.focus({ workspace = "r-1" }))

-- Move to next/previous workspace on screen
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.move({ workspace = "r-1" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ workspace = "r+1" }))

-- Move to next/previous visible workspace
hl.bind(mainMod .. " + CTRL + left", hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(mainMod .. " + CTRL + right", hl.dsp.window.move({ workspace = "e+1" }))

-- Swap the focused screen's workspace with the screen to its right, wrapping at the end.
hl.bind(mainMod .. " + F", require("lua.monitors").swap_workspace_right)

-- Mouse version
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Laptop stuff
hl.bind(
  "XF86AudioRaiseVolume",
  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
  { locked = true, repeating = true }
)
hl.bind(
  "XF86AudioLowerVolume",
  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
  { locked = true, repeating = true }
)
hl.bind(
  "XF86AudioMute",
  hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
  { locked = true, repeating = true }
)
hl.bind(
  "XF86AudioMicMute",
  hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
  { locked = true, repeating = true }
)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
