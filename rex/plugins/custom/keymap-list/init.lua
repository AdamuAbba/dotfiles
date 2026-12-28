-- ctrl+g>? lists my key bindings in the command palette: type to filter, return runs
-- the chosen one, esc closes it.
local helpers = require("helpers")
local check = helpers.check

-- vim-rex-navigator binds functions, which Rex can't name, so name its keys here
local navigator_keys = { ["ctrl+h"] = "left", ["ctrl+j"] = "down", ["ctrl+k"] = "up", ["ctrl+l"] = "right" }

rex.action({
  name = "keymap_list",
  title = "Show Key Bindings",
  run = function(ctx, args)
    local client = args.client or ctx.client_id -- rex-key passes the app's client
    local keymap = check(rex.call("client.keymap", {}))
    local titles = helpers.action_titles(client)

    local items, chosen = {}, {}
    local function add(keys, action, action_args)
      if action ~= "keymap_list" then
        local id = tostring(#items + 1)
        local title = (titles[action] or action) .. helpers.args_text(action_args)
        items[#items + 1] = { id = id, title = title, detail = keys }
        chosen[id] = { action = action, args = action_args }
      end
    end

    -- The keymap lists the newest binding first; go backwards to follow the order they load in
    for i = #keymap.bindings, 1, -1 do
      local binding = keymap.bindings[i]
      local keys = table.concat(binding.keys, " ")
      if binding.action == "rex_key" then
        -- rex-key takes the ctrl+g bindings out of the keymap, so ask it for them
        local rex_key = package.loaded["plugins.custom.rex-key"]
        for _, entry in ipairs(rex_key.entries) do
          add(rex_key.leader .. " " .. entry.key:gsub(">", " "), entry.action, entry.args)
        end
      elseif binding.action == "client.key.forward" and navigator_keys[keys] then
        add(keys, "pane.focus", { direction = navigator_keys[keys] })
      else
        add(keys, binding.action, binding.args)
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
    helpers.run_action(ctx, client, pick.action, pick.args)
  end,
})
rex.bind("ctrl+g>shift+/", "keymap_list")
rex.bind("ctrl+g>p>k", "keymap_list")
