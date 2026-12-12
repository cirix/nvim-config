---@type LazySpec
return {
  "nvim-pack/nvim-spectre",
  dependencies = { "nvim-lua/plenary.nvim" },
  keys = {
    {
      "<leader>sX",
      function()
        require("spectre").toggle()
      end,
      desc = "Search and Replace (Spectre)",
    },
  },
}
