-- ctrl+g>f toggles one floating scratch shell per session. Hiding detaches it,
-- so the shell keeps running; showing floats it over the focused pane's window.
local helpers = require("helpers")
local check = helpers.check

local scratch_label = "scratch"
local scratch_bounds = { 0.1, 0.1, 0.8, 0.8 }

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
      return check(rex.session.new_layer({
        layout = rex.layout.block({
          flavor = "com.superlogical.terminal.shell",
          label = scratch_label,
          options = { cwd = helpers.pane_cwd(ctx) },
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
rex.bind("ctrl+g>p>f", "float_term")
