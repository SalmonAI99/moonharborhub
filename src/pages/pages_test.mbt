///|
fn tasks22() -> Array[String] {
  let a : Array[String] = []
  for i in 0..<22 {
    a.push("t\{i}")
  }
  a
}

///|
fn mk_trial(
  id : String,
  passed : Bool,
  error : String,
  tests : Array[@model.TestCase],
) -> @model.Trial {
  {
    id,
    task: "csv",
    reason: "done",
    steps: 3,
    passed,
    reward: if passed {
      1.0
    } else {
      0.0
    },
    elapsed_ms: 2500L,
    error,
    tests,
    instruction: "Do **it**",
  }
}

///|
fn mk_run(
  id : String,
  created : Int64,
  tasks : Array[String],
  trials : Array[@model.Trial],
  traj : @model.TrajectoryRef?,
) -> @model.Run {
  {
    id,
    benchmark: "swe-agi-v4",
    agent: "openseek",
    agent_name: "moonharbor-openseek:0.9.2",
    agent_version: "0.9.2",
    agent_image: "sha256:abc",
    model: "deepseek-flash",
    created_ms: created,
    job: "job1",
    tasks,
    config: {
      samples: 1,
      steps: 20,
      timeout: 120,
      network: false,
      inference_only: true,
      concurrency: 2,
      forward: ["DEEPSEEK_API_KEY"],
      dataset: "swe-agi-v4",
    },
    trajectories: traj,
    trials,
  }
}

///|
fn fixture() -> @model.Site {
  let tc : @model.TestCase = {
    suite: "s",
    name: "a<b",
    status: "fail",
    message: "m",
  }
  let traj : @model.TrajectoryRef = {
    dataset: "o/n",
    revision: "abc",
    trials: ["t"],
  }
  {
    benchmarks: [
      {
        id: "swe-agi-v4",
        name: "SWE AGI v4",
        description: "desc",
        homepage: "https://example.com",
        task_count: 22,
      },
    ],
    agents: [
      {
        id: "openseek",
        name: "OpenSeek",
        homepage: "https://h.example",
        repo: "https://r.example",
        intro_md: "<script>x</script>",
        stub: false,
      },
      {
        id: "nop2",
        name: "Nop2",
        homepage: "",
        repo: "",
        intro_md: "",
        stub: true,
      },
    ],
    runs: [
      mk_run(
        "r",
        1797342012302L,
        tasks22(),
        [mk_trial("t", false, "\"&\"", [tc]), mk_trial("u", true, "", [])],
        Some(traj),
      ),
      mk_run(
        "hi",
        1797000000000L,
        tasks22(),
        [mk_trial("t", true, "", [])],
        None,
      ),
      mk_run(
        "part",
        1797400000000L,
        ["csv"],
        [mk_trial("t", true, "", [])],
        None,
      ),
    ],
    posts: [
      {
        slug: "intro",
        title: "Intro",
        date: "2026-12-01",
        summary: "sum",
        body_md: "# Hello",
      },
    ],
  }
}

///|
fn page(pages : Array[(String, String)], path : String) -> String {
  for p in pages {
    if p.0 == path {
      return p.1
    }
  }
  abort("missing page " + path)
}

///|
test "paths" {
  let pages = @pages.render_site(fixture(), HuggingFace)
  let paths = pages.map(fn(p) { p.0 })
  for
    p in [
      "index.html", "benchmarks/swe-agi-v4/index.html", "agents/index.html", "agents/openseek/index.html",
      "agents/nop2/index.html", "runs/r/index.html", "runs/r/t/index.html", "runs/r/u/index.html",
      "runs/hi/index.html", "runs/part/t/index.html", "blog/index.html", "blog/intro/index.html",
    ] {
    assert_true(paths.contains(p))
  }
}

///|
test "relative links" {
  let pages = @pages.render_site(fixture(), Local)
  for p in pages {
    assert_false(p.1.contains("href=\"/"))
    assert_false(p.1.contains("src=\"/"))
  }
  assert_true(
    page(pages, "runs/r/t/index.html").contains(
      "href=\"../../../assets/site.css\"",
    ),
  )
  assert_true(
    page(pages, "runs/r/t/index.html").contains("../../../assets/trajectory.js"),
  )
  assert_true(page(pages, "index.html").contains("href=\"assets/site.css\""))
}

///|
test "leaderboard order and partial" {
  let h = page(
    @pages.render_site(fixture(), Local),
    "benchmarks/swe-agi-v4/index.html",
  )
  let pi = h.find("Partial runs").unwrap()
  let hi = h.find("runs/hi/index.html").unwrap()
  let ri = h.find("runs/r/index.html").unwrap()
  let pa = h.find("runs/part/index.html").unwrap()
  assert_true(hi < ri && ri < pi && pi < pa)
  assert_true(h.contains("100.0%"))
  assert_true(h.contains("50.0%"))
  assert_true(h.contains("partial (1/22 tasks)"))
  assert_true(h.contains("2026-12-"))
  assert_false(h[:pi].contains("partial (1/22"))
}

///|
test "escaping" {
  let pages = @pages.render_site(fixture(), Local)
  assert_true(
    page(pages, "agents/openseek/index.html").contains("&lt;script&gt;"),
  )
  let t = page(pages, "runs/r/t/index.html")
  assert_true(t.contains("a&lt;b"))
  assert_true(t.contains("&quot;&amp;&quot;"))
  for p in pages {
    assert_false(p.1.contains("<script>x"))
  }
  assert_true(
    page(pages, "agents/nop2/index.html").contains("No description yet."),
  )
}

///|
test "trajectory url" {
  let hf = page(
    @pages.render_site(fixture(), HuggingFace),
    "runs/r/t/index.html",
  )
  assert_true(
    hf.contains(
      "data-src=\"https://huggingface.co/datasets/o/n/resolve/abc/runs/r/trials/t/trajectory.json\"",
    ),
  )
  let lo = page(@pages.render_site(fixture(), Local), "runs/r/t/index.html")
  assert_true(
    lo.contains(
      "data-src=\"../../../trajectories/runs/r/trials/t/trajectory.json\"",
    ),
  )
  let no = page(@pages.render_site(fixture(), Local), "runs/r/u/index.html")
  assert_true(no.contains("No trajectory recorded"))
  assert_false(no.contains("data-src"))
}

///|
test "agent page partial label" {
  let h = page(
    @pages.render_site(fixture(), Local),
    "agents/openseek/index.html",
  )
  assert_true(h.contains("partial (1/22 tasks)"))
}

///|
test "blog newest first" {
  let s = fixture()
  let site : @model.Site = {
    ..s,
    posts: [
      {
        slug: "old",
        title: "Old",
        date: "2026-01-01",
        summary: "",
        body_md: "",
      },
      {
        slug: "new",
        title: "New",
        date: "2026-06-01",
        summary: "",
        body_md: "",
      },
    ],
  }
  let h = page(@pages.render_site(site, Local), "blog/index.html")
  assert_true(h.find("blog/new/").unwrap() < h.find("blog/old/").unwrap())
}
