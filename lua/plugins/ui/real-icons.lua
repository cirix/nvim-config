---@type LazySpec
-- NOTE: Graphical File Icons
return {
  "Mirsmog/real-icons.nvim",
  build = ":RealIconsInstallPack material",
  opts = {
    pack = "material",
    integrations = {
      telescope = false,
      fzf_lua = true,
      neo_tree = true,
      nvim_tree = false,
      snacks_picker = true,
      oil = true,
      lualine = false,
      bufferline = false,
    },
  },
}
