-- exec-once = systemctl --user start hyperpolkitagent
--
-- ## desktop
-- exec-once = waybar
-- exec-once = hyprpaper
-- exec-once = hyprlidle
--
-- # configure cliphist
-- exec-once = wl-paste --type text --watch cliphist store
-- exec-once = wl-paste --type image --watch cliphist store

hl.on("hyprland.start", function()
  hl.exec_cmd("waybar")
  hl.exec_cmd("hyprpaper")
  hl.exec_cmd("hypridle")
  hl.exec_cmd("wl-paste --type text --watch cliphist store")
  hl.exec_cmd("wl-paste --type image --watch cliphist store")
  hl.exec_cmd("fcitx5")
  -- KEYRING comes from ~/.config/uwsm/env, written by hyprbuntu-me.sh.
  if os.getenv("KEYRING") == "gnome" then
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets,pkcs11")
  else
    hl.exec_cmd("/usr/lib/pam_kwallet_init")
  end
  hl.exec_cmd("flatpak run com.nextcloud.desktopclient.nextcloud --background")
end)
