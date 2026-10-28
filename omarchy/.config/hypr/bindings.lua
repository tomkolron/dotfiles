-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")
-- Free up the keys Omarchy already uses before rebinding them
for _, key in ipairs({
  "SUPER + H", "SUPER + J", "SUPER + K", "SUPER + L",
  "SUPER + ALT + H", "SUPER + ALT + J", "SUPER + ALT + K", "SUPER + ALT + L",
  "SUPER + SHIFT + H", "SUPER + SHIFT + J", "SUPER + SHIFT + K", "SUPER + SHIFT + L",
}) do
  hl.unbind(key)
end


-- Move focus (vim keys)
o.bind("SUPER + H", "Move focus left",  hl.dsp.focus({ direction = "left" }))
o.bind("SUPER + L", "Move focus right", hl.dsp.focus({ direction = "right" }))
o.bind("SUPER + K", "Move focus up",    hl.dsp.focus({ direction = "up" }))
o.bind("SUPER + J", "Move focus down",  hl.dsp.focus({ direction = "down" }))

-- Move window into group
o.bind("SUPER + ALT + H", "Move window to group on left",   hl.dsp.window.move({ into_group = "l" }))
o.bind("SUPER + ALT + L", "Move window to group on right",  hl.dsp.window.move({ into_group = "r" }))
o.bind("SUPER + ALT + K", "Move window to group on top",    hl.dsp.window.move({ into_group = "u" }))
o.bind("SUPER + ALT + J", "Move window to group on bottom", hl.dsp.window.move({ into_group = "d" }))

-- Swap windows
o.bind("SUPER + SHIFT + H", "Swap window to the left",  hl.dsp.window.swap({ direction = "left" }))
o.bind("SUPER + SHIFT + L", "Swap window to the right", hl.dsp.window.swap({ direction = "right" }))
o.bind("SUPER + SHIFT + K", "Swap window up",           hl.dsp.window.swap({ direction = "up" }))
o.bind("SUPER + SHIFT + J", "Swap window down",         hl.dsp.window.swap({ direction = "down" }))

-- Lights out: RGB + screen off until input, background work keeps running (replaces lock)
hl.unbind("SUPER + CTRL + L")
o.bind("SUPER + CTRL + L", "Lights out", "~/.local/bin/lights-out")

-- Terminal always opens in a fresh tmux session (was: plain terminal)
hl.unbind("SUPER + RETURN")
o.bind("SUPER + RETURN", "Terminal (tmux)", "omarchy-launch-terminal tmux -u new-session")
