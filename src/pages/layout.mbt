///|
pub(all) enum TrajectorySource {
  HuggingFace
  Local
}

///|
fn esc(s : String) -> String {
  @markdown.escape_html(s)
}

///|
fn root_of(depth : Int32) -> String {
  let sb = StringBuilder()
  for _ in 0..<depth {
    sb.write_string("../")
  }
  sb.to_string()
}

///|
/// Full HTML document. `depth` is the page's directory depth below the site root.
fn layout(
  title : String,
  depth : Int32,
  body : String,
  script~ : Bool = false,
) -> String {
  let root = root_of(depth)
  let sb = StringBuilder()
  sb.write_string("<!DOCTYPE html>\n<html lang=\"en\">\n<head>\n")
  sb.write_string("<meta charset=\"utf-8\">\n")
  sb.write_string(
    "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n",
  )
  sb.write_string("<title>\{esc(title)} · MoonHarbor Hub</title>\n")
  sb.write_string("<link rel=\"stylesheet\" href=\"\{root}assets/site.css\">\n")
  if script {
    sb.write_string(
      "<script src=\"\{root}assets/trajectory.js\" defer></script>\n",
    )
  }
  sb.write_string("</head>\n<body>\n<header><nav>")
  sb.write_string("<a href=\"\{root}index.html\">Home</a> ")
  sb.write_string("<a href=\"\{root}index.html#benchmarks\">Benchmarks</a> ")
  sb.write_string("<a href=\"\{root}agents/index.html\">Agents</a> ")
  sb.write_string("<a href=\"\{root}blog/index.html\">Blog</a>")
  sb.write_string("</nav></header>\n<main>\n")
  sb.write_string(body)
  sb.write_string("</main>\n</body>\n</html>\n")
  sb.to_string()
}

///|
/// Link only when the URL is an http(s) URL; otherwise plain nothing.
fn ext_link(label : String, url : String) -> String {
  if url.has_prefix("https://") || url.has_prefix("http://") {
    "<a href=\"\{esc(url)}\" rel=\"noopener\">\{esc(label)}</a>"
  } else {
    ""
  }
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// `YYYY-MM-DD` in UTC from epoch milliseconds.
fn fmt_date(ms : Int64) -> String {
  let days = (ms / 86400000L).to_int()
  // civil-from-days (Howard Hinnant)
  let z = days + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = if mp < 10 { mp + 3 } else { mp - 9 }
  let y = if m <= 2 { y + 1 } else { y }
  "\{y}-\{pad2(m)}-\{pad2(d)}"
}

///|
fn fmt_pct(rate : Double) -> String {
  let t = (rate * 1000.0).round().to_int()
  "\{t / 10}.\{t % 10}%"
}

///|
fn passed_count(r : @model.Run) -> Int32 {
  let mut n = 0
  for t in r.trials {
    if t.passed {
      n += 1
    }
  }
  n
}

///|
fn fmt_secs(ms : Int64) -> String {
  let t = (ms / 100L).to_int()
  "\{t / 10}.\{t % 10}"
}

///|
fn find_benchmark(site : @model.Site, id : String) -> @model.Benchmark? {
  for b in site.benchmarks {
    if b.id == id {
      return Some(b)
    }
  }
  None
}

///|
/// Pass rate descending, then newest first (stable insertion sort).
fn sort_runs(runs : Array[@model.Run]) -> Array[@model.Run] {
  let out : Array[@model.Run] = []
  for r in runs {
    let mut i = out.length()
    while i > 0 && better(r, out[i - 1]) {
      i -= 1
    }
    out.insert(i, r)
  }
  out
}

///|
fn better(a : @model.Run, b : @model.Run) -> Bool {
  let ra = a.pass_rate()
  let rb = b.pass_rate()
  if ra != rb {
    ra > rb
  } else {
    a.created_ms > b.created_ms
  }
}

///|
fn run_href(root : String, r : @model.Run) -> String {
  "\{root}runs/\{esc(r.id)}/index.html"
}

///|
fn agent_href(root : String, id : String) -> String {
  "\{root}agents/\{esc(id)}/index.html"
}

///|
fn partial_label(r : @model.Run, b : @model.Benchmark) -> String {
  let seen : Map[String, Bool] = Map([])
  for t in r.tasks {
    seen[t] = true
  }
  "partial (\{seen.length()}/\{b.task_count} tasks)"
}

///|
/// Newest first by date (stable).
fn sort_posts(posts : Array[@model.Post]) -> Array[@model.Post] {
  let out : Array[@model.Post] = []
  for p in posts {
    let mut i = out.length()
    while i > 0 && p.date > out[i - 1].date {
      i -= 1
    }
    out.insert(i, p)
  }
  out
}
