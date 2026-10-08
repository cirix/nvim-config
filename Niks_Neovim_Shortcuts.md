# Nik's Neovim Shortcuts

A reference for the custom keymaps in this Neovim configuration (LazyVim-based).

- **Leader key:** `<Space>`
- **Localleader:** project/file-type specific
- Many shortcuts below are **custom additions**; standard LazyVim defaults still apply on top of these.
- Notation: `<leader>` = Space, `<C-x>` = Ctrl+x, `<S-x>` = Shift+x, `<M-x>` = Alt+x.

---

## 🏃 Run / Debug (IntelliJ-style)

Framework-aware run configurations (Spring Boot, Angular, Maven/Gradle, Node, Go, Rust, .NET, Python). Output appears in a bottom **Run panel** (overseer). The active configuration is remembered per project.

| Shortcut | IntelliJ alias | Action |
|----------|----------------|--------|
| `<leader>rr` | `Shift+F10`     | Run (last / active configuration) |
| `<leader>rs` | `Alt+Shift+F10` | Select a run configuration and run it |
| `<leader>rd` | `Shift+F9`      | Debug (debug-capable configurations) |
| `<leader>rx` | `Ctrl+F2`       | Stop the running application |
| `<leader>rc` | `Ctrl+F5`       | Rerun the last configuration |
| `<leader>ru` | —               | Toggle the Run output panel |

**Detected configurations include:**

- **Spring Boot:** Run, Debug (JDWP `:5005`), Test, Package, Clean — auto-detects Maven/Gradle and `./mvnw` / `./gradlew` wrappers.
- **Angular:** Serve, Serve + Open Browser, Debug, Build, Build (prod), Test, Lint, E2E — via project-local `npx ng`.
- **Maven / Gradle (plain JVM):** Run/exec, Test, Package, Build, Clean Install.
- **Node / JS / TS:** every script from `package.json`.
- **Go:** Run, Test, Build · **Rust:** Run, Test, Build (release).
- **.NET:** Run, Watch (hot reload), Test · **Python/Django:** runserver, migrate, test, pytest.

---

## 🗂️ Workspace / Multiple Projects

Keep several project roots in one Neovim window. Each project opens in its own **tab** with a tab-local working directory (like IntelliJ modules). Persisted in `.nvim-workspace.json`.

| Shortcut | Action |
|----------|--------|
| `<leader>pw` | Open the Workspace menu |
| `<leader>pa` | Add an existing project (folder on disk) |
| `<leader>pn` | Create a new project (bootstrapper) and register it |
| `<leader>ps` | Switch to a project (opens/focuses its tab) |
| `<leader>pr` | Remove a project from the workspace |
| `<leader>pl` | List all workspace projects |

---

## 📦 Project Bootstrap & Code Runner

| Shortcut | Action |
|----------|--------|
| `<leader>P`  | Project Bootstrap — scaffold a new project from many frameworks |
| `<leader>ce` | Execute Code — run the current file based on its filetype |

`:NpmRun [script]` — run an npm/pnpm/yarn/bun script from the nearest `package.json` (with `<Tab>` completion).

---

## 🧭 General Editing

| Shortcut | Action |
|----------|--------|
| `<leader>y`  | Yank all text in the buffer |
| `<leader>bR` | Remove (delete) all text in the buffer |
| `<leader>bs` | Save with root (SudaWrite) |

---

## 🗔 Tabs

| Shortcut | Action |
|----------|--------|
| `<Left>`  | Go to previous tab |
| `<Right>` | Go to next tab |
| `<Up>`    | New tab |
| `<Down>`  | Close tab |

---

## 🪟 Window Navigation (Tmux-aware)

Moves between Neovim splits; falls back to Tmux panes at the edges.

| Shortcut | Action |
|----------|--------|
| `<C-h>` | Move to the left window / Tmux pane |
| `<C-j>` | Move to the window / Tmux pane below |
| `<C-k>` | Move to the window / Tmux pane above |
| `<C-l>` | Move to the right window / Tmux pane |

---

## 🎨 UI

