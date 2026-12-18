///|
fn row(k : String, v : String) -> String {
  "<tr><th>\{k}</th><td>\{v}</td></tr>\n"
}

///|
fn run_page(site : @model.Site, r : @model.Run) -> String {
  let bname = match find_benchmark(site, r.benchmark) {
    Some(b) => b.name
    None => r.benchmark
  }
  let c = r.config
  let sb = StringBuilder()
  sb.write_string("<h1>Run \{esc(r.id)}</h1>\n<table class=\"info\">\n")
  sb.write_string(
    row(
      "Benchmark",
      "<a href=\"../../benchmarks/\{esc(r.benchmark)}/index.html\">\{esc(bname)}</a>",
    ),
  )
  sb.write_string(
    row(
      "Agent",
      "<a href=\"\{agent_href("../../", r.agent)}\">\{esc(r.agent)}</a>",
    ),
  )
  sb.write_string(row("Agent name", esc(r.agent_name)))
  sb.write_string(row("Version", esc(r.agent_version)))
  sb.write_string(row("Image digest", esc(r.agent_image)))
  sb.write_string(row("Model", esc(r.model)))
  sb.write_string(row("Date", fmt_date(r.created_ms)))
  sb.write_string(row("Job", esc(r.job)))
  sb.write_string(row("Samples", "\{c.samples}"))
  sb.write_string(row("Steps", "\{c.steps}"))
  sb.write_string(row("Timeout", "\{c.timeout}"))
  sb.write_string(row("Network", "\{c.network}"))
  sb.write_string(row("Inference only", "\{c.inference_only}"))
  sb.write_string(row("Concurrency", "\{c.concurrency}"))
  sb.write_string(row("Dataset", esc(c.dataset)))
  sb.write_string(
    row("Forwarded variables", c.forward.map(fn(v) { esc(v) }).join(", ")),
  )
  sb.write_string("</table>\n<h2>Summary</h2>\n")
  let mut total = 0L
  for t in r.trials {
    total += t.elapsed_ms
  }
  sb.write_string(
    "<p>Pass rate \{fmt_pct(r.pass_rate())} (\{passed_count(r)}/\{r.trials.length()}), total elapsed \{fmt_secs(total)} s</p>\n",
  )
  sb.write_string("<h2>Trials</h2>\n")
  sb.write_string(
    "<table class=\"trials\">\n<thead><tr><th>Task</th><th>Outcome</th><th>Passed</th><th>Reward</th><th>Steps</th><th>Elapsed (s)</th><th>Trial</th></tr></thead>\n<tbody>\n",
  )
  for t in r.trials {
    let mark = if t.passed { "✓" } else { "✗" }
    sb.write_string(
      "<tr><td>\{esc(t.task)}</td><td>\{esc(t.reason)}</td><td>\{mark}</td><td>\{t.reward}</td><td>\{t.steps}</td><td>\{fmt_secs(t.elapsed_ms)}</td><td><a href=\"\{esc(t.id)}/index.html\">trial</a></td></tr>\n",
    )
  }
  sb.write_string("</tbody>\n</table>\n")
  layout("Run \{r.id}", 2, sb.to_string())
}

///|
fn trajectory_url(
  r : @model.Run,
  t : @model.Trial,
  source : TrajectorySource,
) -> String? {
  match r.trajectories {
    Some(tr) if tr.trials.contains(t.id) =>
      match source {
        HuggingFace =>
          Some(
            "https://huggingface.co/datasets/\{tr.dataset}/resolve/\{tr.revision}/runs/\{r.id}/trials/\{t.id}/trajectory.json",
          )
        Local =>
          Some(
            "\{root_of(3)}trajectories/runs/\{r.id}/trials/\{t.id}/trajectory.json",
          )
      }
    _ => None
  }
}

///|
fn trial_page(
  r : @model.Run,
  t : @model.Trial,
  source : TrajectorySource,
) -> String {
  let sb = StringBuilder()
  sb.write_string("<h1>Trial \{esc(t.id)}</h1>\n")
  sb.write_string(
    "<p><a href=\"../index.html\">Run \{esc(r.id)}</a></p>\n<table class=\"info\">\n",
  )
  sb.write_string(row("Task", esc(t.task)))
  sb.write_string(row("Outcome", esc(t.reason)))
  sb.write_string(row("Passed", if t.passed { "✓" } else { "✗" }))
  sb.write_string(row("Reward", "\{t.reward}"))
  sb.write_string(row("Steps", "\{t.steps}"))
  sb.write_string(row("Elapsed (s)", fmt_secs(t.elapsed_ms)))
  sb.write_string(row("Error", esc(t.error)))
  sb.write_string("</table>\n<h2>Instruction</h2>\n")
  sb.write_string(@markdown.render(t.instruction))
  if !t.tests.is_empty() {
    sb.write_string(
      "<h2>Tests</h2>\n<table class=\"tests\">\n<thead><tr><th>Suite</th><th>Name</th><th>Status</th><th>Message</th></tr></thead>\n<tbody>\n",
    )
    for c in t.tests {
      sb.write_string(
        "<tr><td>\{esc(c.suite)}</td><td>\{esc(c.name)}</td><td>\{esc(c.status)}</td><td>\{esc(c.message)}</td></tr>\n",
      )
    }
    sb.write_string("</tbody>\n</table>\n")
  }
  sb.write_string("<h2>Trajectory</h2>\n")
  match trajectory_url(r, t, source) {
    Some(u) =>
      sb.write_string(
        "<section id=\"trajectory\" data-src=\"\{esc(u)}\"></section>\n",
      )
    None => sb.write_string("<p>No trajectory recorded</p>\n")
  }
  layout("Trial \{t.id}", 3, sb.to_string(), script=true)
}
