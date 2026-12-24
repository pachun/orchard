-- Seamless Ctrl-h/j/k/l navigation between nvim splits and the panes
-- around nvim.
--
-- Under tmux that is christoomey/vim-tmux-navigator, paired with the
-- `is_vim` ps-detection block in tmux.conf, which forwards Ctrl-hjkl into
-- nvim when nvim is the focused pane.
--
-- In a Rex session there is no tmux to hand the key back to, so the
-- plugin's keys would stop at nvim's last split. There the keys are ours:
-- move to the split in that direction, and when there is none, ask Rex to
-- focus the pane beyond. Rex's own keys forward Ctrl-hjkl into nvim the
-- way tmux.conf does (move_between_panes in the rex feature's init.lua).
local function is_in_rex_without_tmux()
  return vim.env.REX_BLOCK ~= nil and vim.env.TMUX == nil
end

local directions = {
  { key = "<C-h>", split = "h", pane = "left" },
  { key = "<C-j>", split = "j", pane = "down" },
  { key = "<C-k>", split = "k", pane = "up" },
  { key = "<C-l>", split = "l", pane = "right" },
}

local function move_to_the_split_or_the_rex_pane(direction)
  return function()
    local split_before = vim.api.nvim_get_current_win()
    vim.cmd("wincmd " .. direction.split)
    local was_the_last_split = vim.api.nvim_get_current_win() == split_before
    if was_the_last_split then
      vim.system({ "rex", "focus", direction.pane })
    end
  end
end

return {
  "christoomey/vim-tmux-navigator",
  init = function()
    if not is_in_rex_without_tmux() then
      return
    end
    vim.g.tmux_navigator_no_mappings = 1
    for _, direction in ipairs(directions) do
      vim.keymap.set("n", direction.key, move_to_the_split_or_the_rex_pane(direction), {
        desc = "Move to the split or Rex pane to the " .. direction.pane,
      })
    end
  end,
}
