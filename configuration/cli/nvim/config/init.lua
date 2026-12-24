-- Set <leader> before lazy.nvim loads. Plugin specs that declare keymaps
-- via `keys = { "<leader>x" }` resolve the leader at load time, so a late
-- assignment leaves them bound to the default `\` instead of space.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Bootstrap lazy.nvim. Clones it on first run if missing, then prepends
-- it to the runtimepath so `require("lazy")` resolves below.
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local out = vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "--branch=stable",
    "https://github.com/folke/lazy.nvim.git",
    lazypath,
  })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Loads every spec under lua/plugins/. Add new plugins by dropping a
-- file in there that returns a lazy.nvim spec table.
require("lazy").setup("plugins")

-- Hybrid line numbers: absolute on the cursor line, relative on every
-- other line — gives `5j`/`12k` distance counts at a glance without
-- losing the real line number when you need it (jumping to errors,
-- copying refs, etc.).
vim.opt.number = true
vim.opt.relativenumber = true

-- Indentation: 2 spaces, no real tabs. Default nvim is 8-column hard
-- tabs, which makes auto-indent dump a wall of whitespace on every
-- newline in TS/JS/etc. nvim 0.10+ honors `.editorconfig` and LSP
-- formatter settings on top of these, so per-project overrides still
-- win for projects that pin a different width.
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.softtabstop = 2
vim.opt.tabstop = 2

-- y/p use the system clipboard ("+" register) by default. Without this,
-- p pastes nvim's internal yank register and ghostty's copy goes
-- nowhere nvim can see. Backed by wl-copy/wl-paste on Wayland.
vim.opt.clipboard:append("unnamedplus")

local function over_ssh()
  return vim.env.SSH_TTY ~= nil
end

if over_ssh() then
  local through_the_terminal = require("vim.ui.clipboard.osc52")

  local function what_was_last_yanked_here()
    return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
  end

  vim.g.clipboard = {
    name = "the clipboard of the machine the terminal runs on",
    copy = {
      ["+"] = through_the_terminal.copy("+"),
      ["*"] = through_the_terminal.copy("*"),
    },
    paste = {
      ["+"] = what_was_last_yanked_here,
      ["*"] = what_was_last_yanked_here,
    },
  }
end

-- Never remember files under ~/icloud. It is an sshfs automount to the
-- mac mini, so merely stat-ing a path there can block for as long as the
-- ssh connection takes to come up or time out. Telescope's recent-files
-- picker stats every remembered file before it filters to the cwd, so a
-- single remembered iCloud file freezes the editor. The shada "r" flag
-- marks a path prefix as removable media: no marks, and so no recent-file
-- entries, are stored for anything beneath it.
local neverRememberFilesUnder = "r"
vim.opt.shada:append(neverRememberFilesUnder .. vim.env.HOME .. "/icloud")

-- No sign column. Diagnostic indication happens via line-number
-- highlighting (numhl below) instead, so the gutter stays as narrow
-- as just the line numbers.
vim.opt.signcolumn = "no"

-- Minimum width of the line number column. Default 4 leaves a wad of
-- empty space to the left of short line numbers ("   1" rather than "1").
-- 2 is enough room for a 2-digit relative number — nvim auto-expands if
-- the absolute number outgrows it on bigger files.
vim.opt.numberwidth = 2

-- Hide nvim's intro splash ("VIM - Vi IMproved", version, donate
-- prompt) so empty-buffer startup is blank.
vim.opt.shortmess:append("I")

-- Hide the "~" markers that vim draws on every line past end-of-file.
-- Default fillchars eob="~" — purely decorative, no functional value.
-- Setting to space makes those lines render blank.
vim.opt.fillchars:append({ eob = " " })

-- Diagnostics: color the line number itself by severity (numhl) instead
-- of placing a sign in a dedicated column. Same visual cue, no extra
-- gutter cell. <leader>d still pops the full text on demand.
vim.diagnostic.config({
  virtual_text = false,
  underline = false,
  update_in_insert = false,
  signs = {
    numhl = {
      [vim.diagnostic.severity.ERROR] = "DiagnosticSignError",
      [vim.diagnostic.severity.WARN] = "DiagnosticSignWarn",
      [vim.diagnostic.severity.INFO] = "DiagnosticSignInfo",
      [vim.diagnostic.severity.HINT] = "DiagnosticSignHint",
    },
  },
  float = {
    border = "rounded",
    header = "",
  },
})

-- Source the active orchard-themes nvim partial. Every colorscheme
-- plugin loads eagerly via lazy with priority=1000; this file just
-- runs the `:colorscheme` call (and any per-theme background
-- setting). set-theme(1) repoints the symlink and tells
-- running nvim instances to re-luafile this path, so open windows
-- update in place when you switch themes.
local active_theme = vim.fn.expand("~/.config/orchard-themes/active/nvim.lua")
if vim.fn.filereadable(active_theme) == 1 then
  dofile(active_theme)
end

-- That is this machine's theme; the screen may be another machine's.
require("theme_of_the_screen")

-- All keymaps live in lua/keymaps.lua so there's one place to look.
require("keymaps")
require("autocmds")
require("commands")
