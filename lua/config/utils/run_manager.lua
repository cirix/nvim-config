-- IntelliJ-style Run Manager
--
-- Provides framework-aware "run configurations" similar to IntelliJ IDEA:
--   * Run           (Shift+F10  / <leader>rr)
--   * Debug         (Shift+F9   / <leader>rd)
--   * Stop          (Ctrl+F2    / <leader>rx)
--   * Rerun         (Ctrl+F5    / <leader>rc)
--   * Edit/Pick     (Alt+Shift+F10 / <leader>rs)
--   * Toggle panel  (<leader>ru)
--
-- Detection is project-root based (not just the current file) with first-class
-- support for Spring Boot and Angular, plus common JVM / JS / Go / Rust /
-- .NET / Python ecosystems. Running uses overseer.nvim (bottom "Run" tool
-- window) when available, with a tracked terminal split as a fallback so that
-- Stop / Rerun always work.

local M = {}

-- Per-project-root memory of the last selected run configuration (IntelliJ
-- remembers the active run configuration per project).
M._last = {}
-- Fallback terminal job tracking, keyed by project root.
M._jobs = {}
-- Last overseer task, used for Stop / Rerun.
M._last_task = nil

-- --------------------------------------------------------------------------
-- Helpers
-- --------------------------------------------------------------------------

local function base_dir()
  local file = vim.fn.expand("%:p:h")
  if file == nil or file == "" then
    return vim.fn.getcwd()
  end
  return file
end

-- Search upwards for the first matching marker, returning its directory.
local function find_root(markers, start)
  start = start or base_dir()
  local found = vim.fs.find(markers, { upward = true, path = start })[1]
  if found then
    return vim.fs.dirname(found)
  end
  return nil
end

local function has(dir, file)
  return dir ~= nil and vim.fn.filereadable(dir .. "/" .. file) == 1
end

local function read_file(path)
  local f = io.open(path, "r")
  if not f then
    return ""
  end
  local content = f:read("*all")
  f:close()
  return content or ""
end

-- Detect the JS/TS package manager from the project's lockfile.
local function pkg_mgr(root)
  if has(root, "pnpm-lock.yaml") then
    return "pnpm"
  elseif has(root, "yarn.lock") then
    return "yarn"
  elseif has(root, "bun.lockb") or has(root, "bun.lock") then
    return "bun"
  end
  return "npm"
end

local function pm_run(root, script)
  local pm = pkg_mgr(root)
  if pm == "npm" then
    return "npm run " .. script
  end
  return pm .. " " .. script
end

-- --------------------------------------------------------------------------
-- Execution backend (overseer when present, terminal fallback)
-- --------------------------------------------------------------------------

-- Toggle the run output panel.
function M.toggle_panel()
  local ok, overseer = pcall(require, "overseer")
  if ok then
    overseer.toggle({ enter = false })
  else
    vim.notify("Run panel requires overseer.nvim", vim.log.levels.WARN, { title = "Run" })
  end
end

local function run_with_overseer(cfg)
  local ok, overseer = pcall(require, "overseer")
  if not ok then
    return false
  end

  local task = overseer.new_task({
    name = cfg.name,
    cmd = cfg.cmd,
    cwd = cfg.cwd,
    components = { "default" },
    metadata = { run_manager = true },
  })
  task:start()
  M._last_task = task
  overseer.open({ enter = false, direction = "bottom" })
  return true
end

local function run_with_terminal(cfg)
  local root = cfg.cwd
  -- Close any previous terminal still running for this root.
  local prev = M._jobs[root]
  if prev and prev.job and vim.fn.jobwait({ prev.job }, 0)[1] == -1 then
    pcall(vim.fn.jobstop, prev.job)
  end
  if prev and prev.buf and vim.api.nvim_buf_is_valid(prev.buf) then
    pcall(vim.api.nvim_buf_delete, prev.buf, { force = true })
  end

  vim.cmd("botright 12split")
  vim.cmd("enew")
  local buf = vim.api.nvim_get_current_buf()
  local job = vim.fn.termopen(cfg.cmd, { cwd = root })
  vim.api.nvim_buf_set_name(buf, "run://" .. cfg.name .. "/" .. tostring(buf))
  M._jobs[root] = { job = job, buf = buf }
  vim.cmd("normal! G")
  vim.cmd("wincmd p")
