# MoonHarbor submissions

This repository holds the benchmark definitions, agent descriptions and run results that the MoonHarbor Hub turns into a static site. Pushes to `main` trigger a Hub rebuild.

## Layout

- `benchmarks/<id>/benchmark.toml` describes a benchmark: `name`, `description`, `homepage`, `task_count`.
- `agents/<id>/README.md` introduces an agent. Its front matter has `name`, `homepage` and `repo`.
- `runs/<run-id>/` holds one run: `run.json` and its `trials`.

Valid benchmark ids are `swe-agi-v4`, `programbench`, `swe-bench-pro`, `terminal-bench` and `swe-bench-mbt`.

## Submitting

Open a pull request. The `check` workflow validates the layout with the Hub's `check` command. See the submit guide on the Hub blog for the full steps.
