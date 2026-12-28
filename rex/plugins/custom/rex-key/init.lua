-- Shows which keys can follow ctrl+g, like Neovim's which-key. ctrl+g opens a panel that takes
-- focus and reads the next key itself (panel.sh), then closes and runs what that key is bound
-- to on the pane you came from. Any other key only closes it. Keys bound one step deeper, such
-- as ctrl+g>p>c, are shown as a group behind the first one.
--
-- A Rex key mode could catch the key too, but Rex opens a popup of its own for those. Keys are
-- still bound as plain ctrl+g>key sequences, and work as those if this fails to load.
local helpers = require("helpers")
local check = helpers.check
local dir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)/")

local leader = "ctrl+g"
local bounds = { 0.125, 0.68, 0.75, 0.3 }
local label = "rex-key"

-- What shift turns a key into, since Rex wants keys written without it
local shifted = { ["4"] = "$", ["/"] = "?", ["\\"] = "|", ["-"] = "_" }

-- "p>shift+c" becomes "p C", the way panel.sh splits keys
local function key_text(keys)
  local parts = {}
  for key in keys:gmatch("[^>]+") do
    local base = key:match("^shift%+(.)$")
    parts[#parts + 1] = base and (shifted[base] or base:upper()) or key
  end
  return table.concat(parts, " ")
end

local entries = {}

-- Closes this session's panel and says whether there was one
local function close_panel(ctx)
  local found = false
  for _, block in ipairs(check(rex.session.list_blocks({})).blocks) do
    if block.label == label then
      found = true
      rex.call("block.close", { session_id = ctx.session_id, block_id = block.block_id })
    end
  end
  return found
end

rex.action({
  name = "rex_key",
  title = "Rex Key",
  run = function(ctx)
    -- ctrl+g again, with the panel open: Rex takes the key before the panel can read it
    if close_panel(ctx) then
      for index, entry in ipairs(entries) do
        if entry.key == leader then
          check(rex.invoke("rex_key_run", { index = index, client = ctx.client_id }))
        end
      end
      return
    end

    local titles = helpers.action_titles(ctx.client_id)
    local env = "PATH=" .. helpers.rex_path()
    local command = { "/usr/bin/env", env, dir .. "/panel.sh", ctx.client_id, ctx.session_id, ctx.block_id }
    local group_keys = {}
    for _, entry in ipairs(entries) do
      local text = key_text(entry.key)
      command[#command + 1] = text
      command[#command + 1] = (titles[entry.action] or entry.action) .. helpers.args_text(entry.args)
      -- "p w l" is in the group "p w", which is in the group "p"
      local group = text:match("^(.+) ")
      while group and not group_keys[group] do
        group_keys[group] = true
        group_keys[#group_keys + 1] = group
        group = group:match("^(.+) ")
      end
    end
    -- After the entries, whose place in the list is the index panel.sh runs them by
    for _, group in ipairs(group_keys) do
      command[#command + 1] = group
      command[#command + 1] = "+" .. (helpers.groups[group] or group)
    end
    check(rex.session.new_layer({
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = label,
        options = { command = command },
      }),
      bounds = bounds,
      focus = true,
    }))
  end,
})

rex.action({
  name = "rex_key_run",
  title = "Rex Key: Run a Key",
  args = { index = "integer", client = "string" },
  run = function(ctx, args)
    close_panel(ctx)
    local entry = entries[args.index]
    helpers.run_action(ctx, args.client, entry.action, entry.args)
  end,
})

-- The newest binding for a key wins, so a later one replaces an earlier one here too. A key
-- bound to a Lua function is left out: it has no name to show or to run it by.
local at, moved = {}, {}
for _, binding in ipairs(rex.bindings()) do
  local key = binding.mode == nil and binding.key:match("^" .. leader:gsub("%p", "%%%0") .. ">(.+)$")
  if key and binding.action then
    local index = at[key] or #entries + 1
    at[key] = index
    entries[index] = { key = key, action = binding.action, args = binding.args }
    moved[#moved + 1] = binding
  end
end
for _, binding in ipairs(moved) do
  rex.unbind(binding)
end
rex.bind(leader, "rex_key")

-- For the key bindings list, which would otherwise show only the leader
return { leader = leader, entries = entries }
