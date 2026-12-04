vim.pack.add({ "https://github.com/coder/claudecode.nvim" })

local rex_terminal = require("ai.rex_terminal")

require("claudecode").setup({
  focus_after_send = true,
  terminal = {
    -- in Rex, Claude runs in a pane beside Neovim; elsewhere, in a Neovim terminal
    provider = rex_terminal.is_available() and rex_terminal or "native",
    split_side = "right",
    split_width_percentage = 0.40,
    auto_close = true,
  },
  diff_opts = {
    layout = "unified",
    vertical_split = false,
    open_in_new_tab = false,
    open_in_current_tab = true,
    keep_terminal_focus = true,
  },
})

local map = vim.keymap.set
require("which-key").add({ { "<leader>a", group = "AI/Claude Code" } })
map("n", "<leader>ac", "<cmd>ClaudeCode<cr>", { desc = "Toggle Claude" })
map("n", "<leader>af", "<cmd>ClaudeCodeFocus<cr>", { desc = "Focus Claude" })
map("n", "<leader>ar", "<cmd>ClaudeCode --resume<cr>", { desc = "Resume Claude" })
map("n", "<leader>aC", "<cmd>ClaudeCode --continue<cr>", { desc = "Continue Claude" })
map("n", "<leader>am", "<cmd>ClaudeCodeSelectModel<cr>", { desc = "Select Claude model" })
map("n", "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>", { desc = "Add current buffer" })
map("v", "<leader>as", "<cmd>ClaudeCodeSend<cr>", { desc = "Send to Claude" })
map("n", "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>", { desc = "Accept diff" })
map("n", "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>", { desc = "Deny diff" })

-- in file explorers, <leader>as adds the file under the cursor
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("claudecode_tree_add", { clear = true }),
  pattern = { "oil", "netrw" },
  callback = function(ev)
    map("n", "<leader>as", "<cmd>ClaudeCodeTreeAdd<cr>", { buffer = ev.buf, desc = "Add file" })
  end,
})
