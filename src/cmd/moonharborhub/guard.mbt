///|
/// Lexically normalizes `path` against `cwd` into an absolute path without
/// `.`, `..`, empty segments or trailing slashes.
fn normalize(path : String, cwd : String) -> String {
  let full = if path.has_prefix("/") { path } else { cwd + "/" + path }
  let parts : Array[String] = []
  for seg in full.split("/") {
    match seg.to_owned() {
      "" | "." => ()
      ".." => {
        let _ = parts.pop()
      }
      s => parts.push(s)
    }
  }
  "/" + parts.join("/")
}

///|
/// True when `out` equals `other` or is an ancestor of it.
fn covers(out : String, other : String) -> Bool {
  out == other || out == "/" || other.has_prefix(out + "/")
}

///|
/// Returns the first (name, path) that deleting `out` would destroy: the same
/// path or anything inside `out`, including the current directory.
fn find_conflict(
  out : String,
  others : Array[(String, String)],
  cwd : String,
) -> (String, String)? {
  let o = normalize(out, cwd)
  let all = [("current directory", cwd), ..others]
  for pair in all {
    if covers(o, normalize(pair.1, cwd)) {
      return Some(pair)
    }
  }
  None
}

///|
test "guard allows unrelated output" {
  let others = [("--data", "data"), ("--static", "/w/repo/static")]
  assert_eq(find_conflict("_site", others, "/w/repo"), None)
  assert_eq(find_conflict("/w/repo/_site/", others, "/w/repo"), None)
  assert_eq(find_conflict("/w/repo-site", others, "/w/repo"), None)
}

///|
test "guard refuses same, ancestor and cwd" {
  let cwd = "/w/repo"
  let others = [("--data", "data"), ("--static", "/w/repo/static")]
  assert_eq(find_conflict("data/", others, cwd), Some(("--data", "data")))
  assert_eq(
    find_conflict("./static/../data", others, cwd),
    Some(("--data", "data")),
  )
  let c = Some(("current directory", "/w/repo"))
  assert_eq(find_conflict(".", others, cwd), c)
  assert_eq(find_conflict("./", others, cwd), c)
  assert_eq(find_conflict("..", others, cwd), c)
  assert_eq(find_conflict("/w", others, cwd), c)
  assert_eq(find_conflict("/", others, cwd), c)
}
