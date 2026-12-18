///|
async test "load fixture" {
  let site = @load.load_site("testdata/submissions", "testdata/blog")
  assert_eq(site.benchmarks.length(), 2)
  assert_eq(site.benchmarks[0].id, "swe-agi-v4")
  assert_eq(site.runs.length(), 2)
  assert_eq(site.runs[0].id, "1797342012302-eab2-openseek")
  assert_eq(site.runs[0].trials.length(), 2)
  assert_eq(site.runs[0].trials[1].tests.length(), 2)
  assert_eq(site.runs[0].trials[0].instruction, "Fix the git repo.")
  assert_eq(site.runs[1].trials.length(), 1)
  assert_eq(site.agents.length(), 2)
  let ghost = site.agents.iter().find_first(a => a.id == "ghostagent").unwrap()
  assert_eq(ghost.stub, true)
  let os = site.agents.iter().find_first(a => a.id == "openseek").unwrap()
  assert_eq(os.stub, false)
  assert_eq(os.name, "OpenSeek")
  assert_eq(site.posts.length(), 1)
  assert_eq(site.posts[0].slug, "2026-12-17-hello")
  let none = @load.load_site("testdata/submissions", "testdata/nope")
  assert_eq(none.posts.length(), 0)
}

///|
async test "symbolic links are skipped" {
  let d = "_build/load_test/symlinks"
  @process.run("rm", ["-rf", d]) |> ignore
  @process.run("mkdir", ["-p", "_build/load_test"]) |> ignore
  @process.run("cp", ["-R", "testdata/submissions", d]) |> ignore
  let run = d + "/runs/1797342012302-eab2-openseek"
  let t = run + "/trials/mh-1"
  @fs.write_file(d + "/outside.md", "OUTSIDE")
  @process.run("rm", [t + "/instruction.md"]) |> ignore
  @process.run("ln", ["-s", "../../../../outside.md", t + "/instruction.md"])
  |> ignore
  @process.run("ln", ["-s", "mh-1", run + "/trials/mh-9"]) |> ignore
  @process.run("ln", ["-s", "openseek", d + "/agents/linked"]) |> ignore
  let site = @load.load_site(d, "testdata/blog")
  assert_eq(site.runs[0].trials.length(), 2)
  assert_false(site.runs[0].trials[0].instruction.contains("OUTSIDE"))
  assert_false(site.agents.iter().any(a => a.id == "linked"))
}
