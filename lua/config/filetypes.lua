-- NOTE: Additional Filetypes
vim.filetype.add({
  extension = {
    ["axaml"] = "xml",
    ["jinja"] = "htmldjango",
  },
  pattern = {
    [".*/%.github[%w/]+workflows[%w/]+.*%.ya?ml"] = "yaml.github",
    [".*%.component%.html"] = function(path)
      if vim.fs.root(path, { "angular.json", "nx.json" }) then
        return "htmlangular"
      end
    end,
  },
})
