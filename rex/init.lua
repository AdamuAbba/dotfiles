-- Rex config, mirroring ghostty/config keybinds.
-- Appearance (font, theme, padding) lives in the app's Settings, not here.
-- Reload with `rex config reload`.

require("keys")

-- Reopen Neovim after a server restart, with at most one file or folder. -c is how
-- view-diff opens codediff. Unsaved edits are lost: swapfile is off.
local nvim_flags = { ["-c"] = { "keep", values = 1 } }
for name, command in pairs({
  nvim = { "nvim" },
  ["nvim-path"] = { "nvim", rex.match.any },
}) do
  rex.set("resume.trust." .. name, {
    command = command,
    flags = nvim_flags,
    dir = "~/Documents",
    detect = true,
  })
end

-- >>> leaf >>>
-- Managed by `leaf rex install`; `leaf rex uninstall` removes it.
-- plugin: f49552ee7f638a32
-- Loaded only when the plugin is there, so a new Mac without leaf still loads this file.
local leaf_plugin = "/Users/abba/.config/rex/plugins/leaf/init.lua"
local leaf_file = io.open(leaf_plugin, "r")
if leaf_file then
  leaf_file:close()
  dofile(leaf_plugin).setup({ bin = { "/opt/homebrew/bin/leaf" } })
end
-- open: idle classic simulator
-- <<< leaf <<<
