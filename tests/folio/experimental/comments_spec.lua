local helpers = require('tests.helpers')

describe('experimental.comments', function()
  local comments

  before_each(function()
    helpers.reset_folio()
    require('folio.config').setup({ experimental = { comments = true } })
    comments = require('folio.experimental.comments')
  end)

  describe('extract', function()
    it('parses comments from demo.docx', function()
      local result = comments.extract('demo/demo.docx')
      assert.equals(3, #result)
    end)

    it('extracts comment metadata', function()
      local result = comments.extract('demo/demo.docx')
      local first = result[1]
      assert.equals('2', first.id)
      assert.equals('Ori Bar-ilan', first.author)
      assert.equals('OB', first.initials)
      assert.is_truthy(first.date:match('2025'))
    end)

    it('extracts comment text', function()
      local result = comments.extract('demo/demo.docx')
      assert.equals('This is a comment!', result[1].text)
      assert.equals('This is a reply', result[2].text)
      assert.equals('Another comment', result[3].text)
    end)

    it('extracts anchor text', function()
      local result = comments.extract('demo/demo.docx')
      assert.equals('content', result[1].anchor_text)
      assert.equals('item2', result[3].anchor_text)
    end)

    it('identifies reply threads via parent_para_id', function()
      local result = comments.extract('demo/demo.docx')
      assert.is_nil(result[1].parent_para_id)
      assert.equals(result[1].para_id, result[2].parent_para_id)
    end)

    it('returns empty for nonexistent file', function()
      local result = comments.extract('nonexistent.docx')
      assert.equals(0, #result)
    end)
  end)

  describe('_parse_comments_xml', function()
    it('parses comment elements', function()
      local xml = [[
        <w:comments>
          <w:comment w:id="1" w:author="Test" w:date="2025-01-01T00:00:00Z" w:initials="T">
            <w:p w14:paraId="ABC123">
              <w:r><w:t>Comment text</w:t></w:r>
            </w:p>
          </w:comment>
        </w:comments>
      ]]
      local result = comments._parse_comments_xml(xml)
      assert.is_truthy(result['ABC123'])
      assert.equals('1', result['ABC123'].id)
      assert.equals('Test', result['ABC123'].author)
      assert.equals('Comment text', result['ABC123'].text)
    end)

    it('handles multiple w:t elements', function()
      local xml = [[
        <w:comment w:id="1" w:author="Test" w:date="2025-01-01" w:initials="T">
          <w:p w14:paraId="ABC">
            <w:r><w:t>Hello </w:t></w:r>
            <w:r><w:t>World</w:t></w:r>
          </w:p>
        </w:comment>
      ]]
      local result = comments._parse_comments_xml(xml)
      assert.equals('Hello World', result['ABC'].text)
    end)
  end)

  describe('_parse_comments_extended', function()
    it('sets parent_para_id for replies', function()
      local cmnts = {
        ['CHILD'] = { para_id = 'CHILD', done = false },
        ['PARENT'] = { para_id = 'PARENT', done = false },
      }
      local xml = [[
        <w15:commentsEx>
          <w15:commentEx w15:paraId="PARENT" w15:done="0"/>
          <w15:commentEx w15:paraId="CHILD" w15:paraIdParent="PARENT" w15:done="1"/>
        </w15:commentsEx>
      ]]
      comments._parse_comments_extended(xml, cmnts)
      assert.equals('PARENT', cmnts['CHILD'].parent_para_id)
      assert.is_true(cmnts['CHILD'].done)
      assert.is_false(cmnts['PARENT'].done)
    end)
  end)

  describe('_format_date', function()
    it('formats ISO date to friendly format', function()
      assert.equals('Dec 7, 2025', comments._format_date('2025-12-07T12:08:00Z'))
      assert.equals('Jan 1, 2024', comments._format_date('2024-01-01'))
    end)

    it('returns empty for empty input', function()
      assert.equals('', comments._format_date(''))
      assert.equals('', comments._format_date(nil))
    end)
  end)

  describe('_build_threads', function()
    it('groups replies under parent comments', function()
      local cmnts = {
        { id = '1', para_id = 'A', parent_para_id = nil, text = 'Parent' },
        { id = '2', para_id = 'B', parent_para_id = 'A', text = 'Reply' },
      }
      local threads = comments._build_threads(cmnts)
      assert.equals(1, #threads)
      assert.equals('Parent', threads[1].comment.text)
      assert.equals(1, #threads[1].replies)
      assert.equals('Reply', threads[1].replies[1].text)
    end)

    it('handles multiple top-level comments', function()
      local cmnts = {
        { id = '1', para_id = 'A', parent_para_id = nil, text = 'First' },
        { id = '2', para_id = 'B', parent_para_id = nil, text = 'Second' },
      }
      local threads = comments._build_threads(cmnts)
      assert.equals(2, #threads)
    end)
  end)

  describe('format_comments', function()
    it('returns no comments message for empty list', function()
      local lines = comments.format_comments({})
      assert.equals(1, #lines)
      assert.is_truthy(lines[1]:match('No comments'))
    end)

    it('formats comments with author and date', function()
      local cmnts = {
        {
          id = '1',
          author = 'Test User',
          date = '2025-12-07T12:00:00Z',
          text = 'A comment',
          anchor_text = 'some text',
          para_id = 'A',
          done = false,
        },
      }
      local lines = comments.format_comments(cmnts)
      assert.is_truthy(lines[1]:match('%[1%]'))
      assert.is_truthy(lines[1]:match('Test User'))
      assert.is_truthy(lines[1]:match('Dec 7, 2025'))
    end)
  end)

  describe('count', function()
    it('returns number of comments', function()
      assert.equals(3, comments.count('demo/demo.docx'))
    end)

    it('returns 0 for file without comments', function()
      assert.equals(0, comments.count('nonexistent.docx'))
    end)
  end)
end)
