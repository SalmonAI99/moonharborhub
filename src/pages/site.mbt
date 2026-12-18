///|
fn home_page(site : @model.Site) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "<section class=\"hero\"><h1>MoonHarbor Hub</h1><p>Leaderboards and trajectories for agents evaluated with MoonHarbor.</p></section>\n",
  )
  sb.write_string(
    "<h2 id=\"benchmarks\">Benchmarks</h2>\n<div class=\"cards\">\n",
  )
  for b in site.benchmarks {
    let ranked = runs_of(site, b.id).filter(fn(r) { !r.is_partial(b) })
    let best = match sort_runs(ranked).get(0) {
      Some(r) => fmt_pct(r.pass_rate())
      None => "n/a"
    }
    sb.write_string(
      "<div class=\"card\"><h3><a href=\"benchmarks/\{esc(b.id)}/index.html\">\{esc(b.name)}</a></h3><p>\{ranked.length()} ranked runs</p><p>Best pass rate \{best}</p></div>\n",
    )
  }
  sb.write_string("</div>\n<h2>Agents</h2>\n<ul>\n")
  for a in site.agents {
    sb.write_string(
      "<li><a href=\"\{agent_href("", a.id)}\">\{esc(a.name)}</a></li>\n",
    )
  }
  sb.write_string("</ul>\n<h2>Latest runs</h2>\n")
  let latest : Array[@model.Run] = []
  for r in site.runs {
    let mut i = latest.length()
    while i > 0 && r.created_ms > latest[i - 1].created_ms {
      i -= 1
    }
    latest.insert(i, r)
  }
  sb.write_string("<ul class=\"latest\">\n")
  for i in 0..<(if latest.length() < 10 { latest.length() } else { 10 }) {
    let r = latest[i]
    sb.write_string(
      "<li>\{fmt_date(r.created_ms)} <a href=\"\{run_href("", r)}\">\{esc(r.id)}</a> \{esc(r.benchmark)} \{fmt_pct(r.pass_rate())}</li>\n",
    )
  }
  sb.write_string("</ul>\n<h2>Latest posts</h2>\n")
  let posts : Array[@model.Post] = []
  for p in site.posts {
    let mut i = posts.length()
    while i > 0 && p.date > posts[i - 1].date {
      i -= 1
    }
    posts.insert(i, p)
  }
  sb.write_string(
    post_list(
      posts[:if posts.length() < 3 { posts.length() } else { 3 }].to_owned(),
      "",
    ),
  )
  layout("Home", 0, sb.to_string())
}

///|
/// Render every page; each entry is (relative output path, html).
pub fn render_site(
  site : @model.Site,
  source : TrajectorySource,
) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  out.push(("index.html", home_page(site)))
  for b in site.benchmarks {
    out.push(("benchmarks/\{b.id}/index.html", benchmark_page(site, b)))
  }
  out.push(("agents/index.html", agents_index(site)))
  for a in site.agents {
    out.push(("agents/\{a.id}/index.html", agent_page(site, a)))
  }
  for r in site.runs {
    out.push(("runs/\{r.id}/index.html", run_page(site, r)))
    for t in r.trials {
      out.push(("runs/\{r.id}/\{t.id}/index.html", trial_page(r, t, source)))
    }
  }
  out.push(("blog/index.html", blog_index(site)))
  for p in site.posts {
    out.push(("blog/\{p.slug}/index.html", post_page(p)))
  }
  out
}
