--============================================= TODO Picker =============================================
vim.keymap.set("n", "<leader>st", function()
  local cmd = [[rg --vimgrep --hidden --glob '!.git' '\bTODO:' .]]
  local lines = vim.fn.systemlist(cmd)
  local exit_code = vim.v.shell_error

  if exit_code > 1 then
    vim.notify(table.concat(lines, "\n"), vim.log.levels.ERROR)
    return
  end

  vim.fn.setqflist({}, "r", {
    title = "TODO matches",
    lines = lines,
    efm = "%f:%l:%c:%m",
  })

  if #lines == 0 then
    vim.notify("No TODO matches", vim.log.levels.INFO)
    vim.cmd("cclose")
    return
  end

  vim.cmd("copen 16")
end, { desc = "Search TODOs" })

--============================================= Word Grep =============================================
local function grep_to_qflist(pattern, whole_word)
  if pattern == "" then
    vim.notify("No word under cursor", vim.log.levels.WARN)
    return
  end

  local cmd = { "rg", "--vimgrep", "--hidden", "--glob", "!.git", "--fixed-strings" }
  if whole_word then
    table.insert(cmd, "--word-regexp")
  end
  table.insert(cmd, "--")
  table.insert(cmd, pattern)

  local result = vim.system(cmd, { text = true, cwd = vim.uv.cwd() }):wait()

  if result.code > 1 then
    vim.notify(result.stderr, vim.log.levels.ERROR)
    return
  end

  local lines = vim.split(result.stdout or "", "\n", { trimempty = true })

  vim.fn.setqflist({}, "r", {
    title = "Grep: " .. pattern,
    lines = lines,
    efm = "%f:%l:%c:%m",
  })

  if #lines == 0 then
    vim.notify("No matches for " .. pattern, vim.log.levels.INFO)
    vim.cmd("cclose")
    return
  end

  vim.cmd("copen 16")
end

vim.keymap.set("n", "<leader>sw", function()
  grep_to_qflist(vim.fn.expand("<cword>"), true)
end, { desc = "Grep word under cursor" })

vim.keymap.set("x", "<leader>sw", function()
  local region = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  grep_to_qflist(region[1] or "", false)
end, { desc = "Grep selection" })

--============================================= File Picker =============================================
local rex_pick = require("config.rex_pick")

-- type a command and leave it open for its argument
local function start_cmdline(command)
  vim.api.nvim_feedkeys(":" .. command .. " ", "n", false)
end

local filescache = {}
local cache_cwd = nil

local function get_files()
  local cwd = vim.uv.cwd()

  if cache_cwd == cwd and not vim.tbl_isempty(filescache) then
    return filescache
  end

  local result = vim
    .system({
      "rg",
      "--files",
      "--hidden",
      "--glob",
      "!.git",
      "--no-config",
    }, {
      text = true,
      cwd = cwd,
    })
    :wait()

  if result.code ~= 0 then
    filescache = {}
    cache_cwd = cwd
    return filescache
  end

  filescache = vim.split(result.stdout, "\n", { trimempty = true })
  cache_cwd = cwd
  return filescache
end

-- called by name through v:lua
_G.__cmdline_fuzzy_find = function(arg)
  if arg:match("^%s*$") then
    return {}
  end

  local files = get_files()
  return vim.fn.matchfuzzy(files, arg)
end

vim.opt.findfunc = "v:lua.__cmdline_fuzzy_find"

vim.api.nvim_create_autocmd("CmdlineEnter", {
  callback = function()
    if vim.fn.getcmdtype() == ":" then
      filescache = {}
      cache_cwd = nil
    end
  end,
})

vim.keymap.set("n", "<leader>ff", function()
  filescache = {}
  local cwd = vim.uv.cwd()

  local items = {}
  for i, file in ipairs(get_files()) do
    items[i] = { id = file, icon = rex_pick.file_icon(file) }
  end

  rex_pick.pick({ title = "Files", items = items }, function(file)
    if file then
      vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(cwd, file)))
    end
  end, function()
    start_cmdline("find")
  end)
end, { desc = "Pick File" })

--============================================= Buffer Picker =============================================
vim.keymap.set("n", "<leader>fb", function()
  local current = vim.api.nvim_get_current_buf()
  local buffers = vim.fn.getbufinfo({ buflisted = 1 })

  -- last used first, with the current one at the end, so Return goes back
  table.sort(buffers, function(a, b)
    if (a.bufnr == current) ~= (b.bufnr == current) then
      return b.bufnr == current
    end
    if a.lastused ~= b.lastused then
      return a.lastused > b.lastused
    end
    return a.bufnr < b.bufnr
  end)

  local items = {}
  for i, buffer in ipairs(buffers) do
    local name = vim.fn.fnamemodify(buffer.name, ":~:.")
    items[i] = {
      id = tostring(buffer.bufnr),
      title = name ~= "" and name or "[No Name]",
      icon = rex_pick.file_icon(name),
      detail = buffer.changed == 1 and "unsaved" or buffer.bufnr == current and "current" or nil,
    }
  end

  rex_pick.pick({ title = "Buffers", items = items }, function(id)
    if id then
      vim.cmd.buffer(id)
    end
  end, function()
    start_cmdline("buffer")
  end)
end, { desc = "Pick Buffer" })

--============================================= Help File Picker =============================================
vim.keymap.set("n", "<leader>sh", ":help ", { desc = "Help File" })

vim.api.nvim_create_autocmd("CmdwinEnter", {
  callback = function()
    vim.keymap.set("n", "q", "<Cmd>close<CR>", { buffer = true, silent = true, nowait = true })
  end,
})

--============================================= History Picker =============================================
vim.keymap.set("n", "<leader>sc", "q:", { desc = "Command History" })
vim.keymap.set("n", "<leader>s/", "q/", { desc = "Search History" })
