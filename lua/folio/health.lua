local M = {}

function M.check()
  vim.health.start('folio.nvim')

  -- neovim version
  local v = vim.version()
  if v.major == 0 and v.minor < 8 then
    vim.health.error('Neovim 0.8+ required (you have ' .. tostring(v) .. ')')
  else
    vim.health.ok('Neovim ' .. tostring(v))
  end

  -- pandoc
  local pandoc = require('folio.pandoc')
  local ok, info = pandoc.check()
  if ok then
    vim.health.ok(info)
  else
    vim.health.error('pandoc not found', {
      'brew install pandoc',
      'apt install pandoc',
      'https://pandoc.org/installing.html',
    })
  end

  -- plugin loaded?
  local config = require('folio.config')
  if config.options then
    vim.health.ok('plugin configured')
  else
    vim.health.warn("setup() not called yet")
  end

  -- zip.vim conflict
  if vim.g.loaded_zipPlugin then
    local ext = vim.g.zipPlugin_ext or ''
    if ext:match('%.docx') then
      vim.health.warn('zip.vim still handles .docx - try restarting nvim')
    else
      vim.health.ok('zip.vim not conflicting')
    end
  else
    vim.health.ok('zip.vim disabled for docx')
  end
end

return M