| Shortcut | Action |
|----------|--------|
| `<leader>uC` | Colorscheme picker |

---

## 💤 Lazy (Plugin Manager)

| Shortcut | Action |
|----------|--------|
| `<leader>lh` | Lazy Home |
| `<leader>le` | Lazy Extras |
| `<leader>ls` | Lazy Sync |
| `<leader>lu` | Lazy Update |
| `<leader>lL` | Lazy Log |
| `<leader>lc` | Lazy Clean |
| `<leader>lp` | Lazy Profile |
| `<leader>li` | Lazy Install |
| `<leader>ll` | Load a plugin (prompts for name) |
| `<leader>lH` | Lazy Help |
| `<leader>ld` | Lazy Debug |

---

## ☕ Java (java-creator + Spring)

| Shortcut | Action |
|----------|--------|
| `<leader>cJn` | New Java file |
| `<leader>cJc` | New class |
| `<leader>cJi` | New interface |
| `<leader>cJe` | New enum |
| `<leader>cJr` | New record |
| `<leader>cJa` | New abstract class |
| `<leader>cJd` | Add Spring Boot dependency |

> Note: the Run Manager (`<leader>rr`) also runs/debugs Spring Boot apps (Run, Debug `:5005`, Test, Package, Clean).

---

## 🅰️ Angular

Angular has no dedicated `<leader>` group — use the **Run Manager**:

| Shortcut | Action |
|----------|--------|
| `<leader>rr` / `<leader>rs` | Serve, Build, Test, Lint, E2E, Debug (pick configuration) |

Requires the Angular CLI (`ng`) available on `PATH` or installed locally in the project (resolved via `npx`).

---

## 🟣 .NET (easy-dotnet)

| Shortcut | Action |
|----------|--------|
| `<leader>cDb`  | Build project |
| `<leader>cDr`  | Run project |
| `<leader>cDw`  | Run with watch |
| `<leader>cDt`  | Run tests |
| `<leader>cDc`  | Clean project |
| `<leader>cDR`  | Restore packages |
| `<leader>cDn`  | New project |
| `<leader>cDP`  | Project view |
| `<leader>cDg`  | Check health |
| `<leader>cDd`  | EF Database Update |
| `<leader>cDdD` | EF Database Drop |
| `<leader>cDma` | EF Add Migration |
| `<leader>cDmr` | EF Remove Migration |
| `<leader>cDml` | EF List Migrations |
| `<leader>cDlr` | Restart LSP |
| `<leader>cDls` | Start LSP |
| `<leader>cDlx` | Stop LSP |
| `<leader>cDpo` | Check outdated packages |
| `<leader>cDpp` | Pack project |
| `<leader>cDpP` | Push package |
| `<leader>cDdS` | Diagnostics |
| `<leader>cDde` | Diagnostic errors |
| `<leader>cDdw` | Diagnostic warnings |

---

## 🐘 Laravel

| Shortcut | Action |
|----------|--------|
| `<leader>cLl` | Open Laravel picker |
| `<leader>cLa` | Open Artisan picker |
| `<leader>cLt` | Open Actions picker |
| `<leader>cLr` | Open Routes picker |
| `<leader>cLh` | Open documentation |
| `<leader>cLm` | Open Make picker |
| `<leader>cLc` | Open Commands picker |
| `<leader>cLo` | Open Command Center |
| `<leader>cLp` | Open Resources picker |

---

## 🌐 Live Preview

| Shortcut | Action |
|----------|--------|
| `<leader>blp` | Start Live Preview |
| `<leader>bls` | Stop Live Preview |
| `<leader>blP` | Pick Live Preview |

---

## which-key Groups

Press the group prefix and wait to see available options:

| Prefix | Group |
|--------|-------|
| `<leader>r` | Run/Debug |
| `<leader>p` | Projects/Workspace |
| `<leader>l` | Lazy |
| `<leader>cJ` | Java |
| `<leader>cD` | .NET |
| `<leader>cL` | Laravel |
| `<leader>bl` | Live Preview |
| `<leader>a` | AI |

---

_Generated for @cirix · config: `~/.config/nvim` (LazyVim)_
