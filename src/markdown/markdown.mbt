///|
/// Escapes `& < > " '` for safe inclusion in HTML text or attribute values.
pub fn escape_html(s : String) -> String {
  let sb = StringBuilder()
  for c in s {
    match c {
      '&' => sb.write_string("&amp;")
      '<' => sb.write_string("&lt;")
      '>' => sb.write_string("&gt;")
      '"' => sb.write_string("&quot;")
      '\'' => sb.write_string("&#39;")
      _ => sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
fn find_seq(cs : Array[Char], start : Int32, pat : Array[Char]) -> Int32 {
  let n = cs.length()
  let m = pat.length()
  let mut i = start
  while i + m <= n {
    let mut ok = true
    for j in 0..<m {
      if cs[i + j] != pat[j] {
        ok = false
        break
      }
    }
    if ok {
      return i
    }
    i += 1
  }
  -1
}

///|
fn sub(cs : Array[Char], from : Int32, to : Int32) -> String {
  let sb = StringBuilder()
  for i in from..<to {
    sb.write_char(cs[i])
  }
  sb.to_string()
}

///|
fn safe_url(url : String) -> Bool {
  let u = url.trim().to_owned()
  if u.length() == 0 {
    return false
  }
  if u.has_prefix("http://") || u.has_prefix("https://") || u.has_prefix("#") {
    return true
  }
  if u.has_prefix("//") {
    return false
  }
  for c in u {
    if c == '\\' {
      return false
    }
  }
  if u.has_prefix("./") || u.has_prefix("../") {
    return true
  }
  for c in u {
    if c == ':' || c.to_int() < 32 {
      return false
    }
  }
  true
}

///|
fn render_inline(s : String) -> String {
  let cs = s.to_array()
  let n = cs.length()
  let sb = StringBuilder()
  let mut i = 0
  while i < n {
    let c = cs[i]
    if c == '`' {
      let e = find_seq(cs, i + 1, ['`'])
      if e > i + 1 {
        sb.write_string("<code>\{escape_html(sub(cs, i + 1, e))}</code>")
        i = e + 1
        continue
      }
    } else if c == '*' && i + 1 < n && cs[i + 1] == '*' {
      let e = find_seq(cs, i + 2, ['*', '*'])
      if e > i + 2 {
        sb.write_string("<strong>\{render_inline(sub(cs, i + 2, e))}</strong>")
        i = e + 2
        continue
      }
    } else if c == '*' {
      let e = find_seq(cs, i + 1, ['*'])
      if e > i + 1 {
        sb.write_string("<em>\{render_inline(sub(cs, i + 1, e))}</em>")
        i = e + 1
        continue
      }
    } else if c == '[' {
      let close = find_seq(cs, i + 1, [']', '('])
      if close > 0 {
        let end = find_seq(cs, close + 2, [')'])
        if end > 0 {
          let text = render_inline(sub(cs, i + 1, close))
          let url = sub(cs, close + 2, end)
          if safe_url(url) {
            sb.write_string(
              "<a href=\"\{escape_html(url.trim().to_owned())}\">\{text}</a>",
            )
          } else {
            sb.write_string(text)
          }
          i = end + 1
          continue
        }
      }
    }
    sb.write_string(escape_html(c.to_string()))
    i += 1
  }
  sb.to_string()
}

///|
fn list_item(line : String, ordered : Bool) -> String? {
  if ordered {
    let mut k = 0
    let cs = line.to_array()
    while k < cs.length() && cs[k] >= '0' && cs[k] <= '9' {
      k += 1
    }
    if k > 0 && k + 1 < cs.length() && cs[k] == '.' && cs[k + 1] == ' ' {
      Some(sub(cs, k + 2, cs.length()))
    } else {
      None
    }
  } else if line.has_prefix("- ") || line.has_prefix("* ") {
    Some(line[2:].to_owned())
  } else {
    None
  }
}

///|
fn heading_level(line : String) -> Int32 {
  let mut k = 0
  for c in line {
    if c == '#' {
      k += 1
    } else {
      break
    }
  }
  if k >= 1 && k <= 4 && line.length() > k && line[k] == ' ' {
    k
  } else {
    0
  }
}

///|
/// Renders restricted Markdown to HTML. Raw HTML is never passed through.
pub fn render(md : String) -> String {
  let lines : Array[String] = []
  for l in md.replace(old="\r\n", new="\n").split("\n") {
    lines.push(l.to_owned())
  }
  let out = StringBuilder()
  let mut i = 0
  let n = lines.length()
  while i < n {
    let line = lines[i]
    if line.trim().to_owned() == "" {
      i += 1
    } else if line.has_prefix("```") {
      let info = line[3:].trim().to_owned()
      let lang = match info.split(" ").next() {
        Some(w) => w.to_owned()
        None => ""
      }
      i += 1
      let body = StringBuilder()
      while i < n && !lines[i].has_prefix("```") {
        body.write_string(escape_html(lines[i]) + "\n")
        i += 1
      }
      i += 1
      let cls = if lang == "" {
        ""
      } else {
        " class=\"language-\{escape_html(lang)}\""
      }
      out.write_string("<pre><code\{cls}>\{body.to_string()}</code></pre>\n")
    } else if heading_level(line) > 0 {
      let h = heading_level(line)
      let text = render_inline(line[h + 1:].trim().to_owned())
      out.write_string("<h\{h}>\{text}</h\{h}>\n")
      i += 1
    } else if line.has_prefix("> ") || line == ">" {
      let parts : Array[String] = []
      while i < n && (lines[i].has_prefix("> ") || lines[i] == ">") {
        parts.push(lines[i][1:].trim().to_owned())
        i += 1
      }
      out.write_string(
        "<blockquote><p>\{render_inline(parts.join("\n"))}</p></blockquote>\n",
      )
    } else if list_item(line, false) is Some(_) ||
      list_item(line, true) is Some(_) {
      let ordered = list_item(line, true) is Some(_)
      let tag = if ordered { "ol" } else { "ul" }
      out.write_string("<\{tag}>")
      while i < n {
        match list_item(lines[i], ordered) {
          Some(t) => {
            out.write_string("<li>\{render_inline(t.trim().to_owned())}</li>")
            i += 1
          }
          None => break
        }
      }
      out.write_string("</\{tag}>\n")
    } else {
      let parts : Array[String] = []
      while i < n {
        let l = lines[i]
        if l.trim().to_owned() == "" ||
          l.has_prefix("```") ||
          heading_level(l) > 0 ||
          l.has_prefix("> ") ||
          list_item(l, false) is Some(_) ||
          list_item(l, true) is Some(_) {
          break
        }
        parts.push(l.trim().to_owned())
        i += 1
      }
      out.write_string("<p>\{render_inline(parts.join("\n"))}</p>\n")
    }
  }
  out.to_string()
}
