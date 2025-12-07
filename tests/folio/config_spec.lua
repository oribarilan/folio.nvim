local helpers = require('tests.helpers')

describe('config', function()
  local config

  before_each(function()
    helpers.reset_folio()
    config = require('folio.config')
  end)

  describe('setup', function()
    it('uses defaults when called with no args', function()
      config.setup()

      assert.equals('pandoc', config.options.pandoc_path)
      assert.equals(true, config.options.notify)
      assert.same({}, config.options.locations)
      assert.equals(true, config.options.locations_include_cwd)
    end)

    it('merges user options with defaults', function()
      config.setup({ pandoc_path = '/usr/local/bin/pandoc' })

      assert.equals('/usr/local/bin/pandoc', config.options.pandoc_path)
      assert.equals(true, config.options.notify)
    end)

    it('overwrites previous config on second setup call', function()
      config.setup({ pandoc_path = '/custom/pandoc' })
      config.setup({ notify = false })

      assert.equals('pandoc', config.options.pandoc_path)
      assert.equals(false, config.options.notify)
    end)
  end)

  describe('location validation', function()
    local restore_notify, get_notifications

    before_each(function()
      restore_notify, get_notifications = helpers.mock_notify()
    end)

    after_each(function()
      if restore_notify then restore_notify() end
    end)

    it('filters out location missing name', function()
      config.setup({
        locations = {
          { path = vim.fn.getcwd() },
        },
      })

      assert.equals(0, #config.options.locations)
      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('missing name or path'))
    end)

    it('filters out location missing path', function()
      config.setup({
        locations = {
          { name = 'test' },
        },
      })

      assert.equals(0, #config.options.locations)
      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('missing name or path'))
    end)

    it('filters out location with empty path', function()
      config.setup({
        locations = {
          { name = 'test', path = '' },
        },
      })

      assert.equals(0, #config.options.locations)
      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('empty path'))
    end)

    it('filters out location with non-existent path', function()
      config.setup({
        locations = {
          { name = 'test', path = '/this/path/does/not/exist' },
        },
      })

      assert.equals(0, #config.options.locations)
      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('does not exist'))
    end)

    it('filters out duplicate location names', function()
      local cwd = vim.fn.getcwd()
      config.setup({
        locations = {
          { name = 'dup', path = cwd },
          { name = 'dup', path = cwd },
        },
      })

      assert.equals(1, #config.options.locations)
      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('duplicate location name'))
    end)

    it('filters out duplicate location paths', function()
      local cwd = vim.fn.getcwd()
      config.setup({
        locations = {
          { name = 'first', path = cwd },
          { name = 'second', path = cwd },
        },
      })

      assert.equals(1, #config.options.locations)
      local notifs = get_notifications()
      assert.equals(1, #notifs)
      assert.is_truthy(notifs[1].msg:match('duplicate location path'))
    end)

    it('keeps valid locations', function()
      local cwd = vim.fn.getcwd()
      config.setup({
        locations = {
          { name = 'valid', path = cwd },
        },
      })

      assert.equals(1, #config.options.locations)
      assert.equals('valid', config.options.locations[1].name)
      assert.equals(cwd, config.options.locations[1].path)
    end)

    it('filters invalid while keeping valid locations', function()
      local cwd = vim.fn.getcwd()
      config.setup({
        locations = {
          { name = 'valid', path = cwd },
          { name = 'missing_path' },
          { path = '/does/not/exist' },
        },
      })

      assert.equals(1, #config.options.locations)
      assert.equals('valid', config.options.locations[1].name)
    end)
  end)
end)
