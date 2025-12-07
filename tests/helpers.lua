local M = {}

---mock io.popen for testing pandoc calls
---@param output string output to return from read()
---@param exit_ok boolean|nil whether close() returns truthy
---@return fun() restore function to reset io.popen
---@return fun():string? get_cmd function to retrieve captured command
function M.mock_popen(output, exit_ok)
  local original = io.popen
  local captured_cmd
  io.popen = function(cmd)
    captured_cmd = cmd
    return {
      read = function(_, fmt)
        if fmt == '*a' or fmt == 'a' then return output end
        if fmt == '*l' or fmt == 'l' or fmt == nil then
          return output and output:match('[^\n]*')
        end
        return output
      end,
      close = function() return exit_ok end,
    }
  end
  return function() io.popen = original end, function() return captured_cmd end
end

---capture vim.notify calls
---@return fun() restore function
---@return fun():table[] get_notifications function
function M.mock_notify()
  local original = vim.notify
  local notifications = {}
  vim.notify = function(msg, level, opts)
    table.insert(notifications, { msg = msg, level = level, opts = opts })
  end
  return function() vim.notify = original end, function() return notifications end
end

---reset module state by clearing from package.loaded
---@param name string module name
function M.reset_module(name)
  package.loaded[name] = nil
end

---reset all folio modules
function M.reset_folio()
  M.reset_module('folio')
  M.reset_module('folio.config')
  M.reset_module('folio.pandoc')
  M.reset_module('folio.autocmds')
  M.reset_module('folio.health')
  M.reset_module('folio.experimental.comments')
end

return M
