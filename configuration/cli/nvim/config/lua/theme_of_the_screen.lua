-- Neovim wears the theme of the screen it is drawn on, which is not
-- always this machine's: over ssh or in a Rex session the terminal
-- belongs to whichever machine is looking, and its colors are that
-- machine's theme. A terminal can be asked for its background color, and
-- every orchard theme has a different one, so the answer names the theme.
-- A terminal that does not answer, or whose background is no orchard
-- theme's, leaves this machine's active theme in place.
local M = {}

local themesFolder = vim.fn.expand("~/.config/orchard-themes")
local askForTheBackgroundColor = "\027]11;?\027\\"

M.folder = vim.uv.fs_realpath(themesFolder .. "/active") or (themesFolder .. "/active")

local function backgroundOf(themeFolder)
  local palette = io.open(themeFolder .. "/palette", "r")
  if not palette then
    return nil
  end
  for line in palette:lines() do
    local color = line:match("^%s*background%s*=%s*(#%x%x%x%x%x%x)")
    if color then
      palette:close()
      return color:lower()
    end
  end
  palette:close()
  return nil
end

local function themeWithBackground(color)
  for name, kind in vim.fs.dir(themesFolder) do
    local folder = themesFolder .. "/" .. name
    if kind == "directory" and backgroundOf(folder) == color then
      return folder
    end
  end
  return nil
end

-- The answer gives each channel as up to four hex digits
-- (rgb:2828/2828/2828); the leading two are the color as themes write it.
local function colorInAnAnswer(sequence)
  local red, green, blue = sequence:match("%]11;rgb:(%x%x)%x*/(%x%x)%x*/(%x%x)")
  if not red then
    return nil
  end
  return ("#" .. red .. green .. blue):lower()
end

local function wear(themeFolder)
  if themeFolder == M.folder then
    return
  end
  M.folder = themeFolder
  dofile(themeFolder .. "/nvim.lua")
end

function M.ask()
  vim.api.nvim_ui_send(askForTheBackgroundColor)
end

-- set-theme calls this in every running Neovim after switching this
-- machine's theme. A Neovim shown on this machine's screen is asked
-- again and gets the same answer; one shown elsewhere goes back to that
-- screen's theme.
function M.follow_this_machine()
  M.folder = vim.uv.fs_realpath(themesFolder .. "/active") or M.folder
  dofile(M.folder .. "/nvim.lua")
  M.ask()
end

vim.api.nvim_create_autocmd("TermResponse", {
  desc = "wear the theme of the screen Neovim is drawn on",
  callback = function(args)
    local color = colorInAnAnswer(args.data.sequence or "")
    local themeFolder = color and themeWithBackground(color)
    if themeFolder then
      wear(themeFolder)
    end
  end,
})

-- The screen can change under a running Neovim: its machine switches
-- theme, or another machine attaches to the session.
vim.api.nvim_create_autocmd({ "UIEnter", "FocusGained", "VimResume", "VimResized" }, {
  desc = "ask the screen which theme it is in",
  callback = M.ask,
})

return M
