-- NOTE: Commands

-- ====================================================================
-- User Commands Configuration
-- Define custom Neovim commands using `vim.api.nvim_create_user_command`
-- ====================================================================

local command = vim.api.nvim_create_user_command

-- --------------------------------------------------------------------
-- LuaSnip: Edit Snippet Files
-- --------------------------------------------------------------------
-- Useful for quickly editing or creating snippets managed by LuaSnip.
command("LuaSnipEdit", function()
  require("luasnip.loaders").edit_snippet_files()
end, {
  desc = "Edit available snippets for the current filetype",
})

-- --------------------------------------------------------------------
-- Remove Trailing Whitespace
-- --------------------------------------------------------------------
-- Removes all trailing spaces in the current buffer.
-- The `e` flag suppresses errors if no matches are found.
-- Great for keeping your codebase clean before commits.
command("RemoveTrailingSpaces", function()
  vim.cmd(":%s/s+$//e")
end, {
  desc = "Remove all trailing spaces in the current buffer",
})

-- --------------------------------------------------------------------
-- Append Character(s) to Each Line
-- --------------------------------------------------------------------
-- Appends a character (or string) to the end of each non-empty line
-- within a given range. By default, it appends a semicolon (";").
--
-- Usage examples:
--   :AppendToEnd              → Append ";" to all lines
--   :10,20AppendToEnd ","     → Append "," to lines 10–20
--
-- `args.line1` and `args.line2` define the selected range.
-- `args.fargs[1]` allows custom characters to append.
command("AppendToEnd", function(args)
  local prefix = args.line1 .. "," .. args.line2
  local chars = args.fargs[1] ~= nil and args.fargs[1] or ";"
  vim.cmd(prefix .. "g/./normal A" .. chars)
  vim.cmd("nohlsearch")
end, {
  nargs = "?",
  range = true,
  desc = 'Append char(s) to the end of each line (default: ";")',
})

