local config = require('folio.config')
local pandoc = require('folio.pandoc')

local M = {}

local augroup = vim.api.nvim_create_augroup('Folio', { clear = true })

-- check if a docx file has an Office lock file (~$filename.docx)
---@param path string absolute path to docx file
---@return boolean
local function has_lock_file(path)
  local dir = vim.fn.fnamemodify(path, ':h')
  local name = vim.fn.fnamemodify(path, ':t')
  local lock = dir .. '/~$' .. name
  return vim.fn.filereadable(lock) == 1
end

-- track which buffers are docx files so we can save them properly
M.buffer_paths = {}
-- track temp media directories for image extraction
M.buffer_media_dirs = {}

function M.setup()
  vim.api.nvim_create_autocmd('BufReadCmd', {
    group = augroup,
    pattern = '*.docx',
    callback = function(ev)
      M.read_docx(ev.buf, ev.file)
    end,
  })

  vim.api.nvim_create_autocmd('BufWriteCmd', {
    group = augroup,
    pattern = '*.docx',
    callback = function(ev)
      M.write_docx(ev.buf)
    end,
  })
end

function M.setup_cleanup()
  vim.api.nvim_create_autocmd('BufDelete', {
    group = augroup,
    callback = function(ev)
      M.buffer_paths[ev.buf] = nil
      local media_dir = M.buffer_media_dirs[ev.buf]
      if media_dir then
        vim.fn.delete(media_dir, 'rf')
        M.buffer_media_dirs[ev.buf] = nil
      end
    end,
  })
end

---@param buf number
---@param file string
function M.read_docx(buf, file)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if not file or file == '' then
    return
  end

  local path = vim.fn.fnamemodify(file, ':p')
  M.buffer_paths[buf] = path

  -- create temp dir for media extraction
  local media_dir = vim.fn.tempname() .. '_media'
  vim.fn.mkdir(media_dir, 'p')
  M.buffer_media_dirs[buf] = media_dir

  -- make sure we can write to the buffer
  vim.bo[buf].modifiable = true
  vim.bo[buf].readonly = false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {})

  -- new file? just set up an empty buffer
  if vim.fn.filereadable(path) == 0 then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '' })
    vim.bo[buf].filetype = 'markdown'
    vim.bo[buf].modified = true
    vim.bo[buf].buftype = ''
    vim.api.nvim_buf_set_name(buf, path)
    if config.options.notify then
      vim.notify('folio: new document', vim.log.levels.INFO)
    end
    return
  end

  -- warn if file is open in another app
  if has_lock_file(path) then
    vim.notify('folio: file may be open in Word or another app', vim.log.levels.WARN)
  end

  -- convert and load
  local content, err = pandoc.docx_to_markdown(path, media_dir)
  if not content then
    vim.notify('folio: ' .. (err or 'failed to read file'), vim.log.levels.ERROR)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '# Error', '', err or 'unknown error' })
    vim.bo[buf].filetype = 'markdown'
    vim.bo[buf].modifiable = false
    vim.api.nvim_buf_set_name(buf, path)
    return
  end

  local lines = vim.split(content, '\n')
  if #lines > 0 and lines[#lines] == '' then
    table.remove(lines)
  end
  if #lines == 0 then
    lines = { '' }
  end

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = 'markdown'
  vim.bo[buf].modified = false
  vim.bo[buf].buftype = ''
  vim.api.nvim_buf_set_name(buf, path)

  if config.options.notify then
    vim.notify('folio: opened ' .. vim.fn.fnamemodify(path, ':t'), vim.log.levels.INFO)
  end
end

-- perform the actual save
---@param buf number
---@param path string
---@param media_dir? string
local function do_save(buf, path, media_dir)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local markdown = table.concat(lines, '\n')

  local ok, err = pandoc.markdown_to_docx(markdown, path, media_dir)
  if not ok then
    vim.notify('folio: ' .. (err or 'save failed'), vim.log.levels.ERROR)
    return
  end

  vim.bo[buf].modified = false
  if config.options.notify then
    vim.notify('folio: saved ' .. vim.fn.fnamemodify(path, ':t'), vim.log.levels.INFO)
  end
end

---@param buf number
function M.write_docx(buf)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end

  local path = M.buffer_paths[buf] or vim.api.nvim_buf_get_name(buf)
  if not path or path == '' then
    vim.notify('folio: no file path', vim.log.levels.ERROR)
    return
  end

  local media_dir = M.buffer_media_dirs[buf]

  if has_lock_file(path) then
    local choice = vim.fn.confirm(
      'File may be open in Word. Close it there first.',
      '&Retry\n&Force save\n&Cancel',
      3
    )
    if choice == 1 then
      M.write_docx(buf)
    elseif choice == 2 then
      do_save(buf, path, media_dir)
    end
    return
  end

  do_save(buf, path, media_dir)
end

function M.reload()
  local buf = vim.api.nvim_get_current_buf()
  local path = M.buffer_paths[buf]
  if not path then
    vim.notify('folio: not a docx buffer', vim.log.levels.WARN)
    return
  end
  M.read_docx(buf, path)
end

return M
