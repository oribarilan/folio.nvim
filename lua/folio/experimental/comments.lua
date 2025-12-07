local M = {}

---@class FolioComment
---@field id string
---@field author string
---@field date string
---@field initials string
---@field text string
---@field anchor_text string
---@field para_id string
---@field parent_para_id? string
---@field done boolean

-- namespace for virtual text and highlights
local ns_id = vim.api.nvim_create_namespace('folio_comments')

-- extract text content from XML, handling multiple <w:t> elements
---@param xml string
---@return string
local function extract_text(xml)
  local texts = {}
  for text in xml:gmatch('<w:t[^>]*>([^<]*)</w:t>') do
    texts[#texts + 1] = text
  end
  return table.concat(texts, '')
end

-- parse comments.xml content
---@param xml string
---@return table<string, FolioComment> comments keyed by para_id
local function parse_comments_xml(xml)
  local comments = {}
  for comment_block in xml:gmatch('<w:comment[^>]*>.-</w:comment>') do
    local id = comment_block:match('w:id="([^"]+)"')
    local author = comment_block:match('w:author="([^"]+)"')
    local date = comment_block:match('w:date="([^"]+)"')
    local initials = comment_block:match('w:initials="([^"]+)"')
    local para_id = comment_block:match('w14:paraId="([^"]+)"')
    local text = extract_text(comment_block)

    if id and para_id then
      comments[para_id] = {
        id = id,
        author = author or 'Unknown',
        date = date or '',
        initials = initials or '',
        text = text,
        anchor_text = '',
        para_id = para_id,
        done = false,
      }
    end
  end
  return comments
end

-- parse commentsExtended.xml for threading and done status
---@param xml string
---@param comments table<string, FolioComment>
local function parse_comments_extended(xml, comments)
  for entry in xml:gmatch('<w15:commentEx[^/]*/?>') do
    local para_id = entry:match('w15:paraId="([^"]+)"')
    local parent_para_id = entry:match('w15:paraIdParent="([^"]+)"')
    local done = entry:match('w15:done="([^"]+)"')

    if para_id and comments[para_id] then
      comments[para_id].parent_para_id = parent_para_id
      comments[para_id].done = done == '1'
    end
  end
end

-- extract anchor text for a comment from document.xml
---@param xml string
---@param comment_id string
---@return string
local function extract_anchor_text(xml, comment_id)
  local pattern = '<w:commentRangeStart w:id="' .. comment_id .. '"[^/]*/?>(.-)' ..
                  '<w:commentRangeEnd w:id="' .. comment_id .. '"'
  local region = xml:match(pattern)
  if not region then return '' end
  return extract_text(region)
end

-- read a file from inside a docx archive
---@param docx_path string
---@param internal_path string
---@return string?
local function read_docx_file(docx_path, internal_path)
  local cmd = string.format('unzip -p %s %s 2>/dev/null',
    vim.fn.shellescape(docx_path),
    vim.fn.shellescape(internal_path))
  local handle = io.popen(cmd)
  if not handle then return nil end
  local content = handle:read('*a')
  handle:close()
  return content ~= '' and content or nil
end

---@param docx_path string
---@return FolioComment[]
function M.extract(docx_path)
  local comments_xml = read_docx_file(docx_path, 'word/comments.xml')
  if not comments_xml then return {} end

  local comments = parse_comments_xml(comments_xml)
  if not next(comments) then return {} end

  local extended_xml = read_docx_file(docx_path, 'word/commentsExtended.xml')
  if extended_xml then
    parse_comments_extended(extended_xml, comments)
  end

  local document_xml = read_docx_file(docx_path, 'word/document.xml')
  if document_xml then
    for _, comment in pairs(comments) do
      comment.anchor_text = extract_anchor_text(document_xml, comment.id)
    end
  end

  local result = {}
  for _, comment in pairs(comments) do
    result[#result + 1] = comment
  end
  table.sort(result, function(a, b)
    return tonumber(a.id) < tonumber(b.id)
  end)

  return result
end

-- format date for display
---@param iso_date string
---@return string
local function format_date(iso_date)
  if not iso_date or iso_date == '' then return '' end
  local year, month, day = iso_date:match('(%d+)-(%d+)-(%d+)')
  if not year then return iso_date end
  local months = { 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                   'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' }
  local m = tonumber(month)
  return string.format('%s %d, %s', months[m] or month, tonumber(day), year)
end

-- build threaded comment structure
---@param comments FolioComment[]
---@return table[] array of {comment, replies[]}
local function build_threads(comments)
  local threads = {}
  local thread_by_para_id = {}

  for _, c in ipairs(comments) do
    if not c.parent_para_id then
      local thread = { comment = c, replies = {} }
      threads[#threads + 1] = thread
      thread_by_para_id[c.para_id] = thread
    end
  end

  for _, c in ipairs(comments) do
    if c.parent_para_id then
      local parent_thread = thread_by_para_id[c.parent_para_id]
      if parent_thread then
        parent_thread.replies[#parent_thread.replies + 1] = c
      end
    end
  end

  return threads
end

-- find line number in buffer containing anchor text
---@param buf number
---@param anchor_text string
---@return number? line (0-indexed)
---@return number? col_start (0-indexed)
---@return number? col_end (0-indexed)
local function find_anchor_in_buffer(buf, anchor_text)
  if not anchor_text or anchor_text == '' then return nil end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, line in ipairs(lines) do
    local start_col, end_col = line:find(anchor_text, 1, true)
    if start_col then
      return i - 1, start_col - 1, end_col
    end
  end
end

-- display virtual text for all threads in buffer
---@param buf number
---@param comments FolioComment[]
function M.display_virtual_text(buf, comments)
  if not vim.api.nvim_buf_is_valid(buf) then return end

  vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)

  local threads = build_threads(comments)
  local line_threads = {}

  for _, thread in ipairs(threads) do
    local anchor = thread.comment.anchor_text
    local line = find_anchor_in_buffer(buf, anchor)
    if line then
      line_threads[line] = line_threads[line] or {}
      line_threads[line][#line_threads[line] + 1] = thread
    end
  end

  for line, threads_on_line in pairs(line_threads) do
    local virt_texts = {}
    for _, thread in ipairs(threads_on_line) do
      local author = thread.comment.author:match('^(%S+)') or thread.comment.author
      virt_texts[#virt_texts + 1] = { ' [Thread by ' .. author .. ']', 'Comment' }
    end
    vim.api.nvim_buf_set_extmark(buf, ns_id, line, 0, {
      virt_text = virt_texts,
      virt_text_pos = 'eol',
    })
  end
end

-- clear virtual text and highlights from buffer
---@param buf number
function M.clear_display(buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns_id, 0, -1)
  end
end

-- highlight anchor text in buffer
---@param buf number
---@param anchor_text string
---@return function? clear_fn function to clear the highlight
local function highlight_anchor(buf, anchor_text)
  local line, col_start, col_end = find_anchor_in_buffer(buf, anchor_text)
  if not line then return nil end

  local mark_id = vim.api.nvim_buf_set_extmark(buf, ns_id, line, col_start, {
    end_col = col_end,
    hl_group = 'Visual',
  })

  return function()
    vim.api.nvim_buf_del_extmark(buf, ns_id, mark_id)
  end
end

-- find nearest thread to cursor
---@param buf number
---@param comments FolioComment[]
---@return table? thread {comment, replies[]}
local function find_nearest_thread(buf, comments)
  local threads = build_threads(comments)
  if #threads == 0 then return nil end

  local cursor = vim.api.nvim_win_get_cursor(0)
  local cursor_line = cursor[1] - 1

  local nearest, nearest_dist
  for _, thread in ipairs(threads) do
    local line = find_anchor_in_buffer(buf, thread.comment.anchor_text)
    if line then
      local dist = math.abs(line - cursor_line)
      if not nearest_dist or dist < nearest_dist then
        nearest = thread
        nearest_dist = dist
      end
    end
  end

  return nearest
end

-- format a single thread for display
---@param thread table {comment, replies[]}
---@return string[]
local function format_thread(thread)
  local lines = {}
  local c = thread.comment
  local status = c.done and ' [RESOLVED]' or ''

  lines[#lines + 1] = string.format('%s · %s%s', c.author, format_date(c.date), status)
  lines[#lines + 1] = ''
  lines[#lines + 1] = c.text

  for _, reply in ipairs(thread.replies) do
    lines[#lines + 1] = ''
    lines[#lines + 1] = string.format('  %s · %s', reply.author, format_date(reply.date))
    lines[#lines + 1] = '  ' .. reply.text
  end

  return lines
end

-- show thread in floating window with anchor highlight
---@param thread table {comment, replies[]}
---@param source_buf number
local function show_thread_float(thread, source_buf)
  local lines = format_thread(thread)

  lines[#lines + 1] = ''
  lines[#lines + 1] = 'q=close'

  local float_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(float_buf, 0, -1, false, lines)
  vim.bo[float_buf].modifiable = false
  vim.bo[float_buf].bufhidden = 'wipe'

  local width = 50
  for _, line in ipairs(lines) do
    width = math.max(width, #line + 4)
  end
  width = math.min(width, 80)

  local height = math.min(#lines, 15)
  local row = math.floor((vim.o.lines - height) / 2)
  local col = math.floor((vim.o.columns - width) / 2)

  local win = vim.api.nvim_open_win(float_buf, true, {
    relative = 'editor',
    width = width,
    height = height,
    row = row,
    col = col,
    style = 'minimal',
    border = 'rounded',
    title = ' Thread ',
    title_pos = 'center',
  })

  local clear_highlight = highlight_anchor(source_buf, thread.comment.anchor_text)

  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
    if clear_highlight then clear_highlight() end
  end

  vim.keymap.set('n', 'q', close, { buffer = float_buf })
  vim.keymap.set('n', '<Esc>', close, { buffer = float_buf })

  vim.api.nvim_create_autocmd('WinClosed', {
    pattern = tostring(win),
    once = true,
    callback = function()
      if clear_highlight then clear_highlight() end
    end,
  })
end

-- show nearest thread to cursor
function M.show_thread()
  local buf = vim.api.nvim_get_current_buf()
  local autocmds = require('folio.autocmds')
  local path = autocmds.buffer_paths[buf]

  if not path then
    vim.notify('folio: not a docx buffer', vim.log.levels.WARN)
    return
  end

  local comments = M.extract(path)
  if #comments == 0 then
    vim.notify('folio: no comments in document', vim.log.levels.INFO)
    return
  end

  local thread = find_nearest_thread(buf, comments)
  if not thread then
    vim.notify('folio: no comments found', vim.log.levels.WARN)
    return
  end

  show_thread_float(thread, buf)
end

-- format comments for display
---@param comments FolioComment[]
---@return string[]
function M.format_comments(comments)
  if #comments == 0 then
    return { '  No comments' }
  end

  local lines = {}
  local threads = build_threads(comments)

  for _, thread in ipairs(threads) do
    local c = thread.comment
    local status = c.done and ' [resolved]' or ''
    lines[#lines + 1] = string.format('[%s] %s · %s%s',
      c.id, c.author, format_date(c.date), status)
    if c.anchor_text ~= '' then
      lines[#lines + 1] = string.format('    on: "%s"', c.anchor_text)
    end
    lines[#lines + 1] = string.format('    "%s"', c.text)

    for _, reply in ipairs(thread.replies) do
      lines[#lines + 1] = string.format('    └─ [%s] %s: "%s"',
        reply.id, reply.author, reply.text)
    end

    lines[#lines + 1] = ''
  end

  if lines[#lines] == '' then
    table.remove(lines)
  end

  return lines
end

-- get comment count for a docx file
---@param docx_path string
---@return number
function M.count(docx_path)
  local comments = M.extract(docx_path)
  return #comments
end

function M.setup_commands()
  vim.api.nvim_create_user_command('FolioThread', function()
    M.show_thread()
  end, { desc = 'Show nearest comment thread' })
end

-- expose for testing
M._parse_comments_xml = parse_comments_xml
M._parse_comments_extended = parse_comments_extended
M._format_date = format_date
M._build_threads = build_threads

return M
