return {
  {
    "stevearc/conform.nvim",
    opts = {
      formatters = {
        prettier = {
          prepend_args = function(_, ctx)
            if vim.bo[ctx.buf].filetype == "htmlangular" then
              return { "--parser", "angular" }
            end
            return {}
          end,
        },
      },
    },
  },
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters_by_ft = { html = { "htmlhint" } },
      linters = {
        htmlhint = {
          args = {
            "stdin",
            "-f",
            "compact",
            "--config",
            function()
              local dir = vim.fn.expand("%:p:h")
              dir = dir ~= "" and dir or vim.fn.getcwd()
              return vim.fs.find(".htmlhintrc", { path = dir, upward = true, type = "file" })[1]
                or vim.fs.joinpath(dir, ".htmlhintrc")
            end,
          },
          condition = function(ctx)
            return vim.fn.executable("htmlhint") == 1 and not vim.fs.root(ctx.filename, { "angular.json", "nx.json" })
          end,
        },
      },
    },
  },
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "htmlhint" } },
  },
}
