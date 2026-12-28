-- tab_picker lists the tabs in this session in the command palette to search and
-- switch; esc closes it. A tab shows its own name if it was renamed, otherwise the
-- title of its focused pane, with an icon for the program running there. Its
-- key is in the plugins group, since ctrl+g b took over the short one.
local check = require("helpers").check
local terminal = "com.superlogical.terminal"

-- rex.ui.pick takes only its own icon names, so map programs to the closest one
local program_icons = {
  claude = "code",
  codex = "code",
  opencode = "code",
  ["terminal-browser"] = "globe",
  nvim = "document",
  vim = "document",
  hx = "document",
  git = "branch",
  lazygit = "branch",
  delta = "branch",
  node = "server",
  npm = "server",
  pnpm = "server",
  bun = "server",
  python3 = "server",
  ruby = "server",
  cargo = "package",
  make = "package",
  just = "package",
}

-- Calls a terminal method on a block, or returns nil for a block that isn't a terminal
local function terminal_call(block, method)
  local ok, result = pcall(rex.block.call, terminal, method, { block_id = block })
  if ok then
    return result
  end
end

rex.action({
  name = "tab_picker",
  title = "Pick a Tab",
  run = function()
    local view = check(rex.session.view({}))
    local items = {}
    for number, window in ipairs(view.windows) do
      local block = window.focused_block_id
      local process = terminal_call(block, "process")
      local program = process and process.foreground and process.foreground.name or ""
      local pwd = (terminal_call(block, "pwd") or {}).pwd or ""
      local dir = pwd:match("([^/]+)/?$") or pwd
      local title = window.label
      if title:match("^Window %x%x%x%x%x%x%x%x$") then
        title = (terminal_call(block, "title") or {}).title
        if title == nil or title == "" then
          title = dir
        end
      end
      items[#items + 1] = {
        id = window.window_id,
        title = title,
        subtitle = (program ~= "" and dir ~= "") and (program .. " · " .. dir) or (program .. dir),
        icon = program_icons[program] or "terminal",
        detail = (window.window_id == view.active_window_id and "current " or "") .. number,
      }
    end
    local window_id = rex.ui.pick({ title = "Tabs", placeholder = "Filter tabs", items = items })
    if window_id == nil then
      return
    end
    check(rex.session.focus_window({ window_id = window_id }))
    -- The app keeps its own current tab, so move it there too
    for number, window in ipairs(view.windows) do
      if window.window_id == window_id then
        rex.client.queue("client.tab.goto", { index = number })
      end
    end
  end,
})
rex.bind("ctrl+g>p>t", "tab_picker")
