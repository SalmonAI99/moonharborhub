///|
fn runs_of(site : @model.Site, bid : String) -> Array[@model.Run] {
  site.runs.filter(fn(r) { r.benchmark == bid })
}

///|
/// Table rows for a set of runs. `rank` gives the first cell for each row.
fn run_rows(
  site : @model.Site,
  runs : Array[@model.Run],
  partial_label : (@model.Run) -> String?,
  root : String,
) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "<table class=\"runs\">\n<thead><tr><th>Rank</th><th>Agent</th><th>Version</th><th>Model</th><th>Pass rate</th><th>Passed</th><th>Date</th><th>Run</th></tr></thead>\n<tbody>\n",
  )
  let mut rank = 0
  for r in runs {
    rank += 1
    let first = match partial_label(r) {
      Some(l) => l
      None => "\{rank}"
    }
    sb.write_string(
      "<tr><td>\{esc(first)}</td><td><a href=\"\{agent_href(root, r.agent)}\">\{esc(r.agent)}</a></td><td>\{esc(r.agent_version)}</td><td>\{esc(r.model)}</td><td>\{fmt_pct(r.pass_rate())}</td><td>\{passed_count(r)}/\{r.trials.length()}</td><td>\{fmt_date(r.created_ms)}</td><td><a href=\"\{run_href(root, r)}\">run</a></td></tr>\n",
    )
  }
  ignore(site)
  sb.write_string("</tbody>\n</table>\n")
  sb.to_string()
}

///|
fn benchmark_page(site : @model.Site, b : @model.Benchmark) -> String {
  let root = root_of(2)
  let ranked : Array[@model.Run] = []
  let partial : Array[@model.Run] = []
  for r in runs_of(site, b.id) {
    if r.is_partial(b) {
      partial.push(r)
    } else {
      ranked.push(r)
    }
  }
  let sb = StringBuilder()
  sb.write_string("<h1>\{esc(b.name)}</h1>\n")
  sb.write_string("<p>\{esc(b.description)}</p>\n")
  let link = ext_link("Homepage", b.homepage)
  sb.write_string("<p>\{link} Tasks: \{b.task_count}</p>\n")
  sb.write_string("<h2>Leaderboard</h2>\n")
  sb.write_string(run_rows(site, sort_runs(ranked), fn(_) { None }, root))
  sb.write_string("<h2>Partial runs</h2>\n")
  let n = b.task_count
  sb.write_string(
    run_rows(
      site,
      sort_runs(partial),
      fn(r) {
        let seen : Map[String, Bool] = Map([])
        for t in r.tasks {
          seen[t] = true
        }
        Some("partial (\{seen.length()}/\{n} tasks)")
      },
      root,
    ),
  )
  layout(b.name, 2, sb.to_string())
}
