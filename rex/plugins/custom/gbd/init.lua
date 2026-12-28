-- "Delete Git Branch" in the command palette, for the repo the focused pane is in. run.sh
-- does the work, and the `gbd` alias runs the same script in a terminal.
local helpers = require("helpers")
local dir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)/")

rex.action({
  name = "gbd",
  title = "Delete Git Branch",
  run = function(ctx)
    helpers.run_script(ctx, "Git Branch", dir .. "/run.sh", helpers.pane_cwd(ctx))
  end,
})
rex.bind("ctrl+g>p>g", "gbd")
