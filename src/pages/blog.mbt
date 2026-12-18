///|
fn blog_index(site : @model.Site) -> String {
  let sb = StringBuilder()
  sb.write_string("<h1>Blog</h1>\n")
  sb.write_string(post_list(sort_posts(site.posts), "../"))
  layout("Blog", 1, sb.to_string())
}

///|
fn post_list(posts : Array[@model.Post], root : String) -> String {
  let sb = StringBuilder()
  sb.write_string("<ul class=\"posts\">\n")
  for p in posts {
    sb.write_string(
      "<li><span class=\"date\">\{esc(p.date)}</span> <a href=\"\{root}blog/\{esc(p.slug)}/index.html\">\{esc(p.title)}</a> <span class=\"muted\">\{esc(p.summary)}</span></li>\n",
    )
  }
  sb.write_string("</ul>\n")
  sb.to_string()
}

///|
fn post_page(p : @model.Post) -> String {
  let body = "<h1>\{esc(p.title)}</h1>\n<p class=\"date\">\{esc(p.date)}</p>\n" +
    @markdown.render(p.body_md)
  layout(p.title, 2, body)
}
