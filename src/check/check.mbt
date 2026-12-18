///|
let allowed_benchmarks : Array[String] = [
  "swe-agi-v4", "programbench", "swe-bench-pro", "terminal-bench", "swe-bench-mbt",
]

///|
let allowed_top : Array[String] = [
  "benchmarks", "agents", "runs", ".github", ".git", ".gitignore", ".gitattributes",
  "README.md",
]

///|
let trial_files : Array[String] = [
  "result.json", "tests.json", "instruction.md",
]

///|
const MAX_FILE_BYTES : Int64 = 1048576L

///|
/// True for ids safe to embed in URLs and paths: `^[A-Za-z0-9._-]+$`, not
/// starting with `.`.
fn safe_id(s : String) -> Bool {
  if s.is_empty() || s[0] == '.' {
    return false
  }
  for c in s {
    let ok = (c >= 'a' && c <= 'z') ||
      (c >= 'A' && c <= 'Z') ||
      (c >= '0' && c <= '9') ||
      c == '.' ||
      c == '_' ||
      c == '-'
    if !ok {
      return false
    }
  }
  true
}

///|
fn is_hex40(s : String) -> Bool {
  if s.length() != 40 {
    return false
  }
  for c in s {
    if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) {
      return false
    }
  }
  true
}

///|
/// `owner/name` with both halves safe ids.
fn is_dataset(s : String) -> Bool {
  let parts = s.split("/").map(p => p.to_owned()).collect()
  parts.length() == 2 && safe_id(parts[0]) && safe_id(parts[1])
}

///|
async fn is_dir(p : String) -> Bool {
  @fs.exists(p) && @fs.kind(p) == Directory
}

///|
/// Sorted directory listing; a failure becomes a path-named error.
async fn list_dir(
  path : String,
  rel : String,
  errs : Array[String],
) -> Array[String] {
  @fs.readdir(path, sort=true) catch {
    e => {
      errs.push("\{rel}: \{e}")
      []
    }
  }
}

///|
async fn read_text(p : String) -> String {
  @fs.read_file(p).text()
}

///|
/// Validates a submissions checkout; returns error messages (paths relative
/// to `data`). An empty array means the data is valid.
pub async fn check_data(data : String) -> Array[String] {
  let errs : Array[String] = []
  guard is_dir(data) else { return ["\{data}: not a directory"] }
  for name in list_dir(data, ".", errs) {
    if !allowed_top.contains(name) {
      errs.push("\{name}: unexpected top-level entry")
    }
  }
  let benchmarks : Array[String] = []
  if is_dir(data + "/benchmarks") {
    for id in list_dir(data + "/benchmarks", "benchmarks", errs) {
      let rel = "benchmarks/\{id}"
      if !safe_id(id) {
        errs.push("\{rel}: unsafe id")
        continue
      }
      if !allowed_benchmarks.contains(id) {
        errs.push("\{rel}: unknown benchmark id")
        continue
      }
      benchmarks.push(id)
      let f = data + "/" + rel + "/benchmark.toml"
      if !@fs.exists(f) {
        errs.push("\{rel}/benchmark.toml: missing")
        continue
      }
      let _ = @model.Benchmark::parse(id, read_text(f)) catch {
        e => {
          errs.push("\{rel}/benchmark.toml: \{e}")
          continue
        }
      }
    }
  }
  if is_dir(data + "/agents") {
    for id in list_dir(data + "/agents", "agents", errs) {
      if !safe_id(id) {
        errs.push("agents/\{id}: unsafe id")
      }
    }
  }
  if is_dir(data + "/runs") {
    for id in list_dir(data + "/runs", "runs", errs) {
      check_run(data, id, benchmarks, errs) catch {
        e => errs.push("runs/\{id}: \{e}")
      }
    }
  }
  errs
}

