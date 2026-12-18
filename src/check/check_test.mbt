///|
async fn fresh_copy(name : String) -> String {
  let dst = "_build/check_test/" + name
  @process.run("rm", ["-rf", dst]) |> ignore
  @process.run("mkdir", ["-p", "_build/check_test"]) |> ignore
  @process.run("cp", ["-R", "testdata/submissions", dst]) |> ignore
  dst
}

///|
fn has_error(errs : Array[String], needle : String) -> Bool {
  errs.iter().any(e => e.contains(needle))
}

///|
async test "fixture has exactly the missing README error" {
  let errs = @check.check_data("testdata/submissions")
  assert_eq(errs.length(), 1)
  assert_true(errs[0].contains("agents/ghostagent/README.md"))
}

///|
async test "extra trial file is rejected" {
  let d = fresh_copy("extra")
  let p = d + "/runs/1797342012302-eab2-openseek/trials/mh-1/agent.stdout"
  @fs.write_file(p, "x")
  let errs = @check.check_data(d)
  assert_true(has_error(errs, "trials/mh-1/agent.stdout"))
}

///|
async test "run id must equal folder" {
  let d = fresh_copy("badid")
  let p = d + "/runs/1797342012302-eab2-openseek/run.json"
  let t = @fs.read_file(p).text()
  @fs.write_file(
    p,
    t.replace_all(
      old="\"id\":\"1797342012302-eab2-openseek\"",
      new="\"id\":\"zzz\"",
    ),
  )
  let errs = @check.check_data(d)
  assert_true(has_error(errs, "runs/1797342012302-eab2-openseek/run.json"))
  assert_true(has_error(errs, "id"))
}

///|
async test "unknown benchmark id" {
  let d = fresh_copy("badbench")
  @process.run("mkdir", ["-p", d + "/benchmarks/swe-agi"]) |> ignore
  @fs.write_file(d + "/benchmarks/swe-agi/benchmark.toml", "name = \"x\"\n")
  let errs = @check.check_data(d)
  assert_true(has_error(errs, "benchmarks/swe-agi"))
}

///|
async test "run referencing unknown benchmark" {
  let d = fresh_copy("runbench")
  let p = d + "/runs/1797342012302-eab2-openseek/run.json"
  let t = @fs.read_file(p).text()
  @fs.write_file(
    p,
    t.replace_all(
      old="\"benchmark\":\"terminal-bench\"",
      new="\"benchmark\":\"nope\"",
    ),
  )
  assert_true(has_error(@check.check_data(d), "benchmark"))
}

///|
async test "unsafe ids and bad revision" {
  let d = fresh_copy("unsafe")
  @process.run("mkdir", ["-p", d + "/agents/bad id"]) |> ignore
  @fs.write_file(d + "/agents/bad id/README.md", "x")
  @process.run("mkdir", ["-p", d + "/stray"]) |> ignore
  let p = d + "/runs/1797342012302-eab2-openseek/run.json"
  let t = @fs.read_file(p).text()
  @fs.write_file(
    p,
    t.replace_all(old="0123456789abcdef0123456789abcdef01234567", new="XYZ"),
  )
  let errs = @check.check_data(d)
  assert_true(has_error(errs, "agents/bad id"))
  assert_true(has_error(errs, "stray"))
  assert_true(has_error(errs, "revision"))
}

///|
async test "git metadata at top level is allowed" {
  let d = fresh_copy("git")
  @process.run("mkdir", ["-p", d + "/.git"]) |> ignore
  @fs.write_file(d + "/.git/HEAD", "ref: refs/heads/main\n")
  @fs.write_file(d + "/.gitignore", "x\n")
  @fs.write_file(d + "/.gitattributes", "x\n")
  assert_eq(@check.check_data(d).length(), 1)
}

///|
async test "io error is reported with its path and others survive" {
  let d = fresh_copy("ioerr")
  let r = d + "/runs/1797342012302-eab2-openseek"
  @process.run("rm", [r + "/run.json"]) |> ignore
  @process.run("mkdir", [r + "/run.json"]) |> ignore
  let g = d + "/runs/1797300000000-aa11-ghostagent/trials"
  @process.run("rm", [g + "/mh-3/result.json"]) |> ignore
  @process.run("mkdir", [g + "/mh-3/result.json"]) |> ignore
  // A second bad trial after the I/O failure must still be reported.
  @process.run("mkdir", ["-p", g + "/zz"]) |> ignore
  @fs.write_file(g + "/zz/agent.stdout", "x")
  let errs = @check.check_data(d)
  assert_true(has_error(errs, "runs/1797342012302-eab2-openseek/run.json: "))
  assert_true(
    has_error(
      errs, "runs/1797300000000-aa11-ghostagent/trials/mh-3/result.json: ",
    ),
  )
  assert_true(
    has_error(errs, "runs/1797300000000-aa11-ghostagent/trials/zz/agent.stdout"),
  )
  assert_true(has_error(errs, "agents/ghostagent/README.md"))
}
