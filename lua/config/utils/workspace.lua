-- Workspace / multi-project manager (IntelliJ-style "modules" in one window)
--
-- Lets you keep several project roots in a single Neovim workspace and jump
-- between them. Each project is opened in its own tab with a tab-local working
-- directory (tcd), so running, searching and the file tree are scoped to the
-- active project — much like modules inside one IntelliJ window.
--
--   Menu          <leader>pw
--   Add existing  -> browse/type a folder already on disk
--   Add new       -> delegates to the project bootstrapper
--   Switch        -> open/focus a project tab
--   Remove        -> drop a project from the workspace
--   List          -> show all registered projects
--
-- The workspace is persisted in <cwd>/.nvim-workspace.json so it travels with
-- the directory you launched Neovim from.

local M = {}

local function store_path()
  return vim.fn.getcwd() .. "/.nvim-workspace.json"
end

local function read_projects()
  local path = store_path()
  if vim.fn.filereadable(path) == 0 then
    return {}
  end
  local ok, data = pcall(function()
    return vim.fn.json_decode(vim.fn.readfile(path))
  end)
  if ok and type(data) == "table" then
    return data
  end
  return {}
end

local function write_projects(projects)
  pcall(vim.fn.writefile, { vim.fn.json_encode(projects) }, store_path())
end

local function normalize(path)
  return vim.fn.fnamemodify(vim.fn.expand(path), ":p"):gsub("/$", "")
end

local function contains(projects, path)
  for _, p in ipairs(projects) do
    if p == path then
      return true
    end
  end
  return false
end

-- Open a project in a tab with a tab-local cwd + reveal it in the file tree.
local function open_project(path)
  -- Reuse an existing tab already scoped to this project.
  for i = 1, vim.fn.tabpagenr("$") do
    local ok, cwd = pcall(vim.fn.getcwd, -1, i)
    if ok and cwd and normalize(cwd) == path then
      vim.cmd(i .. "tabnext")
      vim.cmd("tcd " .. vim.fn.fnameescape(path))
      pcall(vim.cmd, "Neotree filesystem reveal")
      return
    end
  end

  vim.cmd("tabnew")
  vim.cmd("tcd " .. vim.fn.fnameescape(path))
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  pcall(vim.cmd, "Neotree filesystem reveal")
  vim.notify("  Opened project: " .. path, vim.log.levels.INFO, { title = "Workspace" })
end

function M.add_existing()
  vim.ui.input({ prompt = "Project folder:", default = vim.fn.getcwd() .. "/", completion = "dir" }, function(input)
    if not input or input == "" then
      return
    end
    local path = normalize(input)
    if vim.fn.isdirectory(path) == 0 then
      vim.notify("Not a directory: " .. path, vim.log.levels.ERROR, { title = "Workspace" })
      return
    end
    local projects = read_projects()
    if contains(projects, path) then
      vim.notify("Project already in workspace", vim.log.levels.WARN, { title = "Workspace" })
    else
      table.insert(projects, path)
      write_projects(projects)
      vim.notify("  Added to workspace: " .. path, vim.log.levels.INFO, { title = "Workspace" })
    end
    open_project(path)
  end)
end

function M.add_new()
  -- Delegate project creation to the bootstrapper; register it once ready.
  local before = read_projects()
  require("config.utils.project_bootstrap").bootstrap_project()
  -- The bootstrapper changes cwd to the new project when it finishes; poll for
  -- a short while and register whatever new directory we land in.
  local attempts = 0
  local timer = vim.loop.new_timer()
  if not timer then
    return
  end
  timer:start(3000, 3000, function()
    attempts = attempts + 1
    vim.schedule(function()
      local cwd = normalize(vim.fn.getcwd())
      if not contains(before, cwd) and not contains(read_projects(), cwd) then
        local projects = read_projects()
        table.insert(projects, cwd)
        write_projects(projects)
        vim.notify("  Registered new project: " .. cwd, vim.log.levels.INFO, { title = "Workspace" })
        timer:stop()
        timer:close()
      elseif attempts >= 40 then
        timer:stop()
        timer:close()
      end
    end)
  end)
end

function M.switch()
  local projects = read_projects()
  if #projects == 0 then
    vim.notify("No projects in workspace yet — add one first", vim.log.levels.WARN, { title = "Workspace" })
    return
  end
  vim.ui.select(projects, {
    prompt = "  Switch to project:",
    format_item = function(p)
      return "  " .. vim.fn.fnamemodify(p, ":t") .. "   (" .. p .. ")"
    end,
  }, function(choice)
    if choice then
      open_project(choice)
    end
  end)
end

function M.remove()
  local projects = read_projects()
  if #projects == 0 then
    vim.notify("No projects to remove", vim.log.levels.WARN, { title = "Workspace" })
    return
  end
  vim.ui.select(projects, {
    prompt = "  Remove project from workspace:",
    format_item = function(p)
      return "  " .. vim.fn.fnamemodify(p, ":t") .. "   (" .. p .. ")"
    end,
  }, function(choice)
    if not choice then
      return
    end
    local kept = vim.tbl_filter(function(p)
      return p ~= choice
    end, projects)
    write_projects(kept)
    vim.notify("  Removed from workspace: " .. choice, vim.log.levels.INFO, { title = "Workspace" })
  end)
end

function M.list()
  local projects = read_projects()
  if #projects == 0 then
    vim.notify("Workspace is empty", vim.log.levels.INFO, { title = "Workspace" })
    return
  end
  local lines = { "Workspace projects:" }
  for i, p in ipairs(projects) do
    table.insert(lines, string.format("  %d. %s  (%s)", i, vim.fn.fnamemodify(p, ":t"), p))
  end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = "Workspace" })
end

-- Top-level menu tying all actions together.
function M.menu()
  local actions = {
    { label = "  Add existing project", fn = M.add_existing },
    { label = "  Create new project", fn = M.add_new },
    { label = "  Switch project", fn = M.switch },
    { label = "  Remove project", fn = M.remove },
    { label = "  List projects", fn = M.list },
  }
  vim.ui.select(actions, {
    prompt = "  Workspace:",
    format_item = function(a)
      return a.label
    end,
  }, function(choice)
    if choice then
      choice.fn()
    end
  end)
end

return M
