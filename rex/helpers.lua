-- Shared by the plugins in plugins/custom/.
local helpers = {}

-- What rex-key calls a key that opens a group. A plugin adds its own, such as "p w".
helpers.groups = { p = "Plugins" }

-- Returns a call's result, or stops the action with the call's error
function helpers.check(result, err)
  if err ~= nil then
    error(err, 0)
  end
  return result
end

-- The folder the program in the action's pane is in, or nil if the pane isn't a terminal
function helpers.pane_cwd(ctx)
  local ok, process = pcall(rex.block.call, "com.superlogical.terminal", "process", { block_id = ctx.block_id })
  return ok and process and process.foreground and process.foreground.cwd or nil
end

-- What every action is called, by name. Titles come from the server's actions plus the
-- app's, since client actions live in the app.
function helpers.action_titles(client_id)
  local titles = {}
  for _, action in ipairs(helpers.check(rex.client.inspect({ client_id = client_id })).actions or {}) do
    titles[action.name] = action.title
  end
  for _, action in ipairs(helpers.check(rex.call("client.keymap", {})).actions) do
    titles[action.name] = action.title
  end
  return titles
end

-- A binding's arguments for a list, such as " (left)", or "" without any
function helpers.args_text(args)
  local values = {}
  for _, value in pairs(args or {}) do
    values[#values + 1] = tostring(value)
  end
  return #values > 0 and " (" .. table.concat(values, ", ") .. ")" or ""
end

-- Runs an action by name on the action's pane: the app's own (they have a dot) in the app's
-- client, and one of mine as a command of its own, since Rex refuses to show a list from an
-- action run by rex.invoke. Mine get the client as an argument, since ctx.client_id is then
-- the rex command.
function helpers.run_action(ctx, client_id, action, args)
  if action:find(".", 1, true) then
    return helpers.check(rex.client.perform({
      client_id = client_id,
      action = action,
      args = args,
      session_id = ctx.session_id,
      block_id = ctx.block_id,
    }))
  end
  local json = rex.json.encode(args or { client = client_id })
  local command = { "rex", "--timeout", "6m", "-C", client_id, "do", action, "--args", json }
  for _, word in ipairs({ "-s", ctx.session_id, "-b", ctx.block_id }) do
    command[#command + 1] = word
  end
  helpers.check(rex.exec.start(command, { env = { PATH = helpers.rex_path() }, detach = true }))
end

-- The login PATH with rex on it, for commands that call rex
function helpers.rex_path()
  local app = "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app"
  return os.getenv("HOME") .. app .. "/Contents/MacOS:" .. rex.exec.login_path()
end

-- Starts a plugin's run.sh in the background. An action has no terminal to print in, so
-- the last line the script prints comes as a macOS notification with this title.
function helpers.run_script(ctx, title, script, cwd)
  helpers.check(rex.exec.start({ os.getenv("HOME") .. "/.config/scripts/utils/notify-result.sh", title, script }, {
    cwd = cwd,
    -- REX_BLOCK makes a list the script shows open in the session it was started from
    env = { PATH = rex.exec.login_path(), REX_BLOCK = ctx.block_id },
    detach = true,
  }))
end

return helpers