end

local function execute(cfg)
  if not cfg then
    return
  end
  M._last[cfg.cwd] = cfg
  vim.notify(cfg.icon .. "  " .. cfg.name, vim.log.levels.INFO, { title = "Run" })
  if not run_with_overseer(cfg) then
    run_with_terminal(cfg)
  end
end

-- --------------------------------------------------------------------------
-- Framework detection -> list of run configurations
-- Each configuration: { name, icon, cmd (list), cwd, debug = bool }
-- --------------------------------------------------------------------------

-- Spring Boot (Maven or Gradle).
local function detect_spring_boot()
  local maven_root = find_root({ "pom.xml" })
  local gradle_root = find_root({ "build.gradle", "build.gradle.kts" })

  if maven_root and read_file(maven_root .. "/pom.xml"):find("spring%-boot") then
    local mvn = has(maven_root, "mvnw") and "./mvnw" or "mvn"
    return {
      {
        name = "Spring Boot: Run",
        icon = "",
        cwd = maven_root,
        cmd = { mvn, "spring-boot:run" },
      },
      {
        name = "Spring Boot: Debug (JDWP :5005)",
        icon = "",
        cwd = maven_root,
        debug = true,
        cmd = {
          mvn,
          "spring-boot:run",
          "-Dspring-boot.run.jvmArguments=-agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005",
        },
      },
      { name = "Spring Boot: Test", icon = "", cwd = maven_root, cmd = { mvn, "test" } },
      {
        name = "Spring Boot: Package",
        icon = "",
        cwd = maven_root,
        cmd = { mvn, "package", "-DskipTests" },
      },
      { name = "Spring Boot: Clean", icon = "", cwd = maven_root, cmd = { mvn, "clean" } },
    }
  end

  if gradle_root then
    local build_file = has(gradle_root, "build.gradle.kts") and "build.gradle.kts" or "build.gradle"
    if read_file(gradle_root .. "/" .. build_file):find("spring%-boot") then
      local gw = has(gradle_root, "gradlew") and "./gradlew" or "gradle"
      return {
        { name = "Spring Boot: Run (bootRun)", icon = "", cwd = gradle_root, cmd = { gw, "bootRun" } },
        {
          name = "Spring Boot: Debug (JDWP :5005)",
          icon = "",
          cwd = gradle_root,
          debug = true,
          cmd = { gw, "bootRun", "--debug-jvm" },
        },
        { name = "Spring Boot: Test", icon = "", cwd = gradle_root, cmd = { gw, "test" } },
        { name = "Spring Boot: Build", icon = "", cwd = gradle_root, cmd = { gw, "build", "-x", "test" } },
        { name = "Spring Boot: Clean", icon = "", cwd = gradle_root, cmd = { gw, "clean" } },
      }
    end
  end

  return nil
end

-- Angular (angular.json).
local function detect_angular()
  local root = find_root({ "angular.json" })
  if not root then
    return nil
  end
  -- Use npx so the project-local Angular CLI is preferred.
  return {
    { name = "Angular: Serve (ng serve)", icon = "", cwd = root, cmd = { "npx", "ng", "serve" } },
    {
      name = "Angular: Serve + Open Browser",
      icon = "",
      cwd = root,
      cmd = { "npx", "ng", "serve", "--open" },
    },
    {
      name = "Angular: Debug (ng serve, port 4200)",
      icon = "",
      cwd = root,
      debug = true,
      cmd = { "npx", "ng", "serve", "--source-map" },
    },
    { name = "Angular: Build", icon = "", cwd = root, cmd = { "npx", "ng", "build" } },
    { name = "Angular: Build (prod)", icon = "", cwd = root, cmd = { "npx", "ng", "build", "--configuration", "production" } },
    { name = "Angular: Test", icon = "", cwd = root, cmd = { "npx", "ng", "test" } },
    { name = "Angular: Lint", icon = "", cwd = root, cmd = { "npx", "ng", "lint" } },
    { name = "Angular: E2E", icon = "", cwd = root, cmd = { "npx", "ng", "e2e" } },
  }
