-- :TestNearest / :TestFile / :TestSuite. Keymaps in lua/keymaps.lua.
--
-- Custom strategy: when invoked, find a sibling pane (tmux's, or Rex's
-- in a Rex session) that's idle (running zsh, not a command) and in the
-- same cwd, then type the test command there. Result: the test runs in a visible side pane
-- without taking over the nvim window. Falls back to a notice if no
-- matching pane exists.
return {
  "vim-test/vim-test",
  config = function()
    local function tmux_panes()
      return vim.fn.systemlist(
        "tmux list-panes -F '#{pane_index} #{pane_pid} #{pane_current_command} #{pane_current_path}'"
      )
    end

    local function first_idle_pane_in_cwd()
      local cwd = vim.fn.getcwd()
      for _, line in ipairs(tmux_panes()) do
        local index, _, command, path = line:match("^(%d+) (%d+) ([%w%p]*) (.+)$")
        if command == "zsh" and path == cwd then
          return index
        end
      end
      return nil
    end

    local function send_to_tmux_pane(cmd_str)
      local pane = first_idle_pane_in_cwd()
      if not pane then
        print("vim-test: no idle tmux pane in " .. vim.fn.getcwd())
        return
      end
      vim.fn.system("tmux send-keys -t " .. pane .. " " .. vim.fn.shellescape(cmd_str) .. " C-m")
    end

    -- In a Rex session the panes are Rex's. Which one is idle and in this
    -- directory is the server's to say, so a script run there picks it.
    local run_in_an_idle_rex_pane = vim.fn.stdpath("config") .. "/rex/run-in-an-idle-pane.lua"

    local function send_to_rex_pane(cmd_str)
      local what_to_run = vim.json.encode({
        command = cmd_str,
        directory = vim.fn.getcwd(),
        block = vim.env.REX_BLOCK,
      })
      vim.system(
        { "rex", "do", run_in_an_idle_rex_pane, "--args", what_to_run, "--json" },
        { text = true },
        vim.schedule_wrap(function(finished)
          if not (finished.stdout or ""):find("ran", 1, true) then
            print("vim-test: no idle Rex pane in " .. vim.fn.getcwd())
          end
        end)
      )
    end

    local function is_in_rex_without_tmux()
      return vim.env.REX_BLOCK ~= nil and vim.env.TMUX == nil
    end

    local function send_to_pane(cmd_str)
      if is_in_rex_without_tmux() then
        send_to_rex_pane(cmd_str)
      else
        send_to_tmux_pane(cmd_str)
      end
    end

    -- vim-test's jest runner escapes the regex metacharacters ( ) [ ] twice
    -- (test#base#escape_regex, then again in build_position), so a test name
    -- like `foo()` reaches jest's -t as `foo\\(\\)` and matches nothing.
    -- Collapse the redundant backslash so -t stays a valid regex.
    local function unescape_double_escaped_metachars(cmd_str)
      return (cmd_str:gsub("\\\\([%(%)%[%]])", "\\%1"))
    end

    -- vitest matches -t against a test's full name, which joins the
    -- enclosing describe names and the test name with " > ", while
    -- vim-test joins them with a plain space. Let each space in the
    -- pattern match either separator so the nearest test is found
    -- rather than skipped.
    -- The name is shell-quoted, so a quote inside it arrives as '\'' and
    -- would otherwise read as the end of the pattern.
    local function accept_vitest_name_separator(cmd_str)
      local quote_inside_name = "'\\''"
      local placeholder = "\1"
      local before, pattern, after =
        cmd_str:gsub(quote_inside_name, placeholder):match("^(.-vitest run %-t ')(.-)('.*)$")
      if pattern then
        return ((before .. pattern:gsub(" ", "( > | )") .. after):gsub(placeholder, quote_inside_name))
      end
      return cmd_str
    end

    vim.g["test#custom_strategies"] = {
      send_to_an_idle_pane = function(cmd)
        local cmd_str = type(cmd) == "table" and table.concat(cmd, " ") or cmd
        send_to_pane(accept_vitest_name_separator(unescape_double_escaped_metachars(cmd_str)))
      end,
    }
    vim.g["test#strategy"] = "send_to_an_idle_pane"
  end,
}
