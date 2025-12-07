local helpers = require('tests.helpers')

describe('pandoc', function()
  local pandoc
  local restore_popen, get_cmd

  before_each(function()
    helpers.reset_folio()
    require('folio.config').setup()
    pandoc = require('folio.pandoc')
  end)

  after_each(function()
    if restore_popen then
      restore_popen()
      restore_popen = nil
      get_cmd = nil
    end
  end)

  describe('_clean_images', function()
    it('returns input unchanged when no figures', function()
      local text = 'Hello world\nNo figures here'
      assert.equals(text, pandoc._clean_images(text))
    end)

    it('converts figure with src only', function()
      local html = '<figure><img src="img.png"/></figure>'
      assert.equals('![](img.png)', pandoc._clean_images(html))
    end)

    it('extracts alt text', function()
      local html = '<figure><img src="img.png" alt="A cat"/></figure>'
      assert.equals('![A cat](img.png)', pandoc._clean_images(html))
    end)

    it('extracts width', function()
      local html = '<figure><img src="x.png" style="width:5.33333in"/></figure>'
      assert.equals('![](x.png){width=5.333in}', pandoc._clean_images(html))
    end)

    it('extracts height', function()
      local html = '<figure><img src="x.png" style="height:2.5in"/></figure>'
      assert.equals('![](x.png){height=2.500in}', pandoc._clean_images(html))
    end)

    it('extracts width and height', function()
      local html = '<figure><img src="x.png" style="width:5.33333in;height:2.5in"/></figure>'
      assert.equals('![](x.png){width=5.333in height=2.500in}', pandoc._clean_images(html))
    end)

    it('rounds dimensions to 3 decimals', function()
      local html = '<figure><img src="x.png" style="width:5.123456789in"/></figure>'
      assert.equals('![](x.png){width=5.123in}', pandoc._clean_images(html))
    end)

    it('handles multiple figures', function()
      local html = '<figure><img src="a.png"/></figure>text<figure><img src="b.png"/></figure>'
      assert.equals('![](a.png)text![](b.png)', pandoc._clean_images(html))
    end)

    it('preserves surrounding content', function()
      local html = 'before<figure><img src="x.png"/></figure>after'
      assert.equals('before![](x.png)after', pandoc._clean_images(html))
    end)

    it('returns block unchanged if no src', function()
      local html = '<figure><img alt="no source"/></figure>'
      assert.equals(html, pandoc._clean_images(html))
    end)
  end)

  describe('check', function()
    it('returns true and version when pandoc is installed', function()
      restore_popen, get_cmd = helpers.mock_popen('pandoc 3.1.2\nCompiled with...', true)

      local ok, version = pandoc.check()

      assert.is_true(ok)
      assert.equals('pandoc 3.1.2', version)
    end)

    it('returns false when pandoc is not found', function()
      restore_popen, get_cmd = helpers.mock_popen('command not found', nil)

      local ok, err = pandoc.check()

      assert.is_false(ok)
      assert.equals('pandoc not found', err)
    end)

    it('uses configured pandoc_path', function()
      helpers.reset_folio()
      require('folio.config').setup({ pandoc_path = '/custom/pandoc' })
      pandoc = require('folio.pandoc')
      restore_popen, get_cmd = helpers.mock_popen('pandoc 3.0', true)

      pandoc.check()

      assert.is_truthy(get_cmd():match('/custom/pandoc'))
    end)
  end)

  describe('docx_to_markdown', function()
    it('builds command with correct pandoc args', function()
      restore_popen, get_cmd = helpers.mock_popen('# Hello', true)

      pandoc.docx_to_markdown('/path/to/file.docx')

      local cmd = get_cmd()
      assert.is_truthy(cmd:match('pandoc'))
      assert.is_truthy(cmd:match('%-f docx'))
      assert.is_truthy(cmd:match('%-t gfm'))
      assert.is_truthy(cmd:match('file%.docx'))
    end)

    it('returns content on success', function()
      restore_popen, get_cmd = helpers.mock_popen('# Hello\nWorld', true)

      local content = pandoc.docx_to_markdown('/path/to/file.docx')

      assert.equals('# Hello\nWorld', content)
    end)

    it('returns error on failure', function()
      restore_popen, get_cmd = helpers.mock_popen('error message', nil)

      local content, err = pandoc.docx_to_markdown('/path/to/file.docx')

      assert.is_nil(content)
      assert.is_truthy(err:match('pandoc failed'))
    end)

    it('cleans images in output', function()
      local html = '# Title\n<figure><img src="img.png" alt="test"/></figure>'
      restore_popen, get_cmd = helpers.mock_popen(html, true)

      local content = pandoc.docx_to_markdown('/path/to/file.docx')

      assert.equals('# Title\n![test](img.png)', content)
    end)
  end)
end)