end

-- Plain JVM Maven / Gradle (non Spring Boot).
local function detect_jvm()
  local maven_root = find_root({ "pom.xml" })
  if maven_root then
    local mvn = has(maven_root, "mvnw") and "./mvnw" or "mvn"
    return {
      { name = "Maven: Run (exec)", icon = "", cwd = maven_root, cmd = { mvn, "exec:java" } },
      { name = "Maven: Test", icon = "", cwd = maven_root, cmd = { mvn, "test" } },
      { name = "Maven: Package", icon = "", cwd = maven_root, cmd = { mvn, "package", "-DskipTests" } },
      { name = "Maven: Clean Install", icon = "", cwd = maven_root, cmd = { mvn, "clean", "install" } },
    }
  end
  local gradle_root = find_root({ "build.gradle", "build.gradle.kts" })
  if gradle_root then
    local gw = has(gradle_root, "gradlew") and "./gradlew" or "gradle"
    return {
      { name = "Gradle: Run", icon = "", cwd = gradle_root, cmd = { gw, "run" } },
      { name = "Gradle: Test", icon = "", cwd = gradle_root, cmd = { gw, "test" } },
      { name = "Gradle: Build", icon = "", cwd = gradle_root, cmd = { gw, "build" } },
    }
  end
  return nil
end

-- Node / JS / TS (package.json) — build from its scripts.
local function detect_node()
  local root = find_root({ "package.json" })
  if not root then
    return nil
  end
  local ok, parsed = pcall(vim.fn.json_decode, read_file(root .. "/package.json"))
  local configs = {}
  if ok and type(parsed) == "table" and type(parsed.scripts) == "table" then
    local keys = vim.tbl_keys(parsed.scripts)
    table.sort(keys)
    for _, script in ipairs(keys) do
      table.insert(configs, {
        name = "npm: " .. script,
        icon = "",
        cwd = root,
        debug = script:match("dev") ~= nil or script:match("start") ~= nil,
        cmd = vim.split(pm_run(root, script), " ", { trimempty = true }),
      })
    end
  end
  if #configs == 0 then
    table.insert(configs, { name = "Node: index.js", icon = "", cwd = root, cmd = { "node", "." } })
  end
  return configs
end

local function detect_go()
  local root = find_root({ "go.mod" })
  if not root then
    return nil
  end
  return {
    { name = "Go: Run", icon = "", cwd = root, cmd = { "go", "run", "." } },
    { name = "Go: Test", icon = "", cwd = root, cmd = { "go", "test", "./..." } },
    { name = "Go: Build", icon = "", cwd = root, cmd = { "go", "build", "./..." } },
  }
end

local function detect_rust()
  local root = find_root({ "Cargo.toml" })
  if not root then
    return nil
  end
  return {
    { name = "Cargo: Run", icon = "", cwd = root, cmd = { "cargo", "run" } },
    { name = "Cargo: Test", icon = "", cwd = root, cmd = { "cargo", "test" } },
    { name = "Cargo: Build (release)", icon = "", cwd = root, cmd = { "cargo", "build", "--release" } },
  }
end

local function detect_dotnet()
  local start = base_dir()
  local proj = vim.fs.find(function(name)
    return name:match("%.csproj$") or name:match("%.sln$")
  end, { upward = true, path = start })[1]
  if not proj then
    return nil
  end
  local root = vim.fs.dirname(proj)
  return {
    { name = ".NET: Run", icon = "", cwd = root, cmd = { "dotnet", "run" } },
    { name = ".NET: Watch (Hot Reload)", icon = "", cwd = root, debug = true, cmd = { "dotnet", "watch" } },
    { name = ".NET: Test", icon = "", cwd = root, cmd = { "dotnet", "test" } },
  }
end

