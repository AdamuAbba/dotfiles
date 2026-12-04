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
