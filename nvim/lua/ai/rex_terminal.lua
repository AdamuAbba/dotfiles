-- A claudecode.nvim terminal provider that runs Claude in a Rex pane to the right of Neovim.
local M = {}

local block -- the pane's block ID, once opened
local width = 40 -- percent

local function rex(...)
  local result = vim.system({ "rex", ... }, { text = true }):wait(5000)
  return result.code == 0, vim.trim(result.stdout or ""), vim.trim(result.stderr or "")
end

local function is_open()
  if block and not rex("block", "inspect", block) then
    block = nil
  end
  return block ~= nil
end

function M.setup(config)
  width = math.floor((config.split_width_percentage or 0.40) * 100)
end

function M.is_available()
  return vim.env.REX_BLOCK ~= nil and vim.fn.executable("rex") == 1
end

-- The pane outlives Neovim and closes by itself when Claude exits
function M.open(cmd, env, config, focus)
  if is_open() then
    if focus ~= false then
      rex("block", "focus", block)
    end
    return
  end

  -- --interactive reads ~/.zshrc, so Claude gets the environment a typed `claude` has
  local args = { "run", "-b", vim.env.REX_BLOCK, "--split", "right", "--ratio", tostring(width), "--interactive" }
  vim.list_extend(args, { "--focus=" .. tostring(focus ~= false), "-c", config and config.cwd or vim.fn.getcwd() })
  vim.list_extend(args, { "--", "env" })
  for key, value in pairs(env or {}) do
    table.insert(args, key .. "=" .. value)
  end
  vim.list_extend(args, require("claudecode.utils").parse_command(cmd))

  local ok, out, err = rex(unpack(args))
  if ok then
    block = out:match("block:%S+")
  else
    vim.notify("Rex couldn't open a pane for Claude: " .. err, vim.log.levels.ERROR)
  end
end

function M.close()
  if is_open() then
    rex("block", "close", block)
    block = nil
  end
end

-- Neovim can't hide a Rex pane, so toggling opens it, or focuses it when it is already open
function M.simple_toggle(cmd, env, config)
  M.open(cmd, env, config, true)
end

M.focus_toggle = M.simple_toggle

-- Claude isn't in a Neovim buffer
function M.get_active_bufnr()
  return nil
end

return M
