-- The keys tmux answers to here (cli/tmux/config/tmux.conf), doing the
-- same things in Rex: Ctrl+A, then a key. Everything custom is an action
-- rather than a function bound to a key, because Rex Rune only carries
-- this machine's actions, not its functions, into sessions on another
-- machine.

local terminal = "com.superlogical.terminal"
local shell = terminal .. ".shell"
local prefix = "ctrl+a>"

local function shellIn(directory)
  return rex.layout.block({ flavor = shell, options = { cwd = directory } })
end

-- A shell only reports its directory to the terminal when it is set up
-- to; the directory of the program in front is known either way.
local function directoryOfThePaneYouAreIn(ctx)
  local reported = rex.block.call(terminal, "pwd", { block_id = ctx.block_id })
  if reported and reported.pwd then
    return reported.pwd
  end
  local processes = rex.block.call(terminal, "process", { block_id = ctx.block_id })
  local inFront = processes and (processes.foreground or processes.child)
  return inFront and inFront.cwd
end

local function failIfRefused(result, refusal)
  if result == nil then
    error(refusal, 0)
  end
  return result
end

rex.action({
  name = "new_tab_here",
  title = "New Tab in This Directory",
  run = function(ctx)
    failIfRefused(rex.session.new_window({
      layout = shellIn(directoryOfThePaneYouAreIn(ctx)),
    }))
  end,
})

local shareLeftToThePaneAboveASmallSplit = 0.8

rex.action({
  name = "split_here",
  title = "Split in This Directory",
  args = { direction = "string", share_kept = "number?" },
  run = function(ctx, args)
    failIfRefused(rex.session.new_split({
      anchor_id = ctx.block_id,
      direction = args.direction,
      side = "after",
      ratio = args.share_kept,
      focus = true,
      layout = shellIn(directoryOfThePaneYouAreIn(ctx)),
    }))
  end,
})

-- Neovim has splits of its own and moves between them with the same
-- keys, and gitspine moves through its staged and unstaged files with
-- them, so while either is in front the key is its to handle.
local programsThatUseTheseKeys = { "^n?vim$", "^n?vimdiff$", "^gitspine$" }

local function aProgramThatUsesTheseKeysIsInFront(ctx)
  local processes = rex.block.call(terminal, "process", { block_id = ctx.block_id })
  local inFront = processes and processes.foreground and processes.foreground.name or ""
  for _, name in ipairs(programsThatUseTheseKeys) do
    if inFront:match(name) then
      return true
    end
  end
  return false
end

-- What a terminal sends a program for Ctrl+H, Ctrl+J, Ctrl+K and Ctrl+L.
local whatTheKeySends = { left = "\8", down = "\10", up = "\11", right = "\12" }

rex.action({
  name = "move_between_panes",
  title = "Move to the Pane in a Direction",
  args = { direction = "string" },
  run = function(ctx, args)
    if aProgramThatUsesTheseKeysIsInFront(ctx) then
      rex.block.call(terminal, "write", {
        block_id = ctx.block_id,
        data = whatTheKeySends[args.direction],
      })
    else
      rex.session.focus_direction({ direction = args.direction })
    end
  end,
})

-- Every session is listed and narrowed as you type; Down and Enter go to
-- one. A typed name goes to the session of that name, or makes it when
-- there is none, which is how tmux's session prompt worked here.
local function everySessionAsAChoice(ctx)
  local listed = rex.call("session.list", {})
  local choices = {}
  for _, session in ipairs(listed and listed.sessions or {}) do
    choices[#choices + 1] = {
      id = session.session_id,
      title = session.label,
      icon = "terminal",
      detail = session.session_id == ctx.session_id and "here" or nil,
    }
  end
  return choices
end

local function typedAName(choice)
  return type(choice) == "table"
end

-- Enter sends what was typed rather than the row it narrowed the list
-- to, so a session's whole name, typed in any case, has to be matched
-- here or it would make a second session of the same name.
local function sessionNamed(name)
  local listed = rex.call("session.list", {})
  for _, session in ipairs(listed and listed.sessions or {}) do
    if session.label:lower() == name:lower() then
      return session.session_id
    end
  end
  return nil
end

