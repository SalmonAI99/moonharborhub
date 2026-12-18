(function () {
  "use strict";
  var MAX = 20000;

  function str(v) {
    if (v == null) return "";
    if (typeof v === "string") return v;
    try { return JSON.stringify(v); } catch (e) { return String(v); }
  }
  function clip(s) {
    return s.length > MAX ? s.slice(0, MAX) + "\n… (truncated, " + s.length + " chars)" : s;
  }
  function el(doc, tag, cls, text) {
    var e = doc.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }
  function pre(doc, text, cls) { return el(doc, "pre", cls, clip(text)); }

  function renderStep(step, doc) {
    var msg = str(step.message);
    var d = el(doc, "details", "step step-" + str(step.source));
    var preview = msg.replace(/\s+/g, " ").slice(0, 80);
    d.appendChild(el(doc, "summary", null, "#" + str(step.step_id) + " " + str(step.source) + (preview ? " " + preview : "")));
    if (msg) d.appendChild(pre(doc, msg, "message"));
    var calls = Array.isArray(step.tool_calls) ? step.tool_calls : [];
    calls.forEach(function (c) {
      c = c || {};
      d.appendChild(pre(doc, str(c.function_name) + "(" + str(c.arguments) + ")", "tool-call"));
    });
    var results = step.observation && Array.isArray(step.observation.results) ? step.observation.results : [];
    results.forEach(function (r) {
      d.appendChild(pre(doc, str(r && r.content), "observation"));
    });
    return d;
  }

  function renderTrajectory(atif, doc) {
    var root = el(doc, "div", "trajectory");
    var steps = atif && Array.isArray(atif.steps) ? atif.steps : [];
    steps.forEach(function (s) { root.appendChild(renderStep(s || {}, doc)); });
    return root;
  }

  function load() {
    var sec = document.getElementById("trajectory");
    var url = sec && sec.getAttribute("data-src");
    if (!url) return;
    function fail(reason) {
      sec.textContent = "Could not load trajectory (" + reason + "). ";
      var a = document.createElement("a");
      a.href = url;
      a.rel = "noopener";
      a.textContent = url;
      sec.appendChild(a);
    }
    fetch(url)
      .then(function (r) {
        if (!r.ok) throw new Error("HTTP " + r.status);
        return r.json();
      })
      .then(function (j) {
        var out = renderTrajectory(j, document);
        sec.textContent = "";
        sec.appendChild(out);
      })
      .catch(function (e) { fail(e && e.message ? e.message : String(e)); });
  }

  if (typeof module !== "undefined" && module.exports) module.exports = { renderTrajectory: renderTrajectory };
  if (typeof document !== "undefined") {
    if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", load);
    else load();
  }
})();