-- --------------------------------------------------------------------
-- Join Empty Lines
-- --------------------------------------------------------------------
-- Joins lines separated by empty lines to reduce blank spacing.
-- There are three usage modes:
--   1. `:JoinEmptyLines`       → Joins consecutive empty lines (max 1)
--   2. `:JoinEmptyLines 3`     → Joins when ≤ 3 empty lines in between
--   3. `:JoinEmptyLines!`      → Completely remove all empty lines
--
-- The final substitution cleans up trailing blank lines at EOF.
-- Uses `silent!` to prevent errors if no matching patterns exist.
command("JoinEmptyLines", function(args)
  if args.fargs[1] ~= nil then
    -- Custom maximum number of empty lines to join
    vim.cmd("silent! g/^$/,/./-" .. args.fargs[1] .. "j")
  elseif args.bang then
    -- Force join: remove *all* empty lines
    vim.cmd("silent! g/^$/-j")
  else
    -- Default behavior: join single empty lines
    vim.cmd("silent! g/^$/,/./-1j")
  end

  -- Remove trailing empty lines at the end of file
  vim.cmd([[%s/\_s*\%$//e]])
  vim.cmd("nohlsearch")
end, {
  desc = "Join or remove empty lines",
  bang = true,
  nargs = "?",
})

-- --------------------------------------------------------------------
-- Toggle Discord Rich Presence (cord.nvim)
-- --------------------------------------------------------------------
-- Toggles the integration with Discord Rich Presence plugin (`cord.nvim`).
-- Displays a notification when toggled and runs the appropriate command:
--   :Cord enable  → Starts showing your Neovim status on Discord
--   :Cord disable → Stops it
--
-- Stores toggle state in `vim.g.disable_discord_rich_presence`.
command("DiscordRichPresence", function()
  vim.g.disable_discord_rich_presence = not vim.g.disable_discord_rich_presence

  if not vim.g.disable_discord_rich_presence then
    vim.notify("Discord Rich Presence: Enabled", vim.log.levels.INFO, { title = "cord.nvim" })
    vim.cmd("Cord enable")
  else
    vim.notify("Discord Rich Presence: Disabled", vim.log.levels.INFO, { title = "cord.nvim" })
    vim.cmd("Cord disable")
  end
end, {
  desc = "Toggle Discord Rich Presence (cord.nvim)",
})

-- --------------------------------------------------------------------
-- Clear Vim Registers
-- --------------------------------------------------------------------
-- Clears most commonly used registers to avoid clipboard/yank pollution.
-- This includes:
--   - unnamed register (")
--   - numbered registers (0–9)
--   - named registers (a–z, A–Z)
--   - small delete (-)
--   - search register (/)
--
-- Does NOT touch system clipboard (+, *) by default.
command("ClearRegisters", function()
  local regs = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/-"'
  for r in regs:gmatch('.') do
    vim.fn.setreg(r, '')
  end
  vim.notify("Registers cleared", vim.log.levels.INFO, { title = "Neovim" })
end, {
  desc = "Clear yank/delete registers",
})

-- --------------------------------------------------------------------
-- Run npm Scripts in the Current Project
-- --------------------------------------------------------------------
-- Runs npm scripts defined in the nearest `package.json`, executed from
-- the project root in a terminal split. The package manager is detected
-- automatically from the lockfile (npm / pnpm / yarn / bun).
--
-- Usage examples:
--   :NpmRun            → Pick a script from package.json interactively
--   :NpmRun dev        → Run the "dev" script directly
--   :NpmRun test -- --watch → Extra args after the script are forwarded
--
-- Script names are available via <Tab> completion.

-- Locate the nearest package.json by searching upward from the current file
-- (or cwd when the buffer has no file), returning its path and project root.
local function npm_project()
  local start = vim.fn.expand("%:p:h")
  if start == "" then
    start = vim.fn.getcwd()
  end
  local pkg_path = vim.fs.find({ "package.json" }, { upward = true, path = start })[1]
  if not pkg_path then
    return nil
  end
  return pkg_path, vim.fs.dirname(pkg_path)
end

-- Detect the package manager for a project based on its lockfile.
local function npm_pkg_mgr(project_root)
  local function has(file)
    return vim.fn.filereadable(project_root .. "/" .. file) == 1
  end
  if has("pnpm-lock.yaml") then
    return "pnpm"
  elseif has("yarn.lock") then
    return "yarn"
  elseif has("bun.lockb") or has("bun.lock") then
    return "bun"
  end
  return "npm"
end

-- Read and decode the "scripts" table from a package.json file.
local function npm_scripts(pkg_path)
  local file = io.open(pkg_path, "r")
  if not file then
    return {}
  end
  local content = file:read("*all")
  file:close()

  local ok, parsed = pcall(vim.fn.json_decode, content)
  if not ok or type(parsed) ~= "table" or type(parsed.scripts) ~= "table" then
    return {}
  end
  return parsed.scripts
end

command("NpmRun", function(args)
  local pkg_path, project_root = npm_project()
  if not pkg_path then
    vim.notify("No package.json found in the current project", vim.log.levels.WARN, { title = "NpmRun" })
    return
  end

  local pkg_mgr = npm_pkg_mgr(project_root)
  local term_cmd = "bot 10 new | term "

  local function run(script)
    local cmd = string.format(
      "cd %s && %s run %s",
      vim.fn.shellescape(project_root),
      pkg_mgr,
      script
    )
    vim.cmd(term_cmd .. cmd)
  end

  -- Script (and any extra args) passed directly on the command line.
  if args.args ~= nil and args.args ~= "" then
    run(args.args)
    return
  end

  -- No argument: present an interactive picker of available scripts.
  local scripts = npm_scripts(pkg_path)
  local keys = vim.tbl_keys(scripts)
  if #keys == 0 then
    vim.notify("No scripts defined in package.json", vim.log.levels.WARN, { title = "NpmRun" })
    return
  end
  table.sort(keys)

  vim.ui.select(keys, {
    prompt = string.format("󰎙  Select %s script to run:", pkg_mgr),
    format_item = function(item)
      return string.format("%s  →  %s", item, scripts[item])
    end,
  }, function(choice)
    if choice then
      run(choice)
    end
  end)
end, {
  nargs = "?",
  desc = "Run an npm script from the current project's package.json",
  complete = function(arg_lead)
    local pkg_path = npm_project()
    if not pkg_path then
      return {}
    end
    local matches = {}
    for name in pairs(npm_scripts(pkg_path)) do
      if name:find(arg_lead, 1, true) == 1 then
        table.insert(matches, name)
      end
    end
    table.sort(matches)
    return matches
  end,
})
