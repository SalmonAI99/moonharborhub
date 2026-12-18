///|
fn agents_index(site : @model.Site) -> String {
  let root = root_of(1)
  let sb = StringBuilder()
  sb.write_string("<h1>Agents</h1>\n<ul class=\"agents\">\n")
  for a in site.agents {
    let ids : Array[String] = []
    for r in site.runs {
      if r.agent == a.id && !ids.contains(r.benchmark) {
        ids.push(r.benchmark)
      }
    }
    let list = ids.map(fn(i) { esc(i) }).join(", ")
    sb.write_string(
      "<li><a href=\"\{agent_href(root, a.id)}\">\{esc(a.name)}</a> <span class=\"muted\">\{list}</span></li>\n",
    )
  }
  sb.write_string("</ul>\n")
  layout("Agents", 1, sb.to_string())
}

///|
fn agent_page(site : @model.Site, a : @model.Agent) -> String {
  let root = root_of(2)
  let sb = StringBuilder()
  sb.write_string("<h1>\{esc(a.name)}</h1>\n")
  if a.stub {
    sb.write_string("<p>No description yet.</p>\n")
  } else {
    sb.write_string(@markdown.render(a.intro_md))
  }
  let hp = ext_link("Homepage", a.homepage)
  let rp = ext_link("Repository", a.repo)
  sb.write_string("<p>\{hp} \{rp}</p>\n")
  for b in site.benchmarks {
    let runs = sort_runs(
      site.runs.filter(fn(r) { r.agent == a.id && r.benchmark == b.id }),
    )
    if runs.is_empty() {
      continue
    }
    sb.write_string("<h2>\{esc(b.name)}</h2>\n")
    sb.write_string(
      "<table class=\"runs\">\n<thead><tr><th>Version</th><th>Model</th><th>Pass rate</th><th>Status</th><th>Date</th><th>Run</th></tr></thead>\n<tbody>\n",
    )
    for r in runs {
      let status = if r.is_partial(b) { partial_label(r, b) } else { "ranked" }
      sb.write_string(
        "<tr><td>\{esc(r.agent_version)}</td><td>\{esc(r.model)}</td><td>\{fmt_pct(r.pass_rate())}</td><td>\{status}</td><td>\{fmt_date(r.created_ms)}</td><td><a href=\"\{run_href(root, r)}\">run</a></td></tr>\n",
      )
    }
    sb.write_string("</tbody>\n</table>\n")
  }
  layout(a.name, 2, sb.to_string())
}
