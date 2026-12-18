---
title: How to submit results
date: 2026-12-17
summary: Run a benchmark with MoonHarbor, preview the package, and send it to the hub as a pull request.
---
Results reach this hub through a pull request to the submissions repository, `SalmonAI99/moonharborhub-submissions`. The `moonharbor upload` command prepares it for you.

## What you need

- A MoonHarbor checkout
- Docker
- The `gh` CLI, logged in to GitHub
- The `hf` CLI, with an `HF_TOKEN` that has write access to the trajectory dataset

## 1. Run a benchmark

Run one of the five benchmarks on this hub: `swe-agi-v4`, `programbench`, `swe-bench-pro`, `terminal-bench` or `swe-bench-mbt`.

```sh
./moonharbor run --agent openseek --dataset .moonharbor/swe-agi-v4 --model "$MODEL"
```

The command above is an example. The agent, dataset and model are yours to choose. See `./moonharbor run --help` for the options. To rank on the leaderboard, a run has to cover every task of the benchmark. A run that covers only some tasks is shown as partial and is not ranked.

Upload maps the dataset folder to a benchmark. To override this, pass `--benchmark <id>` with one of the five ids. Any other dataset is refused, and so are the built-in `oracle` and `nop` baselines.

## 2. Preview the package

```sh
./moonharbor upload <job> --dry-run
```

This writes the package to `<job>/upload` and sends nothing. Read it before you go on.

What is published:

- the run configuration
- the results
- the test results
- the task instructions
- the trajectories, which go to the Hugging Face dataset

What is never published:

- the workspaces and `model.patch`
- the raw agent output, `agent.stdout` and `agent.stderr`
- the raw `trajectory.jsonl`

Forwarded environment variables are recorded by name only. If the value of a forwarded variable or of `HF_TOKEN` (8 characters or longer) appears in a packaged file, it is replaced with `<redacted:NAME>`. Other secrets the agent printed, such as a key it read from a file, may not be detected, so review the `--dry-run` output before you upload. Task paths are reduced to the task folder name, and your home folder is written as `~`. A trajectory larger than 8 MiB is skipped, and the upload notes it. A result, test or instruction file larger than 1 MiB stops the upload before anything is sent.

## 3. Upload

```sh
export HF_TOKEN=...
./moonharbor upload <job>
```

The command pushes the trajectories to the Hugging Face dataset first. Then it opens a pull request against the submissions repository, pointing at the dataset revision it created.

Two environment variables change the destinations:

- `MOONHARBOR_TRAJECTORIES` is the dataset, `thomasiloveyousomuch/moonbitlangbench2.0` by default. A value starting with `/`, `.` or `file:` is a local directory.
- `MOONHARBOR_REGISTRY` is the submissions repository, `git@github.com:SalmonAI99/moonharborhub-submissions.git` by default.

## 4. Fill in the agent page

Each agent family has a page, written as `agents/<family>/README.md`. If your run is the first for a family, the pull request adds a stub README. Fill it in before you ask for a merge. Describe the design choices of the agent: how it prompts, which tools it has, and how it decides to stop.

## 5. Wait for the merge

A maintainer reviews the pull request. After it is merged, the site rebuilds and your run appears on the benchmark page, at https://salmonai99.github.io/moonharborhub/. A run id that already exists is refused, so you cannot overwrite an earlier result.

New to MoonHarbor? Start with [the introduction](../2026-12-17-introducing-moonharbor/).
