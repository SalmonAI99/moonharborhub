///|
test "blocks" {
  assert_eq(@markdown.render("## Title"), "<h2>Title</h2>\n")
  assert_eq(@markdown.render("- a\n- b"), "<ul><li>a</li><li>b</li></ul>\n")
  assert_eq(
    @markdown.render("1. a\n2. b\n\npara one\nline two\n\n> quoted"),
    "<ol><li>a</li><li>b</li></ol>\n<p>para one\nline two</p>\n<blockquote><p>quoted</p></blockquote>\n",
  )
  assert_eq(
    @markdown.render("```sh\nmoon test\n```"),
    "<pre><code class=\"language-sh\">moon test\n</code></pre>\n",
  )
  assert_eq(
    @markdown.render("```\n<b>&\n```"),
    "<pre><code>&lt;b&gt;&amp;\n</code></pre>\n",
  )
}

///|
test "inline" {
  assert_eq(
    @markdown.render("**b** *e* `c` [x](https://a.b)"),
    "<p><strong>b</strong> <em>e</em> <code>c</code> <a href=\"https://a.b\">x</a></p>\n",
  )
  assert_eq(
    @markdown.render("[r](./a.md) [h](#top) [q](a\"b)"),
    "<p><a href=\"./a.md\">r</a> <a href=\"#top\">h</a> <a href=\"a&quot;b\">q</a></p>\n",
  )
}

///|
test "no html" {
  let out = @markdown.render(
    "<script>alert(1)</script>\n\n# <img src=x onerror=1>",
  )
  assert_true(out.contains("&lt;script&gt;"))
  assert_false(out.contains("<script"))
  assert_false(out.contains("<img"))
  assert_eq(@markdown.escape_html("&<>\"'"), "&amp;&lt;&gt;&quot;&#39;")
}

///|
test "unsafe link" {
  let a = @markdown.render("[x](javascript:alert(1))")
  assert_false(a.contains("href"))
  assert_true(a.contains("x"))
  assert_false(@markdown.render("[x](//evil.com)").contains("href"))
  assert_false(@markdown.render("[x](data:text/html,hi)").contains("href"))
  assert_false(@markdown.render("[x](JaVaScRiPt:1)").contains("href"))
}

///|
test "escaping paths" {
  let a = @markdown.render("```\"><script>\nx\n```")
  assert_false(a.contains("<script"))
  assert_true(a.contains("&quot;"))
  assert_true(@markdown.render("[<b>](x)").contains("&lt;b&gt;"))
  assert_false(@markdown.render("[<b>](x)").contains("<b>"))
  assert_eq(@markdown.render("`<i>`"), "<p><code>&lt;i&gt;</code></p>\n")
  assert_false(@markdown.render("[x](/\\evil.com)").contains("href"))
  assert_eq(
    @markdown.render("```sh extra\nx\n```"),
    "<pre><code class=\"language-sh\">x\n</code></pre>\n",
  )
}