rex.action({
  name = "go_to_session",
  title = "Go to a Session, Shown to Everyone Attached",
  run = function(ctx)
    local choice = rex.ui.pick({
      title = "Session",
      placeholder = "A session, or a name for a new one",
      items = everySessionAsAChoice(ctx),
      allow_other = true,
    })
    if choice == nil then
      return
    end
    local sessionId = choice
    if typedAName(choice) then
      if choice.text == "" then
        return
      end
      sessionId = sessionNamed(choice.text)
        or failIfRefused(rex.call("session.create", {
          label = choice.text,
          windows = { { layout = shellIn(directoryOfThePaneYouAreIn(ctx)) } },
        })).session_id
    end
    rex.client.queue("session.select", { session_id = sessionId })
  end,
})

rex.action({
  name = "reload_keys",
  title = "Reload This Configuration",
  run = function()
    rex.exec({ "rex", "config", "reload" })
  end,
})

rex.bind(prefix .. "c", "new_tab_here")
rex.bind(prefix .. "ctrl+h", "client.tab.previous")
rex.bind(prefix .. "ctrl+l", "client.tab.next")
rex.bind(prefix .. "o", "client.tab.move", { direction = "left" })
rex.bind(prefix .. "p", "client.tab.move", { direction = "right" })

-- | and _ on a US layout
rex.bind(prefix .. "shift+\\", "split_here", { direction = "horizontal" })
rex.bind(prefix .. "shift+-", "split_here", { direction = "vertical" })
rex.bind(prefix .. "ctrl+t", "split_here", {
  direction = "vertical",
  share_kept = shareLeftToThePaneAboveASmallSplit,
})

-- + on a US layout
rex.bind(prefix .. "shift+=", "pane.zoom")

rex.bind("ctrl+h", "move_between_panes", { direction = "left" })
rex.bind("ctrl+j", "move_between_panes", { direction = "down" })
rex.bind("ctrl+k", "move_between_panes", { direction = "up" })
rex.bind("ctrl+l", "move_between_panes", { direction = "right" })

-- Two ways to change session. The first is the app's own switcher: it
-- narrows as you type, goes to the nearest match on Enter and offers to
-- make a session of a new name, but only the app that asked sees it.
-- The second is asked by the server, so everyone attached sees it too,
-- which is the one to use when working alongside someone.
rex.bind(prefix .. "t", "session.switch")
rex.bind(prefix .. "s", "go_to_session")

-- r renames the session. ( and ) step to the session before and after,
-- which are tmux's own keys for it.
rex.bind(prefix .. "r", "session.rename")
rex.bind(prefix .. "shift+9", "session.previous")
rex.bind(prefix .. "shift+0", "session.next")

-- Copy, paste and undo on the key beside the space bar, as in every
-- other app. Orchard's desktop sends Super+C, Super+V and Super+Z to
-- Rex Rune as the Ctrl keys, because those are all its own text fields
-- know. In a pane those arrive here, where they copy, paste and (having
-- nothing to undo) do nothing. A Ctrl key that was really typed arrives
-- as the chord with Alt and Shift, and the program gets the real key:
-- Ctrl+C still interrupts, Ctrl+V still starts Neovim's block selection,
-- Ctrl+Z still suspends. See the xremap feature for the other half.
rex.action({
  name = "nothing",
  title = "Do Nothing",
  run = function() end,
})

rex.bind("ctrl+c", "pane.copy")
rex.bind("ctrl+v", "pane.paste")
rex.bind("ctrl+z", "nothing")

for _, letter in ipairs({ "c", "v", "z" }) do
  rex.bind("ctrl+alt+shift+" .. letter, "pane.send_key", { key = "ctrl+" .. letter })
end

-- The sidebar maps every machine, its sessions and their tabs. It slides
-- out from the left as Neovim's file browser does on Space e f, so it
-- has that key's last letter.
rex.bind(prefix .. "f", "client.sidebar.toggle")
rex.bind(prefix .. "shift+r", "reload_keys")

-- Ctrl+A now starts every sequence above and no longer reaches the
-- terminal by itself; twice sends one, for the start of a shell line.
rex.bind(prefix .. "ctrl+a", "pane.send_key", { key = "ctrl+a" })
