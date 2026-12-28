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
