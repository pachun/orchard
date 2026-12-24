-- Run with `rex do`. Types a command into another pane of the tab
-- Neovim is in: the first one sitting at a shell prompt in the same
-- directory, which is where a test run is wanted. Returns "ran", or
-- "no idle pane". args: command, directory, block (the pane Neovim is in).
local args = rex.args

local terminal = "com.superlogical.terminal"
local enter = "\r"
local shells = { zsh = true, bash = true, fish = true, sh = true }

local function panesInTheTabOf(blockId)
  local view = rex.session.view{}
  for _, window in ipairs(view and view.windows or {}) do
    local panes, holdsTheBlock = {}, false
    for _, layer in ipairs(window.layers or {}) do
      for _, block in ipairs(layer.blocks or {}) do
        if block.block_id == blockId then
          holdsTheBlock = true
        elseif block.creator_name == terminal then
          panes[#panes + 1] = block.block_id
        end
      end
    end
    if holdsTheBlock then
      return panes
    end
  end
  return {}
end

local function isAtAShellPromptIn(blockId, directory)
  local processes = rex.block.call(terminal, "process", { block_id = blockId })
  local inFront = processes and processes.foreground
  return inFront ~= nil and shells[inFront.name] == true and inFront.cwd == directory
end

for _, blockId in ipairs(panesInTheTabOf(args.block)) do
  if isAtAShellPromptIn(blockId, args.directory) then
    rex.block.call(terminal, "write", {
      block_id = blockId,
      data = args.command .. enter,
    })
    return "ran"
  end
end
return "no idle pane"
