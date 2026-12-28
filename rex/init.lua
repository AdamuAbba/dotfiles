-- Rex config. Key bindings live in keys.lua, my plugins in plugins/custom/.
-- Appearance (font, theme, padding) lives in the app's Settings, not here.
-- Reload with `rex config reload`.

require("keys")
require("ask")
require("custom")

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

-- terminal-browser (0.19 and later) reports `open --restore=<id>` to reopen its tabs after a
-- server restart. Its ids hold letters, digits, "-" and "_", such as 93UeFGsheF-E1UAp.
rex.set("resume.trust.terminal-browser", {
  command = { "/opt/homebrew/bin/terminal-browser", "open", rex.match.name({ prefix = "--restore=" }) },
})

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
-- open: idle classic simulator extensions:fd19da63781f056d
-- <<< leaf <<<

-- Plugins installed with rexpkg: https://github.com/bedirhangull/rexpkg
require("rexpkg")
