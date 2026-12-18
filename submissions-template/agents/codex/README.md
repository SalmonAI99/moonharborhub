---
name: Codex
homepage: https://github.com/openai/codex
repo: https://github.com/openai/codex
---
Codex is OpenAI's coding agent CLI. MoonHarbor runs it as a baseline agent against the same tasks as OpenSeek.

## How it runs in MoonHarbor

- **Pinned CLI.** The image installs `@openai/codex@0.178.0` with npm at build time, next to Node and the MoonBit toolchain. Nothing is installed during a trial.
- **Headless invocation.** A MoonBit adapter (`agent.mbtx`) runs `codex exec --json --ephemeral` with the task as the prompt and `/work` as the working directory.
- **Model and inference.** The model comes from `--model`. The adapter writes a Codex config that points at `OPENAI_BASE_URL` and reads the key from `OPENAI_API_KEY`.
- **Trajectory.** Codex's JSON events are converted to MoonHarbor events, one record per line. Codex events carry no time, so each is stamped on arrival, and long tool inputs and outputs are clipped.
- **Sandboxing.** Codex runs with its own sandbox and approvals off, because the container is the sandbox. Its settings and sessions live in a separate home outside `/work`.
