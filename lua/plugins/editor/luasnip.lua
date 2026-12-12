---@type LazySpec
return {
  "L3MON4D3/LuaSnip",
  event = "InsertEnter",
  opts = function()
    require("luasnip.loaders.from_snipmate").lazy_load({ paths = { vim.fn.stdpath("config") .. "/snippets/snipmate" } })
  end,
}
