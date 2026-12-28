-- Loads each plugin of mine: every folder in plugins/custom/ that has an init.lua.
-- One that fails is skipped, so the rest of the config still loads. `rex config check`
-- doesn't show the failure, so it goes in the command palette, where running it shows why.
local root = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)/") .. "/plugins/custom"

-- rex-key goes last, since it takes over the ctrl+g keys the other plugins bind
local folders = rex.fs.list(root) or {}
table.sort(folders, function(a, b)
  if (a.name == "rex-key") ~= (b.name == "rex-key") then
    return b.name == "rex-key"
  end
  return a.name < b.name
end)

for _, entry in ipairs(folders) do
  if rex.fs.exists(root .. "/" .. entry.name .. "/init.lua") then
    local ok, err = pcall(require, "plugins.custom." .. entry.name)
    if not ok then
      rex.action({
        name = "failed_" .. entry.name:gsub("%W", "_"),
        title = "Plugin Failed to Load: " .. entry.name,
        run = function()
          error(err, 0)
        end,
      })
    end
  end
end
