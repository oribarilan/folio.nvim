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

  -- experimental features
  if config.options.experimental.comments then
    require('folio.experimental.comments').setup_commands()
  end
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

  vim.api.nvim_create_user_command('FolioNew', function(opts)
    M.new_document(opts.args ~= '' and opts.args or nil)
  end, { desc = 'Create new docx document', nargs = '?' })

  vim.api.nvim_create_user_command('FolioSaveAs', function(opts)
    if opts.args ~= '' then
      autocmds.save_as(opts.args)
    else
      vim.ui.input({ prompt = 'Save as (.docx): ' }, function(input)
        if not input or input == '' then return end
        autocmds.save_as(input)
      end)
    end
  end, { desc = 'Save document to new file', nargs = '?' })
end

---@param filename? string
function M.new_document(filename)
  local locations = config.options.locations
  local include_cwd = config.options.locations_include_cwd

  -- build picker items
  local items = {}
  if include_cwd then
    table.insert(items, { name = 'Current Dir', path = vim.fn.getcwd() })
  end
  for _, loc in ipairs(locations) do
    table.insert(items, { name = loc.name, path = vim.fn.expand(loc.path) })
  end

  -- nothing to pick from
  if #items == 0 then
    vim.notify('folio: no locations configured', vim.log.levels.ERROR)
    return
  end

  -- skip picker if only cwd
  if #items == 1 and items[1].name == 'Current Dir' then
    M._create_document(items[1].path, filename)
    return
  end

  vim.ui.select(items, {
    prompt = 'Select location:',
    format_item = function(item)
      return item.name .. ' (' .. item.path .. ')'
    end,
  }, function(choice)
    if not choice then return end
    M._create_document(choice.path, filename)
  end)
end

---@param dir string
---@param filename? string
function M._create_document(dir, filename)
  if filename then
    M._open_new_document(dir, filename)
    return
  end

  vim.ui.input({ prompt = 'Filename (.docx): ' }, function(input)
    if not input or input == '' then return end
    M._open_new_document(dir, input)
  end)
end

---@param dir string
---@param filename string
function M._open_new_document(dir, filename)
  if not filename:match('%.docx$') then
    filename = filename .. '.docx'
  end

  local path = dir .. '/' .. filename
  if vim.fn.filereadable(path) == 1 then
    vim.notify('folio: file already exists', vim.log.levels.WARN)
    return
  end

  vim.cmd.edit(path)
end

return M