///|
async fn check_run(
  data : String,
  folder : String,
  benchmarks : Array[String],
  errs : Array[String],
) -> Unit {
  let rel = "runs/\{folder}"
  if !safe_id(folder) {
    errs.push("\{rel}: unsafe id")
    return
  }
  let rj = rel + "/run.json"
  guard @fs.exists(data + "/" + rj) else {
    errs.push("\{rj}: missing")
    return
  }
  let run = @model.Run::parse(read_text(data + "/" + rj), []) catch {
    e => {
      errs.push("\{rj}: \{e}")
      return
    }
  }
  if run.id != folder {
    errs.push("\{rj}: id \"\{run.id}\" does not match folder \"\{folder}\"")
  }
  if !benchmarks.contains(run.benchmark) {
    errs.push("\{rj}: benchmark \"\{run.benchmark}\" does not exist")
  }
  if !safe_id(run.agent) {
    errs.push("\{rj}: unsafe agent id \"\{run.agent}\"")
  } else if !@fs.exists(data + "/agents/" + run.agent + "/README.md") {
    errs.push("agents/\{run.agent}/README.md: missing (agent of \{rj})")
  }
  let trial_ids : Array[String] = []
  let tdir = data + "/" + rel + "/trials"
  if is_dir(tdir) {
    for t in list_dir(tdir, "\{rel}/trials", errs) {
      let trel = "\{rel}/trials/\{t}"
      if !safe_id(t) {
        errs.push("\{trel}: unsafe id")
        continue
      }
      trial_ids.push(t)
      check_trial(data, trel, errs) catch {
        e => errs.push("\{trel}: \{e}")
      }
    }
  }
  match run.trajectories {
    None => errs.push("\{rj}: trajectories is missing or null")
    Some(tr) => {
      if !is_dataset(tr.dataset) {
        errs.push(
          "\{rj}: trajectories.dataset \"\{tr.dataset}\" is not owner/name",
        )
      }
      for t in tr.trials {
        if !trial_ids.contains(t) {
          errs.push(
            "\{rj}: trajectories.trials has \"\{t}\" with no trial folder",
          )
        }
      }
      let rev_ok = if tr.trials.is_empty() {
        tr.revision.is_empty() || is_hex40(tr.revision)
      } else {
        is_hex40(tr.revision)
      }
      if !rev_ok {
        errs.push(
          "\{rj}: trajectories.revision must be 40 lowercase hex characters",
        )
      }
    }
  }
}

///|
async fn check_trial(
  data : String,
  trel : String,
  errs : Array[String],
) -> Unit {
  let dir = data + "/" + trel
  if !is_dir(dir) {
    errs.push("\{trel}: not a directory")
    return
  }
  for f in list_dir(dir, trel, errs) {
    let frel = "\{trel}/\{f}"
    if !trial_files.contains(f) {
      errs.push("\{frel}: unexpected file")
    } else {
      let size = @fs.file_size(dir + "/" + f) catch {
        e => {
          errs.push("\{frel}: \{e}")
          0L
        }
      }
      if size > MAX_FILE_BYTES {
        errs.push("\{frel}: larger than 1 MiB")
      }
    }
  }
  guard @fs.exists(dir + "/result.json") else {
    errs.push("\{trel}/result.json: missing")
    return
  }
  let read = (f : String) => {
    let p = dir + "/" + f
    if @fs.exists(p) {
      let text = try {
        guard @fs.file_size(p) <= MAX_FILE_BYTES else { None }
        Some(read_text(p))
      } catch {
        e => {
          errs.push("\{trel}/\{f}: \{e}")
          None
        }
      }
      text
    } else {
      None
    }
  }
  // Parse each file separately so the error names the failing one.
  let result = read("result.json")
  if result is Some(r) {
    let trial = @model.Trial::parse(r, None, None) catch {
      e => {
        errs.push("\{trel}/result.json: \{e}")
        return
      }
    }
    if !safe_id(trial.id) {
      errs.push("\{trel}/result.json: unsafe trial id \"\{trial.id}\"")
    }
  }
  if read("tests.json") is Some(t) {
    let _ = @model.Trial::parse(result.unwrap_or("{}"), Some(t), None) catch {
      e => {
        errs.push("\{trel}/tests.json: \{e}")
        return
      }
    }
  }
}
