import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";
const { renderTrajectory } = createRequire(import.meta.url)("./trajectory.js");

class El {
  constructor(tag) { this.tagName = tag.toUpperCase(); this.children = []; this.textContent = ""; this.attrs = {}; }
  appendChild(c) { this.children.push(c); return c; }
  append(...cs) { cs.forEach((c) => this.children.push(typeof c === "string" ? Object.assign(new El("#text"), { textContent: c }) : c)); }
  setAttribute(k, v) { this.attrs[k] = v; }
  all() { return this.children.flatMap((c) => [c, ...c.all()]); }
}
const doc = { createElement: (t) => new El(t) };
const text = (e) => [e, ...e.all()].map((x) => x.textContent).join("\n");

test("one details per step", () => {
  const r = renderTrajectory({ steps: [{ step_id: 1, source: "user", message: "hi" }, { step_id: 2, source: "agent", message: "yo", tool_calls: [{ function_name: "ls", arguments: { a: 1 } }] }] }, doc);
  assert.equal(r.all().filter((e) => e.tagName === "DETAILS").length, 2);
  assert.match(text(r), /ls\(\{"a":1\}\)/);
});

test("html in message is text only", () => {
  const r = renderTrajectory({ steps: [{ step_id: 1, source: "agent", message: "<img src=x onerror=1>" }] }, doc);
  assert.ok(!r.all().some((e) => e.tagName === "IMG"));
  assert.match(text(r), /<img src=x onerror=1>/);
});

test("long observation truncated", () => {
  const r = renderTrajectory({ steps: [{ step_id: 1, source: "agent", message: "m", observation: { results: [{ content: "x".repeat(30000) }] } }] }, doc);
  assert.match(text(r), /truncated, 30000 chars/);
  assert.ok(!text(r).includes("x".repeat(20001)));
});

test("missing fields tolerated", () => {
  const r = renderTrajectory({ steps: [{ step_id: 3 }, { source: "agent", tool_calls: [{ function_name: "f", arguments: "raw" }] }] }, doc);
  assert.equal(r.all().filter((e) => e.tagName === "DETAILS").length, 2);
});
