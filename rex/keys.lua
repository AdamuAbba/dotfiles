-- Default bindings, behind a ctrl+g prefix.
-- Press ctrl+g, release, then the key (Rex calls this a key sequence).

-- ctrl+g twice sends a literal ctrl+g to the program in the pane
rex.bind("ctrl+g>ctrl+g", "pane.send_key", { key = "ctrl+g" })

-- sessions
-- With Settings > Developer > New quick switcher on, both open the one switcher:
-- s on its Sessions list, b on its Blocks (panes) list
rex.bind("ctrl+g>s", "session.switch")
rex.bind("ctrl+g>b", "pane.go_to")
rex.bind("ctrl+g>shift+4", "session.rename") -- $

-- tabs
rex.bind("ctrl+g>c", "client.tab.new")
rex.bind("ctrl+g>n", "client.tab.next")
rex.bind("ctrl+g>,", "client.tab.rename")
rex.bind("alt+[", "client.tab.previous")
rex.bind("alt+]", "client.tab.next")
rex.bind("shift+alt+[", "client.tab.move.backward")
rex.bind("shift+alt+]", "client.tab.move.forward")

-- splits (| and _, written without shift as Rex requires)
rex.bind("ctrl+g>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+g>shift+-", "pane.split", { direction = "down" })

-- panes: hjkl to move, HJKL to resize.
-- vim-rex-navigator shares ctrl+hjkl with Neovim: in a pane running nvim the key goes to
-- Neovim, which moves between its splits and hands back to Rex at the edge. Its Rex half
-- loads from the copy vim.pack installs (nvim/lua/util/vim-rex-navigator.lua); until
-- that exists, the keys only move between Rex panes.
local navigator_path = os.getenv("HOME") .. "/.local/share/nvim/site/pack/core/opt/vim-rex-navigator/rex/?.lua"
package.path = navigator_path .. ";" .. package.path
local has_navigator, navigator = pcall(require, "vim-rex-navigator")
if has_navigator then
  navigator.setup({
    focus_left = "ctrl+h",
    focus_down = "ctrl+j",
    focus_up = "ctrl+k",
    focus_right = "ctrl+l",
    move = false,
    resize = false,
    close = false,
  })
else
  rex.bind("ctrl+h", "pane.focus", { direction = "left" })
  rex.bind("ctrl+j", "pane.focus", { direction = "down" })
  rex.bind("ctrl+k", "pane.focus", { direction = "up" })
  rex.bind("ctrl+l", "pane.focus", { direction = "right" })
end
rex.bind("ctrl+g>shift+h", "pane.resize", { direction = "left" })
rex.bind("ctrl+g>shift+j", "pane.resize", { direction = "down" })
rex.bind("ctrl+g>shift+k", "pane.resize", { direction = "up" })
rex.bind("ctrl+g>shift+l", "pane.resize", { direction = "right" })
rex.bind("ctrl+g>o", "pane.focus_next")
rex.bind("ctrl+g>z", "pane.zoom")
rex.bind("ctrl+g>x", "pane.close")
rex.bind("ctrl+g>v", "pane.copy_mode.enter") -- vim keys through scrollback, like tmux copy mode

-- activity view
rex.bind("ctrl+g>a", "client.sidebar.activity.toggle")

-- ctrl+g>f toggles one floating scratch shell per session. Hiding detaches it,
-- so the shell keeps running; showing floats it over the focused pane's window.
local scratch_label = "scratch"
local scratch_bounds = { 0.1, 0.1, 0.8, 0.8 }

local function check(result, err)
  if err ~= nil then
    error(err, 0)
  end
  return result
end

rex.action({
  name = "float_term",
  title = "Toggle Floating Terminal",
  run = function(ctx)
    local blocks = check(rex.session.list_blocks({})).blocks
    local here, scratch
    for _, b in ipairs(blocks) do
      if b.block_id == ctx.block_id then
        here = b
      end
      if b.label == scratch_label then
        scratch = b
      end
    end

    -- first use: open a new shell in the focused pane's directory
    if scratch == nil then
      local proc = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
      local cwd = proc and proc.foreground and proc.foreground.cwd
      return check(rex.session.new_layer({
        layout = rex.layout.block({
          flavor = "com.superlogical.terminal.shell",
          label = scratch_label,
          options = { cwd = cwd },
        }),
        bounds = scratch_bounds,
        focus = true,
      }))
    end

    -- showing in this window: hide it
    if scratch.placement == "placed" and here ~= nil and scratch.window_id == here.window_id then
      check(rex.session.detach_block({ block_id = scratch.block_id }))
      return
    end

    -- hidden, or showing in another tab: bring it here
    if scratch.placement == "placed" then
      check(rex.session.detach_block({ block_id = scratch.block_id }))
    end
    check(rex.session.move_block({ block_id = scratch.block_id, anchor_block_id = ctx.block_id }))
    check(rex.session.float_block({ block_id = scratch.block_id, bounds = scratch_bounds }))
    check(rex.session.focus_block({ block_id = scratch.block_id }))
  end,
})
rex.bind("ctrl+g>f", "float_term")

-- ctrl+g>? lists my key bindings in the command palette: type to filter, return runs
-- the chosen one, esc closes it.
-- vim-rex-navigator binds functions, which Rex can't name, so name its keys here
local navigator_keys = { ["ctrl+h"] = "left", ["ctrl+j"] = "down", ["ctrl+k"] = "up", ["ctrl+l"] = "right" }

rex.action({
  name = "keymap_list",
  title = "Show Key Bindings",
  run = function()
    local keymap = check(rex.call("client.keymap", {}))
    -- Titles come from the server's actions plus the app's, since client actions live in the app
    local titles, on_server = {}, {}
    for _, action in ipairs(check(rex.client.inspect({})).actions or {}) do
      titles[action.name] = action.title
    end
    for _, action in ipairs(keymap.actions) do
      titles[action.name] = action.title
      on_server[action.name] = true
    end

    -- The keymap lists the newest binding first; go backwards to follow this file's order
    local items, chosen = {}, {}
    for i = #keymap.bindings, 1, -1 do
      local binding = keymap.bindings[i]
      local keys = table.concat(binding.keys, " ")
      local action, args = binding.action, binding.args
      if action == "client.key.forward" and navigator_keys[keys] then
        action, args = "pane.focus", { direction = navigator_keys[keys] }
      end
      if action ~= "keymap_list" then
        local values = {}
        for _, value in pairs(args or {}) do
          values[#values + 1] = tostring(value)
        end
        local suffix = #values > 0 and " (" .. table.concat(values, ", ") .. ")" or ""
        local id = tostring(i)
        items[#items + 1] = { id = id, title = (titles[action] or action) .. suffix, detail = keys }
        chosen[id] = { action = action, args = args }
      end
    end

    local id = rex.ui.pick({ title = "Key Bindings", placeholder = "Filter key bindings", items = items })
    local pick = id and chosen[id]
    if pick == nil then
      return
    end
    -- As the palette closes, the app puts focus back on the pane it opened over, undoing any
    -- focus change made before that (Rex bug), so let it close first
    rex.sleep(0.3)
    if on_server[pick.action] then
      return check(rex.invoke(pick.action, pick.args))
    end
    rex.client.queue(pick.action, pick.args)
  end,
})
rex.bind("ctrl+g>shift+/", "keymap_list")

-- tab_picker lists the tabs in this session in the command palette to search and
-- switch; esc closes it. A tab shows its own name if it was renamed, otherwise the
-- title of its focused pane, with an icon for the program running there. It has
-- no key since ctrl+g b took over; run it as "Pick a Tab" from the command palette.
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
