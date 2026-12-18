///|
async fn read_text(path : String) -> String {
  @fs.read_file(path).text()
}

///|
/// Symbolic links and special files are skipped: only plain files and
/// folders of the checkout are read.
async fn is_file(path : String) -> Bool {
  (@fs.kind(path, follow_symlink=false) == Regular) catch {
    _ => false
  }
}

///|
async fn is_dir(path : String) -> Bool {
  (@fs.kind(path, follow_symlink=false) == Directory) catch {
    _ => false
  }
}

///|
async fn read_opt(path : String) -> String? {
  if is_file(path) {
    Some(read_text(path))
  } else {
    None
  }
}

///|
async fn load_trials(dir : String) -> Array[@model.Trial] {
  let out = []
  guard is_dir(dir) else { return out }
  for id in @fs.readdir(dir, sort=true) {
    let d = dir + "/" + id
    guard is_dir(d) && is_file(d + "/result.json") else { continue }
    out.push(
      @model.Trial::parse(
        read_text(d + "/result.json"),
        read_opt(d + "/tests.json"),
        read_opt(d + "/instruction.md"),
      ),
    )
  }
  out
}

///|
/// Reads a submissions checkout (`data`) and blog directory into a `Site`.
/// Agents referenced by a run but lacking a README become stubs.
pub async fn load_site(data : String, blog : String) -> @model.Site {
  let benchmarks = []
  if is_dir(data + "/benchmarks") {
    for id in @fs.readdir(data + "/benchmarks", sort=true) {
      let f = data + "/benchmarks/" + id + "/benchmark.toml"
      if is_dir(data + "/benchmarks/" + id) && is_file(f) {
        benchmarks.push(@model.Benchmark::parse(id, read_text(f)))
      }
    }
  }
  let agents : Array[@model.Agent] = []
  if is_dir(data + "/agents") {
    for id in @fs.readdir(data + "/agents", sort=true) {
      let f = data + "/agents/" + id + "/README.md"
      if is_dir(data + "/agents/" + id) && is_file(f) {
        agents.push(@model.Agent::parse(id, read_text(f)))
      }
    }
  }
  let runs : Array[@model.Run] = []
  if is_dir(data + "/runs") {
    for id in @fs.readdir(data + "/runs", sort=true) {
      let d = data + "/runs/" + id
      guard is_dir(d) && is_file(d + "/run.json") else { continue }
      runs.push(
        @model.Run::parse(
          read_text(d + "/run.json"),
          load_trials(d + "/trials"),
        ),
      )
    }
  }
  for r in runs {
    if !agents.iter().any(a => a.id == r.agent) {
      agents.push({
        id: r.agent,
        name: r.agent,
        homepage: "",
        repo: "",
        intro_md: "",
        stub: true,
      })
    }
  }
  agents.sort_by_key(a => a.id)
  benchmarks.sort_by_key(b => b.id)
  runs.sort_by(fn(a, b) { b.created_ms.compare(a.created_ms) })
  let posts = []
  if @fs.exists(blog) {
    for f in @fs.readdir(blog, sort=true) {
      if f.has_suffix(".md") && is_file(blog + "/" + f) {
        posts.push(@model.Post::parse(f, read_text(blog + "/" + f)))
      }
    }
  }
  posts.sort_by(fn(a, b) { b.date.compare(a.date) })
  { benchmarks, agents, runs, posts, }
}
