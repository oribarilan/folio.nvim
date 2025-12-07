local helpers = require('tests.helpers')

describe('folio', function()
  local folio
  local restore_popen, restore_notify, get_notifications

  before_each(function()
    helpers.reset_folio()
    -- mock pandoc to prevent setup warning
    restore_popen = helpers.mock_popen('pandoc 3.0', true)
    restore_notify, get_notifications = helpers.mock_notify()
  end)

  after_each(function()
    if restore_popen then restore_popen() end
    if restore_notify then restore_notify() end
  end)

  describe('setup', function()
    it('calls config.setup with options', function()
      folio = require('folio')
      folio.setup({ pandoc_path = '/custom/pandoc' })

      local config = require('folio.config')
      assert.equals('/custom/pandoc', config.options.pandoc_path)
    end)

    it('warns when pandoc is missing', function()
      restore_popen()
      restore_popen = helpers.mock_popen('command not found', nil)

      folio = require('folio')
      folio.setup()

      local notifs = get_notifications()
      local found = false
      for _, n in ipairs(notifs) do
        if n.msg:match('pandoc not found') then found = true end
      end
      assert.is_true(found)
    end)
  end)

  describe('new_document', function()
    it('shows error with no locations and include_cwd=false', function()
      folio = require('folio')
      folio.setup({ locations_include_cwd = false })

      folio.new_document()

      local notifs = get_notifications()
      local found = false
      for _, n in ipairs(notifs) do
        if n.msg:match('no locations configured') then found = true end
      end
      assert.is_true(found)
    end)
  end)

  describe('_open_new_document', function()
    it('auto-appends .docx extension', function()
      folio = require('folio')
      folio.setup()

      local cwd = vim.fn.getcwd()
      -- create a unique filename that doesn't exist
      local filename = 'test_auto_ext_' .. os.time()
      folio._open_new_document(cwd, filename)

      local buf = vim.api.nvim_get_current_buf()
      local name = vim.api.nvim_buf_get_name(buf)
      assert.is_truthy(name:match('%.docx$'))
      vim.api.nvim_buf_delete(buf, { force = true })
    end)

    it('rejects existing files', function()
      folio = require('folio')
      folio.setup()

      local cwd = vim.fn.getcwd()
      -- create a temp .docx file
      local basename = 'test_existing_' .. os.time()
      local testfile = cwd .. '/' .. basename .. '.docx'
      local f = io.open(testfile, 'w')
      f:write('test')
      f:close()

      folio._open_new_document(cwd, basename)

      os.remove(testfile)
      local notifs = get_notifications()
      local found = false
      for _, n in ipairs(notifs) do
        if n.msg:match('file already exists') then found = true end
      end
      assert.is_true(found)
    end)
  end)
end)
