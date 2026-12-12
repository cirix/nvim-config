require("config.lazy")
require("config.commands")
require("config.filetypes")
require("config.utils")
require("catppuccin").setup({
  flavour = "mocha",
  transparent_background = true,
  term_colors = true,
  float = {
    transparent = false,
    solid = false,
  },
  dim_inactive = {
    enabled = false,
  },
  styles = {
    comments = { "italic" },
    conditionals = { "italic" },
    loops = {},
    functions = {},
    keywords = {},
    strings = {},
    variables = {},
    numbers = {},
    booleans = {},
    properties = {},
    types = {},
    operators = {},
  },
  auto_integrations = true,
})

vim.cmd.colorscheme("catppuccin-nvim")
if vim.g.vscode then
  vim.opt.shortmess:append("s")
  vim.opt.cmdheight = 1
end
