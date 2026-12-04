-- ctrl+hjkl move between Neovim splits, and past the edge into the neighbouring Rex pane.
-- rex/keys.lua loads this plugin's Rex half from the copy vim.pack installs. Only focus
-- is mapped: its own move, resize and close keys stay off.
vim.pack.add({ "https://github.com/pankrashin/vim-rex-navigator" })
local navigator = require("vim-rex-navigator")
navigator.setup({ focus = false, move = false, resize = false, close = false })

vim.keymap.set("n", "<C-h>", function()
  navigator.focus("left")
end, { desc = "Go to left window or pane" })
vim.keymap.set("n", "<C-j>", function()
  navigator.focus("down")
end, { desc = "Go to lower window or pane" })
vim.keymap.set("n", "<C-k>", function()
  navigator.focus("up")
end, { desc = "Go to upper window or pane" })
vim.keymap.set("n", "<C-l>", function()
  navigator.focus("right")
end, { desc = "Go to right window or pane" })