local function detect_python()
  local root = find_root({ "manage.py", "pyproject.toml", "requirements.txt", "app.py", "main.py" })
  if not root then
    return nil
  end
  local py = "python3"
  if vim.fn.isdirectory(root .. "/.venv") == 1 then
    py = root .. "/.venv/bin/python"
  elseif vim.fn.isdirectory(root .. "/venv") == 1 then
    py = root .. "/venv/bin/python"
  end
  if has(root, "manage.py") then
    return {
      { name = "Django: runserver", icon = "", cwd = root, cmd = { py, "manage.py", "runserver" } },
      { name = "Django: migrate", icon = "", cwd = root, cmd = { py, "manage.py", "migrate" } },
      { name = "Django: test", icon = "", cwd = root, cmd = { py, "manage.py", "test" } },
    }
  end
  local entry = has(root, "app.py") and "app.py" or (has(root, "main.py") and "main.py" or nil)
  local configs = {}
  if entry then
    table.insert(configs, { name = "Python: " .. entry, icon = "", cwd = root, cmd = { py, entry } })
  end
  table.insert(configs, { name = "Python: pytest", icon = "", cwd = root, cmd = { py, "-m", "pytest" } })
  return configs
end

-- Aggregate all detected configurations, Spring Boot & Angular first.
local function detect_all()
  local detectors = {
    detect_spring_boot,
    detect_angular,
    detect_jvm,
    detect_node,
    detect_go,
    detect_rust,
    detect_dotnet,
    detect_python,
  }
  local configs = {}
  for _, det in ipairs(detectors) do
    local list = det()
    if list then
      vim.list_extend(configs, list)
    end
  end
  return configs
end

-- --------------------------------------------------------------------------
-- Public actions
-- --------------------------------------------------------------------------

local function pick(configs, prompt, on_choice)
  if #configs == 0 then
    vim.notify("No run configuration detected for this project", vim.log.levels.WARN, { title = "Run" })
    return
  end
  if #configs == 1 then
    on_choice(configs[1])
    return
  end
  vim.ui.select(configs, {
    prompt = prompt or "  Run configuration:",
    format_item = function(c)
      return c.icon .. "  " .. c.name
    end,
  }, function(choice)
    if choice then
      on_choice(choice)
    end
  end)
end

-- Run: reuse the last configuration for this project if one exists, else pick.
function M.run()
  local root = find_root({
    "angular.json", "pom.xml", "build.gradle", "build.gradle.kts", "package.json",
    "go.mod", "Cargo.toml", "manage.py", ".git",
  })
  local remembered = root and M._last[root]
  if remembered then
    execute(remembered)
    return
  end
  pick(detect_all(), "  Run configuration:", execute)
end

-- Select (and run) a configuration, always showing the picker (Edit Configurations).
function M.select()
  pick(detect_all(), "  Select run configuration:", execute)
end

-- Rerun the last configuration without prompting.
function M.rerun()
  local last
  for _, cfg in pairs(M._last) do
    last = cfg
  end
  if last then
    execute(last)
  else
    M.run()
  end
end

-- Debug: pick among debug-capable configurations (falls back to run).
function M.debug()
  local all = detect_all()
  local debuggable = vim.tbl_filter(function(c)
    return c.debug == true
  end, all)
  if #debuggable == 0 then
    debuggable = all
  end
  pick(debuggable, "  Debug configuration:", function(cfg)
    execute(cfg)
    if cfg.name:find("Spring Boot") then
      vim.notify("JDWP server listening on :5005 — attach your debugger", vim.log.levels.INFO, { title = "Debug" })
    end
  end)
end

-- Stop the active run (overseer task or tracked terminal).
function M.stop()
  local stopped = false
  if M._last_task then
    pcall(function()
      M._last_task:stop()
    end)
    M._last_task = nil
    stopped = true
  end
  for root, j in pairs(M._jobs) do
    if j.job and vim.fn.jobwait({ j.job }, 0)[1] == -1 then
      pcall(vim.fn.jobstop, j.job)
      stopped = true
    end
    M._jobs[root] = nil
  end
  if stopped then
    vim.notify("  Stopped running application", vim.log.levels.INFO, { title = "Run" })
  else
    vim.notify("No running application to stop", vim.log.levels.WARN, { title = "Run" })
  end
end

return M
