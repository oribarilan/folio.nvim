local helpers = require('tests.helpers')

describe('experimental.inject', function()
  local inject
  local comments_mod

  before_each(function()
    helpers.reset_folio()
    require('folio.config').setup({ experimental = { comments = true } })
    inject = require('folio.experimental.inject')
    comments_mod = require('folio.experimental.comments')
  end)

  describe('_generate_comments_xml', function()
    it('generates valid comments.xml structure', function()
      local comments = {
        { id = '1', author = 'Test', date = '2025-01-01', initials = 'T', text = 'Hello', para_id = 'A' },
      }
      local xml = inject._generate_comments_xml(comments)
      assert.is_truthy(xml:match('<%?xml'))
      assert.is_truthy(xml:match('<w:comments'))
      assert.is_truthy(xml:match('w:id="1"'))
      assert.is_truthy(xml:match('w:author="Test"'))
      assert.is_truthy(xml:match('<w:t>Hello</w:t>'))
    end)

    it('generates multiple comments', function()
      local comments = {
        { id = '1', author = 'A', date = '2025-01-01', initials = 'A', text = 'First', para_id = 'P1' },
        { id = '2', author = 'B', date = '2025-01-02', initials = 'B', text = 'Second', para_id = 'P2' },
      }
      local xml = inject._generate_comments_xml(comments)
      assert.is_truthy(xml:match('w:id="1"'))
      assert.is_truthy(xml:match('w:id="2"'))
    end)
  end)

  describe('_generate_comments_extended_xml', function()
    it('generates commentsExtended.xml for top-level comment', function()
      local comments = {
        { id = '1', para_id = 'A', done = false },
      }
      local xml = inject._generate_comments_extended_xml(comments)
      assert.is_truthy(xml:match('<w15:commentsEx'))
      assert.is_truthy(xml:match('w15:paraId="A"'))
      assert.is_truthy(xml:match('w15:done="0"'))
    end)

    it('generates commentsExtended.xml with parent reference for replies', function()
      local comments = {
        { id = '1', para_id = 'A', done = false },
        { id = '2', para_id = 'B', parent_para_id = 'A', done = true },
      }
      local xml = inject._generate_comments_extended_xml(comments)
      assert.is_truthy(xml:match('w15:paraIdParent="A"'))
      assert.is_truthy(xml:match('w15:done="1"'))
    end)
  end)

  describe('_inject_comment_anchor', function()
    it('wraps anchor text with comment markers', function()
      local doc_xml = '<w:p><w:r><w:t>Hello world</w:t></w:r></w:p>'
      local comment = { id = '1', anchor_text = 'world' }
      local modified, found = inject._inject_comment_anchor(doc_xml, comment)
      assert.is_true(found)
      assert.is_truthy(modified:match('commentRangeStart w:id="1"'))
      assert.is_truthy(modified:match('commentRangeEnd w:id="1"'))
      assert.is_truthy(modified:match('commentReference w:id="1"'))
    end)

    it('returns false when anchor text not found', function()
      local doc_xml = '<w:p><w:r><w:t>Hello world</w:t></w:r></w:p>'
      local comment = { id = '1', anchor_text = 'missing' }
      local modified, found = inject._inject_comment_anchor(doc_xml, comment)
      assert.is_false(found)
      assert.equals(doc_xml, modified)
    end)

    it('returns false for empty anchor text', function()
      local doc_xml = '<w:p><w:r><w:t>Hello world</w:t></w:r></w:p>'
      local comment = { id = '1', anchor_text = '' }
      local _, found = inject._inject_comment_anchor(doc_xml, comment)
      assert.is_false(found)
    end)

    it('only wraps first occurrence', function()
      local doc_xml = '<w:p><w:r><w:t>foo foo foo</w:t></w:r></w:p>'
      local comment = { id = '1', anchor_text = 'foo' }
      local modified, found = inject._inject_comment_anchor(doc_xml, comment)
      assert.is_true(found)
      local _, count = modified:gsub('commentRangeStart', '')
      assert.equals(1, count)
    end)
  end)

  describe('inject', function()
    local tmp_docx

    before_each(function()
      tmp_docx = vim.fn.tempname() .. '.docx'
      vim.fn.system('cp demo/demo.docx ' .. vim.fn.shellescape(tmp_docx))
    end)

    after_each(function()
      vim.fn.delete(tmp_docx)
    end)

    it('returns empty result for empty comments list', function()
      local result = inject.inject(tmp_docx, {})
      assert.equals(0, result.preserved)
      assert.equals(0, result.orphaned)
    end)

    it('preserves comments when anchor text exists', function()
      local original = comments_mod.extract(tmp_docx)
      local result = inject.inject(tmp_docx, original)
      assert.equals(#original, result.preserved)
      assert.equals(0, result.orphaned)
    end)

    it('reports orphaned comments when anchor text missing', function()
      local orphan_comment = {
        { id = '99', author = 'Test', date = '2025-01-01', initials = 'T',
          text = 'Orphan', anchor_text = 'nonexistent text xyz', para_id = 'P99', done = false },
      }
      local result = inject.inject(tmp_docx, orphan_comment)
      assert.equals(0, result.preserved)
      assert.equals(1, result.orphaned)
      assert.equals(1, #result.orphaned_comments)
    end)

    it('round-trips comments through pandoc and inject', function()
      local original = comments_mod.extract(tmp_docx)
      local orig_count = #original

      -- simulate a save: pandoc regenerates the file
      local pandoc = require('folio.pandoc')
      local content = pandoc.docx_to_markdown(tmp_docx)
      pandoc.markdown_to_docx(content, tmp_docx)

      -- comments are now gone
      assert.equals(0, #comments_mod.extract(tmp_docx))

      -- inject original comments back
      inject.inject(tmp_docx, original)

      -- verify comments are restored
      local restored = comments_mod.extract(tmp_docx)
      assert.equals(orig_count, #restored)
    end)
  end)
end)
