local M = {}

local config = require('folio.config')

---@return boolean ok
---@return string? version_or_error
function M.check()
  local handle = io.popen(config.options.pandoc_path .. ' --version 2>&1')
  if not handle then
    return false, 'failed to run pandoc'
  end

  local output = handle:read('*a')
  local ok = handle:close()

  if ok and output:match('pandoc') then
    return true, output:match('pandoc [^\n]+')
  end
  return false, 'pandoc not found'
end

---@param docx_path string
---@param media_dir? string directory to extract images to
---@return string? markdown
---@return string? err
function M.docx_to_markdown(docx_path, media_dir)
  local args = {
    config.options.pandoc_path,
    '-f docx',
    '-t markdown',
    '--wrap=none',
  }

  if media_dir then
    args[#args + 1] = '--extract-media=' .. vim.fn.shellescape(media_dir)
  end

  for _, arg in ipairs(config.options.pandoc_read_args) do
    args[#args + 1] = arg
  end

  args[#args + 1] = vim.fn.shellescape(docx_path)
  args[#args + 1] = '2>&1'

  local cmd = table.concat(args, ' ')
  local handle = io.popen(cmd)
  if not handle then
    return nil, 'failed to run pandoc'
  end

  local content = handle:read('*a')
  local ok = handle:close()

  if not ok then
    return nil, 'pandoc failed: ' .. (content or '')
  end
  return content
end

---@param markdown string
---@param docx_path string
---@param resource_path? string directory where images are located
---@return boolean ok
---@return string? err
function M.markdown_to_docx(markdown, docx_path, resource_path)
  -- write markdown to temp file since we can't pipe stdin easily
  local tmp = vim.fn.tempname() .. '.md'
  local f = io.open(tmp, 'w')
  if not f then
    return false, 'failed to create temp file'
  end
  f:write(markdown)
  f:close()

  local args = {
    config.options.pandoc_path,
    '-f markdown',
    '-t docx',
    '-o', vim.fn.shellescape(docx_path),
  }

  if resource_path then
    args[#args + 1] = '--resource-path=' .. vim.fn.shellescape(resource_path)
  end

  for _, arg in ipairs(config.options.pandoc_write_args) do
    args[#args + 1] = arg
  end

  args[#args + 1] = vim.fn.shellescape(tmp)
  args[#args + 1] = '2>&1'

  local cmd = table.concat(args, ' ')
  local handle = io.popen(cmd)
  if not handle then
    os.remove(tmp)
    return false, 'failed to run pandoc'
  end

  local output = handle:read('*a')
  local ok = handle:close()
  os.remove(tmp)

  if not ok then
    return false, 'pandoc failed: ' .. (output or '')
  end
  return true
end

return M
