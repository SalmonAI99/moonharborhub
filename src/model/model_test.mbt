///|
test "front matter" {
  let (m, body) = @model.split_front_matter(
    "---\nname: OpenSeek\nrepo: https://x\n---\nHi",
  )
  inspect(m.get("name"), content="Some(OpenSeek)")
  inspect(m.get("repo"), content="Some(https://x)")
  inspect(body, content="Hi")
  let (m2, b2) = @model.split_front_matter("no block")
  inspect(m2.length(), content="0")
  inspect(b2, content="no block")
}

///|
test "trial parse" {
  let r =
    #|{"version":1,"id":"mh-1","agent":"oracle","task":"moonbitlang__async-704","image":"","elapsed_ms":"16466","outcome":{"reason":"finish","steps":0,"score":{"passed":true,"reward":1,"detail":"","tests":{"total":177,"passed":177,"failed":0,"skipped":0}}},"error":""}
  let tj =
    #|{"version":1,"tests":[{"suite":"a.mbt","name":"t1","status":"passed","message":""},{"suite":"a.mbt","name":"t2","status":"failed","message":"boom"}]}
  let t = @model.Trial::parse(r, Some(tj), Some("do it"))
  inspect(t.id, content="mh-1")
  inspect(t.task, content="moonbitlang__async-704")
  inspect(t.elapsed_ms, content="16466")
  inspect(t.passed, content="true")
  inspect(t.reward, content="1")
  inspect(t.steps, content="0")
  inspect(t.reason, content="finish")
  inspect(t.tests.length(), content="2")
  inspect(t.tests[1].message, content="boom")
  inspect(t.instruction, content="do it")
  let t2 = @model.Trial::parse(r, None, None)
  inspect(t2.tests.length(), content="0")
  inspect(t2.instruction, content="")
}

///|
fn mk_trial(id : String, passed : Bool) -> @model.Trial {
  {
    id,
    task: id,
    reason: "finish",
    steps: 0,
    passed,
    reward: 0.0,
    elapsed_ms: 0L,
    error: "",
    tests: [],
    instruction: "",
  }
}

///|
test "run parse and partial" {
  let j =
    #|{"version":2,"id":"r1","benchmark":"b","agent":"a","agent_name":"a:1","agent_version":"1","agent_image":"sha","model":"m","created_ms":1797342012302,"job":"j","tasks":["a","b","b"],"config":{"samples":1,"steps":20,"timeout":120,"network":false,"inference_only":true,"concurrency":2,"forward":["K"],"dataset":"d"},"trajectories":null}
  let run = @model.Run::parse(j, [mk_trial("x", true), mk_trial("y", false)])
  inspect(run.created_ms, content="1797342012302")
  inspect(run.config.forward, content="[K]")
  inspect(run.config.inference_only, content="true")
  inspect(run.trajectories is None, content="true")
  let b3 : @model.Benchmark = {
    id: "b",
    name: "B",
    description: "",
    homepage: "",
    task_count: 3,
  }
  inspect(run.is_partial(b3), content="true")
  inspect(run.is_partial({ ..b3, task_count: 2 }), content="false")
  inspect(run.pass_rate(), content="0.5")
  let j1 = j.replace(old="\"version\":2", new="\"version\":1")
  let rejected = try {
    ignore(@model.Run::parse(j1, []))
    false
  } catch {
    _ => true
  }
  inspect(rejected, content="true")
  let jt = j.replace(
    old="\"trajectories\":null",
    new="\"trajectories\":{\"dataset\":\"o/n\",\"revision\":\"abc\",\"trials\":[\"x\"]}",
  )
  let r2 = @model.Run::parse(jt, [])
  inspect(r2.trajectories.unwrap().trials, content="[x]")
  inspect(r2.pass_rate(), content="0")
}

///|
test "benchmark parse" {
  let b = @model.Benchmark::parse("swe-agi-v4", "name = \"SWE-AGI v4\"\ntask_count = 22\n")
  inspect(b.name, content="SWE-AGI v4")
  inspect(b.task_count, content="22")
  inspect(b.homepage, content="")
}

///|
test "agent and post parse" {
  let a = @model.Agent::parse("x", "---\nname: X Agent\n---\nintro")
  inspect(a.name, content="X Agent")
  inspect(a.intro_md, content="intro")
  inspect(a.stub, content="false")
  inspect(@model.Agent::parse("y", "plain").name, content="y")
  let p = @model.Post::parse(
    "2026-12-17-hello.md",
    "---\ntitle: Hi\ndate: 2026-12-17\nsummary: S\n---\nBody",
  )
  inspect(p.slug, content="2026-12-17-hello")
  inspect(p.title, content="Hi")
  inspect(p.body_md, content="Body")
}
