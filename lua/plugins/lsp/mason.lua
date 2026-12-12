return {
  "mason-org/mason.nvim",
  opts = function(_, opts)
    local has_dotnet_sdk = vim.fn.executable("dotnet") == 1
      and vim.trim(vim.fn.system({ "dotnet", "--list-sdks" })) ~= ""
      and vim.v.shell_error == 0
    local has_cabal = vim.fn.executable("cabal") == 1

    opts.ensure_installed = vim.tbl_filter(function(package)
      if package == "csharpier" or package == "fantomas" then
        return has_dotnet_sdk
      elseif package == "haskell-debug-adapter" then
        return has_cabal
      end
      return true
    end, opts.ensure_installed or {})
  end,
}
