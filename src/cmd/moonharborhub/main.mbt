///|
const USAGE : String =
  #|usage:
  #|  moonharborhub build --data <dir> --out <dir> [--blog <dir>=blog] [--static <dir>=static] [--trajectories <dir>]
  #|  moonharborhub check --data <dir>
  #|  moonharborhub serve --dir <dir> [--port 8080]

///|
/// Parses `--name value` pairs; fails on unknown or valueless options.
fn parse_opts(
  args : ArrayView[String],
  known : Array[String],
) -> Map[String, String] raise {
  let m : Map[String, String] = Map([])
  let mut i = 0
  while i < args.length() {
    let a = args[i]
    guard a.has_prefix("--") && known.contains(a[2:].to_owned()) else {
      fail("unknown argument: \{a}")
    }
    guard i + 1 < args.length() else { fail("missing value for \{a}") }
    m[a[2:].to_owned()] = args[i + 1]
    i += 2
  }
  m
}

///|
fn require(m : Map[String, String], k : String) -> String raise {
  match m.get(k) {
    Some(v) => v
    None => fail("missing required option --\{k}")
  }
}

///|
fn parent_of(path : String) -> String? {
  match path.rev_find("/") {
    Some(i) => Some(path[:i].to_owned())
    None => None
  }
}

///|
async fn run_cmd(prog : String, args : Array[String]) -> Unit raise {
  let code = @process.run(prog, args)
  guard code == 0 else { fail("\{prog} \{args[0]} failed with status \{code}") }
}

///|
async fn build(args : ArrayView[String]) -> Unit raise {
  let o = parse_opts(args, ["data", "out", "blog", "static", "trajectories"])
  let data = require(o, "data")
  let out = require(o, "out")
  let blog = o.get("blog").unwrap_or("blog")
  let static_dir = o.get("static").unwrap_or("static")
  let cwd = @env.current_dir().unwrap_or(".")
  let inputs = [("--data", data), ("--static", static_dir), ("--blog", blog)]
  if o.get("trajectories") is Some(t) {
    inputs.push(("--trajectories", t))
  }
  if find_conflict(out, inputs, cwd) is Some((name, p)) {
    fail("refusing to replace --out \{out}: it is or contains \{name} (\{p})")
  }
  let site = @load.load_site(data, blog)
  let source = if o.get("trajectories") is Some(_) {
    @pages.TrajectorySource::Local
  } else {
    @pages.TrajectorySource::HuggingFace
  }
  let tmp = out + ".tmp"
  run_cmd("rm", ["-rf", tmp])
  @fs.mkdir(tmp, recursive=true)
  let pages = @pages.render_site(site, source)
  for page in pages {
    let (path, html) = page
    guard !path.contains("..") && !path.has_prefix("/") else {
      fail("refusing to write page outside output: \{path}")
    }
    if parent_of(path) is Some(dir) {
      @fs.mkdir(tmp + "/" + dir, recursive=true)
    }
    @fs.write_file(tmp + "/" + path, html)
  }
  @fs.mkdir(tmp + "/assets", recursive=true)
  for f in @fs.readdir(static_dir, sort=true) {
    if !f.has_suffix(".test.mjs") {
      run_cmd("cp", ["-R", static_dir + "/" + f, tmp + "/assets/" + f])
    }
  }
  if o.get("trajectories") is Some(t) {
    run_cmd("cp", ["-R", t, tmp + "/trajectories"])
  }
  run_cmd("rm", ["-rf", out])
  @fs.rename(tmp, out)
  println("Built \{pages.length()} pages into \{out}")
}

///|
async fn check(args : ArrayView[String]) -> Unit raise {
  let o = parse_opts(args, ["data"])
  let data = require(o, "data")
  let errs = @check.check_data(data)
  if errs.length() > 0 {
    for e in errs {
      println(e)
    }
    @env.exit(1)
  }
  let site = @load.load_site(data, "\{data}/.no-blog")
  println(
    "OK: \{site.benchmarks.length()} benchmarks, \{site.agents.length()} agents, \{site.runs.length()} runs",
  )
}

///|
fn content_type(path : String) -> String {
  if path.has_suffix(".html") {
    "text/html; charset=utf-8"
  } else if path.has_suffix(".css") {
    "text/css; charset=utf-8"
  } else if path.has_suffix(".js") {
    "text/javascript; charset=utf-8"
  } else if path.has_suffix(".json") {
    "application/json"
  } else if path.has_suffix(".svg") {
    "image/svg+xml"
  } else if path.has_suffix(".png") {
    "image/png"
  } else {
    "application/octet-stream"
  }
}

///|
async fn send(
  conn : @http.ServerConnection,
  code : Int,
  reason : String,
  kind : String,
  body : Bytes,
) -> Unit {
  conn.send_response(code, reason, extra_headers={
    "Content-Type": kind,
    "Content-Length": body.length().to_string(),
    "X-Content-Type-Options": "nosniff",
  })
  conn.write(body)
  conn.end_response()
}

///|
/// Maps a request target to a file under `dir`, or None when unsafe.
fn resolve(dir : String, target : String) -> String? {
  let path = match target.find("?") {
    Some(i) => target[:i].to_owned()
    None => target
  }
  if !path.has_prefix("/") ||
    path.contains("..") ||
    path.contains("\\") ||
    path.contains("\u{0}") ||
    path.contains("//") {
    return None
  }
  Some(dir + (if path.has_suffix("/") { path + "index.html" } else { path }))
}

///|
async fn serve(args : ArrayView[String]) -> Unit raise {
  let o = parse_opts(args, ["dir", "port"])
  let dir = require(o, "dir")
  let port = o.get("port").unwrap_or("8080")
  let addr = @socket.Addr::parse("127.0.0.1:\{port}")
  let server = @http.Server(addr, reuse_addr=true)
  println("Serving \{dir} at http://127.0.0.1:\{port}/")
  server.run_forever(allow_failure=true, (request, _body, conn) => {
    guard request.meth is Get else {
      send(
        conn,
        405,
        "Method Not Allowed",
        "text/plain",
        b"method not allowed\n",
      )
    }
    let not_found = () => send(
      conn,
      404,
      "Not Found",
      "text/plain",
      b"not found\n",
    )
    match resolve(dir, request.path) {
      None => not_found()
      Some(file) =>
        if @fs.exists(file) && @fs.kind(file) == Regular {
          let body = @fs.read_file(file).binary()
          send(conn, 200, "OK", content_type(file), body)
        } else {
          not_found()
        }
    }
  })
}

///|
async fn main {
  let args = @env.args()[1:]
  try {
    guard args.length() > 0 else { fail(USAGE) }
    match args[0] {
      "build" => build(args[1:])
      "check" => check(args[1:])
      "serve" => serve(args[1:])
      _ => fail(USAGE)
    }
  } catch {
    e => {
      println("moonharborhub: \{e}")
      @env.exit(1)
    }
  }
}
