vim.pack.add({ "https://github.com/nvim-mini/mini.icons" })

local icons = require("mini.icons")
local opts = {
  file = {
    [".keep"] = { glyph = "󰊢", hl = "MiniIconsGrey" },
    ["devcontainer.json"] = { glyph = "", hl = "MiniIconsAzure" },
  },
  filetype = {
    dotenv = { glyph = "", hl = "MiniIconsYellow" },
  },
}
icons.setup(opts)

-- File name and extension colors from the end of eza/theme.yml (Material's,
-- written by eza/generate-theme.py), so file icons match eza's `ls`.
local eza = { filenames = {}, extensions = {} }
local theme = io.open((vim.env.EZA_CONFIG_DIR or vim.env.HOME .. "/.config/eza") .. "/theme.yml", "r")
if theme then
  local section
  for line in theme:lines() do
    local heading = line:match("^(%a+):$")
    if heading then
      section = eza[heading]
    elseif section then
      local name, color = line:match('^  "([^"\\]+)": { filename: { foreground: "#(%x+)"')
      if name then
        section[name] = color
      end
    end
  end
  theme:close()
end

-- One highlight group per color, made when first used; a colorscheme clears
-- them, so they're set again after one.
local eza_groups = {}
local function eza_group(color)
  local group = "EzaIcon" .. color:upper()
  if not eza_groups[group] then
    eza_groups[group] = "#" .. color
    vim.api.nvim_set_hl(0, group, { fg = eza_groups[group] })
  end
  return group
end
vim.api.nvim_create_autocmd("ColorScheme", {
  callback = function()
    for group, color in pairs(eza_groups) do
      vim.api.nvim_set_hl(0, group, { fg = color })
    end
  end,
})

-- Recolor at lookup time: handing mini.icons' setup() the ~3,900 eza entries
-- costs ~90 ms at startup. Folders all take Directory (eza's directory purple),
-- files eza's color for them. Oil and the nvim-web-devicons mock both call
-- MiniIcons.get on every icon.
local get = icons.get
icons.get = function(category, name)
  local icon, hl, is_default = get(category, name)
  if category == "directory" then
    hl = "Directory"
  elseif category == "file" or category == "extension" then
    local base = category == "file" and vim.fs.basename(name) or nil
    local ext = (category == "extension" and name or base:match("%.([^.]+)$") or ""):lower()
    local color = (base and eza.filenames[base]) or eza.extensions[ext]
    -- a type eza has no color for shows in plain text color there too
    hl = color and eza_group(color) or "Normal"
  end
  return icon, hl, is_default
end
icons.mock_nvim_web_devicons()
