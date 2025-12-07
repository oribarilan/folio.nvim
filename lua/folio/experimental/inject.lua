-- Comment injection module
-- Preserves comments when saving by re-injecting them after pandoc regenerates the DOCX

local M = {}

-- escape brackets for unzip (treats them as wildcards)
---@param path string
---@return string
local function escape_unzip_path(path)
  return path:gsub('%[', '\\['):gsub('%]', '\\]')
end

-- read a file from inside a docx archive
---@param docx_path string
---@param internal_path string
---@return string?
local function read_docx_file(docx_path, internal_path)
  local escaped_internal = escape_unzip_path(internal_path)
  local cmd = string.format('unzip -p %s %s 2>/dev/null',
    vim.fn.shellescape(docx_path),
    vim.fn.shellescape(escaped_internal))
  local handle = io.popen(cmd)
  if not handle then return nil end
  local content = handle:read('*a')
  handle:close()
  return content ~= '' and content or nil
end

-- write a file into a docx archive
---@param docx_path string
---@param internal_path string
---@param content string
---@return boolean ok
---@return string? err
local function write_docx_file(docx_path, internal_path, content)
  local tmp = vim.fn.tempname()
  local f = io.open(tmp, 'w')
  if not f then return false, 'failed to create temp file' end
  f:write(content)
  f:close()

  local tmp_dir = vim.fn.tempname() .. '_inject'
  vim.fn.mkdir(tmp_dir, 'p')

  local internal_dir = internal_path:match('(.*/)')
  if internal_dir then
    vim.fn.mkdir(tmp_dir .. '/' .. internal_dir, 'p')
  end

  local dest = tmp_dir .. '/' .. internal_path
  vim.fn.rename(tmp, dest)

  local cmd = string.format('cd %s && zip -q %s %s',
    vim.fn.shellescape(tmp_dir),
    vim.fn.shellescape(docx_path),
    vim.fn.shellescape(internal_path))
  vim.fn.system(cmd)
  local exit_code = vim.v.shell_error

  vim.fn.delete(tmp_dir, 'rf')

  if exit_code ~= 0 then
    return false, 'zip update failed'
  end
  return true
end

