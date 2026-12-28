-- "Delete Claude Sessions" in the command palette. run.sh does the work, and the `ccrm`
-- alias runs the same script in a terminal.
local helpers = require("helpers")
local dir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)/")

rex.action({
  name = "ccrm",
  title = "Delete Claude Sessions",
  run = function(ctx)
    helpers.run_script(ctx, "Claude Sessions", dir .. "/run.sh")
  end,
})
rex.bind("ctrl+g>p>c", "ccrm")
