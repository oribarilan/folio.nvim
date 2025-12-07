local helpers = require('tests.helpers')

describe('autocmds', function()
  local autocmds

  before_each(function()
    helpers.reset_folio()
    require('folio.config').setup()
    autocmds = require('folio.autocmds')
  end)

  describe('read_docx', function()
    it('returns early for nil buffer', function()
      -- should not error
      autocmds.read_docx(nil, '/path/to/file.docx')
    end)

    it('returns early for invalid buffer', function()
      -- should not error with non-existent buffer
      autocmds.read_docx(99999, '/path/to/file.docx')
    end)

    it('returns early for nil file path', function()
      local buf = vim.api.nvim_create_buf(false, true)
      -- should not error
      autocmds.read_docx(buf, nil)
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    it('returns early for empty file path', function()
      local buf = vim.api.nvim_create_buf(false, true)
      -- should not error
      autocmds.read_docx(buf, '')
      vim.api.nvim_buf_delete(buf, { force = true })
    end)
  end)

  describe('write_docx', function()
    it('returns early for nil buffer', function()
      -- should not error
      autocmds.write_docx(nil)
    end)

    it('returns early for invalid buffer', function()
      -- should not error with non-existent buffer
      autocmds.write_docx(99999)
    end)
  end)

  describe('reload', function()
    local restore_notify, get_notifications

    before_each(function()
      restore_notify, get_notifications = helpers.mock_notify()
    end)

    after_each(function()
      if restore_notify then restore_notify() end
    end)

    it('notifies if not a docx buffer', function()
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_set_current_buf(buf)

      autocmds.reload()

      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('not a docx buffer'))
      vim.api.nvim_buf_delete(buf, { force = true })
    end)
  end)
end)
