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

const { loadInto } = createRequire(import.meta.url)("./trajectory.js");
function section(src) {
  const s = new El("section");
  s.getAttribute = () => src;
  s.appendChild = (c) => { s.children.push(c); return c; };
  return s;
}
const ldoc = { baseURI: "http://localhost/runs/x/index.html", createElement: (t) => new El(t) };
const links = (s) => s.all().filter((e) => e.tagName === "A");

test("HTTP 404 shows error and link", async () => {
  const s = section("https://example.com/t.json");
  await loadInto(s, async () => ({ ok: false, status: 404 }), ldoc);
  assert.ok(s.textContent.startsWith("Could not load trajectory"));
  assert.match(s.textContent, /404/);
  assert.equal(links(s)[0].href, "https://example.com/t.json");
});

test("invalid JSON shows error and link", async () => {
  const s = section("../t.json");
  await loadInto(s, async () => ({ ok: true, json: async () => { throw new Error("bad json"); } }), ldoc);
  assert.ok(s.textContent.startsWith("Could not load trajectory"));
  assert.equal(links(s)[0].href, "http://localhost/runs/t.json");
});

test("javascript: url never becomes href", async () => {
  const s = section("javascript:alert(1)");
  await loadInto(s, async () => { throw new Error("nope"); }, ldoc);
  assert.ok(s.textContent.startsWith("Could not load trajectory"));
  assert.equal(links(s).length, 0);
  assert.ok(s.all().every((e) => e.href === undefined));
});

test("synchronous fetch throw is handled", async () => {
  const s = section("https://example.com/t.json");
  await loadInto(s, () => { throw new Error("sync"); }, ldoc);
  assert.match(s.textContent, /sync/);
});

test("success renders steps", async () => {
  const s = section("https://example.com/t.json");
  await loadInto(s, async () => ({ ok: true, json: async () => ({ steps: [{ step_id: 1, source: "user", message: "a" }] }) }), ldoc);
  assert.equal(s.all().filter((e) => e.tagName === "DETAILS").length, 1);
});
