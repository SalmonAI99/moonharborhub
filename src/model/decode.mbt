///|
fn str_of(j : Json, key : String, default~ : String = "") -> String {
  match j {
    Object(o) =>
      match o.get(key) {
        Some(String(s)) => s
        _ => default
      }
    _ => default
  }
}

///|
fn num_of(j : Json, key : String) -> Double {
  match j {
    Object(o) =>
      match o.get(key) {
        Some(Number(n, ..)) => n
        _ => 0.0
      }
    _ => 0.0
  }
}

///|
fn bool_of(j : Json, key : String) -> Bool {
  match j {
    Object(o) =>
      match o.get(key) {
        Some(True) => true
        _ => false
      }
    _ => false
  }
}

///|
fn field(j : Json, key : String) -> Json {
  match j {
    Object(o) => o.get(key).unwrap_or(Json::null())
    _ => Json::null()
  }
}

///|
fn strings_of(j : Json, key : String) -> Array[String] {
  match field(j, key) {
    Array(a) =>
      a.filter_map(x => {
        match x {
          String(s) => Some(s)
          _ => None
        }
      })
    _ => []
  }
}

///|
fn int64_of(j : Json, key : String) -> Int64 {
  match field(j, key) {
    Number(n, ..) => n.to_int64()
    String(s) => @string.parse_int64(s) catch { _ => 0L }
    _ => 0L
  }
}

///|
/// Splits a leading `---` block of `key: value` lines from the body.
pub fn split_front_matter(text : String) -> (Map[String, String], String) {
  let meta : Map[String, String] = Map([])
  guard text.strip_prefix("---\n") is Some(rest) else { return (meta, text) }
  let lines = rest.split("\n").collect()
  let mut end = -1
  for i, l in lines {
    if l.trim_end(chars="\r") == "---" {
      end = i
      break
    }
  }
  if end < 0 {
    return (Map([]), text)
  }
  for i in 0..<end {
    let l = lines[i]
    match l.find(":") {
      Some(p) => {
        let k = l.clamped_view(start=0, end=p).trim(chars=" \t\r").to_owned()
        let v = l.clamped_view(start=p + 1).trim(chars=" \t\r").to_owned()
        if !k.is_empty() {
          meta[k] = v
        }
      }
      None => ()
    }
  }
  let body = StringBuilder()
  for i in (end + 1)..<lines.length() {
    if i > end + 1 {
      body.write_char('\n')
    }
    body.write_string(lines[i].to_owned())
  }
  (meta, body.to_string())
}

///|
pub fn Benchmark::parse(id : String, toml : String) -> Benchmark raise {
  guard @toml.parse(toml) is TomlTable(t) else {
    fail("benchmark.toml: expected a table")
  }
  let s = (k : String) => {
    match t.get(k) {
      Some(TomlString(v)) => v
      _ => ""
    }
  }
  let task_count = match t.get("task_count") {
    Some(TomlInteger(n)) => n.to_int()
    _ => 0
  }
  {
    id,
    name: if s("name").is_empty() {
      id
    } else {
      s("name")
    },
    description: s("description"),
    homepage: s("homepage"),
    task_count,
  }
}

///|
pub fn Agent::parse(id : String, readme : String) -> Agent {
  let (m, body) = split_front_matter(readme)
  {
    id,
    name: m.get("name").unwrap_or(id),
    homepage: m.get("homepage").unwrap_or(""),
    repo: m.get("repo").unwrap_or(""),
    intro_md: body,
    stub: false,
  }
}

///|
pub fn Trial::parse(
  result_json : String,
  tests_json : String?,
  instruction : String?,
) -> Trial raise {
  let j = @json.parse(result_json)
  let outcome = field(j, "outcome")
  let score = field(outcome, "score")
  let tests : Array[TestCase] = match tests_json {
    Some(s) =>
      match field(@json.parse(s), "tests") {
        Array(a) =>
          a.map(c => {
            suite: str_of(c, "suite"),
            name: str_of(c, "name"),
            status: str_of(c, "status"),
            message: str_of(c, "message"),
          })
        _ => []
      }
    None => []
  }
  {
    id: str_of(j, "id"),
    task: str_of(j, "task"),
    reason: str_of(outcome, "reason"),
    steps: num_of(outcome, "steps").to_int(),
    passed: bool_of(score, "passed"),
    reward: num_of(score, "reward"),
    elapsed_ms: int64_of(j, "elapsed_ms"),
    error: str_of(j, "error"),
    tests,
    instruction: instruction.unwrap_or(""),
  }
}

///|
pub fn Run::parse(run_json : String, trials : Array[Trial]) -> Run raise {
  let j = @json.parse(run_json)
  guard num_of(j, "version") == 2.0 else {
    fail("run.json: unsupported version")
  }
  let c = field(j, "config")
  let tr = field(j, "trajectories")
  let trajectories = match tr {
    Object(_) =>
      Some({
        dataset: str_of(tr, "dataset"),
        revision: str_of(tr, "revision"),
        trials: strings_of(tr, "trials"),
      })
    _ => None
  }
  {
    id: str_of(j, "id"),
    benchmark: str_of(j, "benchmark"),
    agent: str_of(j, "agent"),
    agent_name: str_of(j, "agent_name"),
    agent_version: str_of(j, "agent_version"),
    agent_image: str_of(j, "agent_image"),
    model: str_of(j, "model"),
    created_ms: int64_of(j, "created_ms"),
    job: str_of(j, "job"),
    tasks: strings_of(j, "tasks"),
    config: {
      samples: num_of(c, "samples").to_int(),
      steps: num_of(c, "steps").to_int(),
      timeout: num_of(c, "timeout").to_int(),
      network: bool_of(c, "network"),
      inference_only: bool_of(c, "inference_only"),
      concurrency: num_of(c, "concurrency").to_int(),
      forward: strings_of(c, "forward"),
      dataset: str_of(c, "dataset"),
    },
    trajectories,
    trials,
  }
}

///|
pub fn Post::parse(file_name : String, text : String) -> Post {
  let (m, body) = split_front_matter(text)
  let slug = file_name
    .strip_suffix(".md")
    .map(s => s.to_owned())
    .unwrap_or(file_name)
  {
    slug,
    title: m.get("title").unwrap_or(slug),
    date: m.get("date").unwrap_or(""),
    summary: m.get("summary").unwrap_or(""),
    body_md: body,
  }
}
