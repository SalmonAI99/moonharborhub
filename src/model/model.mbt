///|
pub(all) struct Benchmark {
  id : String
  name : String
  description : String
  homepage : String
  task_count : Int32
}

///|
pub(all) struct Agent {
  id : String
  name : String
  homepage : String
  repo : String
  intro_md : String
  stub : Bool
}

///|
pub(all) struct TestCase {
  suite : String
  name : String
  status : String
  message : String
}

///|
pub(all) struct Trial {
  id : String
  task : String
  reason : String
  steps : Int32
  passed : Bool
  reward : Double
  elapsed_ms : Int64
  error : String
  tests : Array[TestCase]
  instruction : String
}

///|
pub(all) struct RunConfig {
  samples : Int32
  steps : Int32
  timeout : Int32
  network : Bool
  inference_only : Bool
  concurrency : Int32
  forward : Array[String]
  dataset : String
}

///|
pub(all) struct TrajectoryRef {
  dataset : String
  revision : String
  trials : Array[String]
}

///|
pub(all) struct Run {
  id : String
  benchmark : String
  agent : String
  agent_name : String
  agent_version : String
  agent_image : String
  model : String
  created_ms : Int64
  job : String
  tasks : Array[String]
  config : RunConfig
  trajectories : TrajectoryRef?
  trials : Array[Trial]
}

///|
pub(all) struct Post {
  slug : String
  title : String
  date : String
  summary : String
  body_md : String
}

///|
pub(all) struct Site {
  benchmarks : Array[Benchmark]
  agents : Array[Agent]
  runs : Array[Run]
  posts : Array[Post]
}

///|
/// Fraction of trials that passed; 0 when there are none.
pub fn Run::pass_rate(self : Run) -> Double {
  if self.trials.is_empty() {
    return 0.0
  }
  let mut n = 0
  for t in self.trials {
    if t.passed {
      n += 1
    }
  }
  n.to_double() / self.trials.length().to_double()
}

///|
/// True when the run covers fewer distinct tasks than the benchmark has.
pub fn Run::is_partial(self : Run, b : Benchmark) -> Bool {
  let seen : Map[String, Bool] = Map([])
  for t in self.tasks {
    seen[t] = true
  }
  seen.length() < b.task_count
}
