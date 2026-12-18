---
name: OpenSeek
homepage: https://github.com/moonbitlang/openseek
repo: https://github.com/moonbitlang/openseek
---
OpenSeek is a small MoonBit coding agent for OpenAI-compatible Chat Completions endpoints, with support for DeepSeek, Kimi and Z.AI GLM models.

## How it runs in MoonHarbor

- **Packaged as WebAssembly.** The image pins `moonbitlang/openseek@0.9.2` and bakes the prebuilt `openseek.wasm` in at build time, so no package is downloaded during a trial.
- **Run under `moonrun`.** A small MoonBit adapter (`agent.mbtx`) starts the wasm binary with the task as its prompt and the working directory set to `/work`.
- **Model and inference.** The model comes from `--model`. The adapter requires `OPENAI_BASE_URL` and `OPENAI_API_KEY` and expands the base URL to a full `/chat/completions` endpoint.
- **Tools.** OpenSeek drives subprocesses, the filesystem and HTTPS through MoonBit snippets. Programs a task provides, such as a submit client, run through an escalated snippet that the adapter approves.
- **Trajectory.** The adapter streams the session log as MoonHarbor events while the agent works, so a timeout still keeps the steps taken so far.
- **Sandboxing.** The container is the sandbox. The session log and result file live outside `/work`, so they are neither graded nor saved.
