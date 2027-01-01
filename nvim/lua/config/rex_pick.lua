-- Lists shown in Rex's command palette, through the script gbd and ccrm use.
-- Also sends Neovim's own choice menus (vim.ui.select) there.
local M = {}

local script = vim.fn.expand("~/.config/scripts/utils/rex-pick.sh")
-- the most items rex.ui.pick takes
local max_items = 2000

-- Show prompt, the table rex.ui.pick takes, without blocking Neovim. Calls
-- on_answer with the picked id, or nil when the picker is closed. Calls
-- on_unavailable when Rex can't show the list: too long, or outside Rex.
function M.pick(prompt, on_answer, on_unavailable)
  if not vim.env.REX_BLOCK or #prompt.items > max_items then
    on_unavailable()
    return
  end

  vim.system(
    { script, vim.json.encode(prompt) },
    { text = true },
    vim.schedule_wrap(function(result)
      if result.code == 0 then
        on_answer((result.stdout:gsub("\n$", "")))
      elseif result.code == 1 then
        on_answer(nil)
      else
        on_unavailable()
      end
    end)
  )
end

-- Rex has 16 icons of its own and no file type ones, so use the closest.
local icons_by_name = {
  ["Brewfile"] = "package",
  ["Cargo.toml"] = "package",
  ["Gemfile"] = "package",
  ["go.mod"] = "package",
  ["package.json"] = "package",
}
local icons_by_extension = {}
for icon, extensions in pairs({
  code = "c cpp css go h hpp html java js jsx kt lua nix py rb rs swift ts tsx vim",
  database = "db sql sqlite",
  gear = "conf ini json jsonc plist toml yaml yml",
  package = "lock",
  terminal = "bash sh zsh",
}) do
  for extension in vim.gsplit(extensions, " ") do
    icons_by_extension[extension] = icon
  end
end

function M.file_icon(path)
  return icons_by_name[vim.fs.basename(path)] or icons_by_extension[path:match("%.(%w+)$")] or "document"
end

local builtin_select = vim.ui.select

---@diagnostic disable-next-line: duplicate-set-field
vim.ui.select = function(items, opts, on_choice)
  opts = opts or {}
  local format_item = opts.format_item or tostring

  local rows = {}
  for i, item in ipairs(items) do
    rows[i] = { id = tostring(i), title = (format_item(item):gsub("%s+", " ")) }
  end

  M.pick({ title = opts.prompt or "Select one of:", items = rows }, function(id)
    local index = tonumber(id)
    if index then
      on_choice(items[index], index)
    else
      on_choice(nil, nil)
    end
  end, function()
    builtin_select(items, opts, on_choice)
  end)
end

return M