-- generate XML for comments.xml
---@param comments FolioComment[]
---@return string
local function generate_comments_xml(comments)
  local parts = {
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<w:comments xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ',
    'xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml">',
  }

  for _, c in ipairs(comments) do
    local para_id = c.para_id or ('P' .. c.id)
    parts[#parts + 1] = string.format(
      '<w:comment w:id="%s" w:author="%s" w:date="%s" w:initials="%s">',
      c.id, c.author, c.date, c.initials or '')
    parts[#parts + 1] = string.format(
      '<w:p w14:paraId="%s"><w:r><w:t>%s</w:t></w:r></w:p>',
      para_id, c.text)
    parts[#parts + 1] = '</w:comment>'
  end

  parts[#parts + 1] = '</w:comments>'
  return table.concat(parts, '')
end

-- generate XML for commentsExtended.xml
---@param comments FolioComment[]
---@return string
local function generate_comments_extended_xml(comments)
  local parts = {
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
    '<w15:commentsEx xmlns:w15="http://schemas.microsoft.com/office/word/2012/wordml">',
  }

  for _, c in ipairs(comments) do
    local para_id = c.para_id or ('P' .. c.id)
    local done = c.done and '1' or '0'
    if c.parent_para_id then
      parts[#parts + 1] = string.format(
        '<w15:commentEx w15:paraId="%s" w15:paraIdParent="%s" w15:done="%s"/>',
        para_id, c.parent_para_id, done)
    else
      parts[#parts + 1] = string.format(
        '<w15:commentEx w15:paraId="%s" w15:done="%s"/>',
        para_id, done)
    end
  end

  parts[#parts + 1] = '</w15:commentsEx>'
  return table.concat(parts, '')
end

-- find and wrap anchor text in document.xml with comment markers
---@param document_xml string
---@param comment FolioComment
---@return string modified_xml
---@return boolean found
local function inject_comment_anchor(document_xml, comment)
  local anchor = comment.anchor_text
  if not anchor or anchor == '' then return document_xml, false end

  local escaped = anchor:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1')
  local pattern = '(<w:t[^>]*>)([^<]*' .. escaped .. '[^<]*)(</w:t>)'
  local found = false

  local modified = document_xml:gsub(pattern, function(open, text, close)
    if found then return open .. text .. close end

    local start_pos, end_pos = text:find(escaped)
    if not start_pos then return open .. text .. close end

    found = true
    local before = text:sub(1, start_pos - 1)
    local match = text:sub(start_pos, end_pos)
    local after = text:sub(end_pos + 1)

    local result = ''
    if before ~= '' then
      result = result .. open .. before .. close .. '</w:r><w:r>'
    end
    result = result .. string.format('<w:commentRangeStart w:id="%s"/>', comment.id)
    result = result .. open .. match .. close
    result = result .. string.format('<w:commentRangeEnd w:id="%s"/>', comment.id)
    result = result .. string.format('<w:r><w:commentReference w:id="%s"/></w:r>', comment.id)
    if after ~= '' then
      result = result .. '<w:r>' .. open .. after .. close
    end
    return result
  end, 1)

  return modified, found
end

-- ensure Content_Types.xml has entries for comments
---@param docx_path string
---@return boolean ok
local function ensure_content_types(docx_path)
  local content_types = read_docx_file(docx_path, '[Content_Types].xml')
  if not content_types then return false end

  local modified = false

  if not content_types:match('PartName="/word/comments.xml"') then
    local override = '<Override PartName="/word/comments.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.comments+xml"/>'
    content_types = content_types:gsub('</Types>', override .. '</Types>')
    modified = true
  end

  if not content_types:match('PartName="/word/commentsExtended.xml"') then
    local override = '<Override PartName="/word/commentsExtended.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.commentsExtended+xml"/>'
    content_types = content_types:gsub('</Types>', override .. '</Types>')
    modified = true
  end

  if modified then
    return write_docx_file(docx_path, '[Content_Types].xml', content_types)
  end
  return true
end

-- ensure document.xml.rels has relationships for comments
---@param docx_path string
---@return boolean ok
local function ensure_relationships(docx_path)
  local rels = read_docx_file(docx_path, 'word/_rels/document.xml.rels')
  if not rels then return false end

  local modified = false

  if not rels:match('Target="comments.xml"') then
    local rel = '<Relationship Id="rIdComments" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/comments" Target="comments.xml"/>'
    rels = rels:gsub('</Relationships>', rel .. '</Relationships>')
    modified = true
  end

  if not rels:match('Target="commentsExtended.xml"') then
    local rel = '<Relationship Id="rIdCommentsEx" Type="http://schemas.microsoft.com/office/2011/relationships/commentsExtended" Target="commentsExtended.xml"/>'
    rels = rels:gsub('</Relationships>', rel .. '</Relationships>')
    modified = true
  end

  if modified then
    return write_docx_file(docx_path, 'word/_rels/document.xml.rels', rels)
  end
  return true
end

---@class InjectResult
---@field preserved number count of comments successfully injected
---@field orphaned number count of comments that couldn't be placed
---@field orphaned_comments FolioComment[] list of orphaned comments

-- inject comments into a docx file after pandoc has regenerated it
---@param docx_path string
---@param comments FolioComment[]
---@return InjectResult
function M.inject(docx_path, comments)
  local result = { preserved = 0, orphaned = 0, orphaned_comments = {} }
  if #comments == 0 then return result end

  local document_xml = read_docx_file(docx_path, 'word/document.xml')
  if not document_xml then
    result.orphaned = #comments
    result.orphaned_comments = comments
    return result
  end

  local injected = {}
  local orphaned = {}

  for _, comment in ipairs(comments) do
    if comment.parent_para_id then
      -- replies don't have their own anchor, they go with parent
      injected[#injected + 1] = comment
    else
      local modified, found = inject_comment_anchor(document_xml, comment)
      if found then
        document_xml = modified
        injected[#injected + 1] = comment
        -- include replies to this comment
        for _, c in ipairs(comments) do
          if c.parent_para_id == comment.para_id then
            injected[#injected + 1] = c
          end
        end
      else
        orphaned[#orphaned + 1] = comment
      end
    end
  end

  -- deduplicate (replies may have been added twice)
  local seen = {}
  local unique = {}
  for _, c in ipairs(injected) do
    if not seen[c.id] then
      seen[c.id] = true
      unique[#unique + 1] = c
    end
  end
  injected = unique

  result.preserved = #injected
  result.orphaned = #orphaned
  result.orphaned_comments = orphaned

  if #injected == 0 then return result end

  local ok, err = write_docx_file(docx_path, 'word/document.xml', document_xml)
  if not ok then
    vim.notify('folio: ' .. (err or 'failed to write document.xml'), vim.log.levels.ERROR)
    return result
  end

  local comments_xml = generate_comments_xml(injected)
  ok, err = write_docx_file(docx_path, 'word/comments.xml', comments_xml)
  if not ok then
    vim.notify('folio: ' .. (err or 'failed to write comments.xml'), vim.log.levels.ERROR)
  end

  local extended_xml = generate_comments_extended_xml(injected)
  ok, err = write_docx_file(docx_path, 'word/commentsExtended.xml', extended_xml)
  if not ok then
    vim.notify('folio: ' .. (err or 'failed to write commentsExtended.xml'), vim.log.levels.ERROR)
  end

  ensure_content_types(docx_path)
  ensure_relationships(docx_path)

  return result
end

-- expose for testing
M._generate_comments_xml = generate_comments_xml
M._generate_comments_extended_xml = generate_comments_extended_xml
M._inject_comment_anchor = inject_comment_anchor
M._write_docx_file = write_docx_file
M._read_docx_file = read_docx_file

return M
