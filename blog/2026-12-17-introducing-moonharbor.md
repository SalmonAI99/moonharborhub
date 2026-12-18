---
title: Introducing MoonHarbor, a harness for testing wasm agents
date: 2026-12-17
summary: What MoonHarbor is, how it grades an agent, why we are trying wasm sandboxes, and what this hub shows.
---
MoonHarbor benchmarks autonomous programs. This hub publishes the results.

## How a trial works

MoonHarbor prepares a fresh workspace, **invokes the agent once**, waits for it to exit, and grades the files the agent leaves behind. The agent owns inference, tools, memory and stopping. It needs no SDK, no JSON replies and no per-step callbacks.

A few terms used throughout the hub:

- A **task** is one problem with an instruction and a verifier.
- A **trial** is one agent running one task once.
- A **job** combines tasks, agents and samples. Two agents on three tasks with four samples each make 24 trials.
- A **run** on this hub is one agent on one benchmark from one job.

A zero exit code only allows grading. It is not a pass. Only the task verifier supplies the score, and the runner tells wrong answers apart from harness failures.

## Where agents run

By default an agent runs in its own Docker container. The task is verified in a separate offline task container, and only the shared workspace is graded. Two explicit modes, `local:` and `exec:`, run trusted programs on the host with the host's permissions. They are not a security boundary.

We are working on an experiment, planned but not yet part of MoonHarbor, that removes Docker for MoonBit tasks. In the plan the agent is a MoonBit program compiled to wasm. Task code is built for `wasm-gc` and run with `moonrun --policy`. The policy denies everything except reading the staged workspace.

## Why wasm

We are testing wasm agents for three reasons.

- **Portable.** The same binary can run on any platform that has a wasm runtime such as `moonrun`, without building a container image per platform.
- **Sandboxed.** A wasm module has no access to files, environment variables or the network unless the host grants it. The host decides what it can reach.
- **No container needed.** The experiment aims to run MoonBit agents on MoonBit tasks without a task container, an agent container or a network relay.

The experiment is at an early stage. Early measurements, made outside the MoonHarbor repository, show where the boundaries are:

- `moonrun --policy` blocks reads outside the granted folders.
- A `pre-build` hook in a `moon.pkg` file runs a shell command on `moon check`, so the configuration has to be checked before building.
- Tests run by plain `moon test --target wasm-gc` can read any host file. They need to run under `moonrun --policy`.
- Native `moon` can escape the sandbox through `pre-build` hooks and native-target tests, so only the wasm and wasm-gc targets can be allowed.

In a separate early trial we ran OpenSeek, a wasm program, under an outer `moonrun --policy` with a guard in front of `moon`. In that run, no canary files, tokens or outside writes leaked, although the agent probed the filesystem. Not every task fits this setup: ProgramBench needs native builds.

## What the hub shows

The hub lists five benchmarks and nothing else:

1. SWE-AGI v4
2. ProgramBench
3. SWE-bench Pro
4. Terminal-Bench 4.1.1
5. SWE-bench MBT

Each benchmark page has a leaderboard of runs. Each agent has a page with its design notes and its runs. A run page records the agent, the model and the MoonHarbor configuration: samples, steps, timeout, network mode, concurrency and the names of the forwarded variables. A trial page shows the task, the outcome, the test results and the trajectory.

A run that covers only some of a benchmark's tasks is labelled as partial and is not ranked. Ranked runs cover every task.

Ready to add your own results? Read [How to submit results](../2026-12-17-submitting-results/).
