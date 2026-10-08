---@type LazySpec
-- NOTE: File Tree
return {
  "nvim-neo-tree/neo-tree.nvim",
  opts = {
    source_selector = {
      winbar = true,
    },
  },
  init = function()
    -- Guard against E95 ("Buffer with this name already exists").
    -- Neo-tree names its scratch buffers "neo-tree <source> [<id>]". If one of
    -- these nofile buffers is left orphaned (e.g. restored from a session or
    -- stranded after a layout change), neo-tree can no longer claim that name
    -- and every render silently aborts, leaving an empty tree. We wipe any
    -- orphaned neo-tree buffer that is not currently shown in a window so the
    -- name is free again the next time neo-tree opens.
    local function cleanup_orphaned_neotree_buffers()
      local shown = {}
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        shown[vim.api.nvim_win_get_buf(win)] = true
      end
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if
          vim.api.nvim_buf_is_valid(buf)
          and not shown[buf]
          and vim.bo[buf].filetype == "neo-tree"
          and vim.api.nvim_buf_get_name(buf):match("neo%-tree %S+ %[%d+%]$")
        then
          pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
      end
    end

    local group = vim.api.nvim_create_augroup("NeotreeOrphanCleanup", { clear = true })
    -- Restore paths that can recreate dead neo-tree buffers.
    vim.api.nvim_create_autocmd({ "VimEnter", "SessionLoadPost" }, {
      group = group,
      desc = "Wipe orphaned neo-tree buffers to prevent E95 render failures",
      callback = function()
        vim.schedule(cleanup_orphaned_neotree_buffers)
      end,
    })

    -- Manual recovery command if neo-tree ever renders empty mid-session.
    vim.api.nvim_create_user_command("NeotreeReset", function()
      pcall(vim.cmd, "Neotree close")
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if
          vim.api.nvim_buf_is_valid(buf)
          and vim.api.nvim_buf_get_name(buf):match("neo%-tree %S+ %[%d+%]$")
        then
          pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
      end
      pcall(vim.cmd, "Neotree filesystem reveal")
    end, { desc = "Wipe stale neo-tree buffers and reopen the file tree" })
  end,
}
