local config = require('folio.config')
local pandoc = require('folio.pandoc')
local autocmds = require('folio.autocmds')

local M = {}

---@param opts? FolioConfig
function M.setup(opts)
  config.setup(opts)

  -- warn early if pandoc isn't available
  if not pandoc.check() then
    vim.notify(
      'folio: pandoc not found, plugin will not work\n' ..
      'Install from https://pandoc.org/installing.html',
      vim.log.levels.WARN
    )
  end

  autocmds.setup()
  autocmds.setup_cleanup()
  M._create_commands()
end

function M._create_commands()
  vim.api.nvim_create_user_command('FolioCheck', function()
    local ok, info = pandoc.check()
    if ok then
      vim.notify('folio: ' .. info, vim.log.levels.INFO)
    else
      vim.notify('folio: pandoc not found', vim.log.levels.ERROR)
    end
  end, { desc = 'Check pandoc installation' })

  vim.api.nvim_create_user_command('FolioInfo', function()
    local buf = vim.api.nvim_get_current_buf()
    local path = autocmds.buffer_paths[buf]
    if path then
      vim.notify('folio: ' .. path, vim.log.levels.INFO)
    else
      vim.notify('folio: not a docx buffer', vim.log.levels.WARN)
    end
  end, { desc = 'Show document path' })

  vim.api.nvim_create_user_command('FolioReload', function()
    autocmds.reload()
  end, { desc = 'Reload from disk' })
end

return M
