-- Git worktrees with a Rex session each, under ctrl+g p w. worktree.sh and delete.sh do the
-- work, and the `gw` and `rsn` aliases run the same scripts in a terminal.
local helpers = require("helpers")
local dir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)/")

helpers.groups["p w"] = "Worktrees"

rex.action({
  name = "worktree_list",
  title = "List Worktrees",
  run = function(ctx)
    helpers.run_script(ctx, "Worktrees", dir .. "/worktree.sh", helpers.pane_cwd(ctx))
  end,
})
rex.bind("ctrl+g>p>w>l", "worktree_list")

rex.action({
  name = "worktree_delete",
  title = "Delete This Worktree",
  run = function(ctx)
    helpers.run_script(ctx, "Worktrees", dir .. "/delete.sh", helpers.pane_cwd(ctx))
  end,
})
rex.bind("ctrl+g>p>w>d", "worktree_delete")
