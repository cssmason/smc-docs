// The part of the page where a discussion is written down. Plain browser JavaScript: scripts/book.mjs puts this
// file into the page as it is, so it must not contain a closing script tag.
//
// Every element with data-talk is one item that takes a conclusion: an option (questions only), a verdict and a
// text. Every .talk-add box takes new items for one component. The draft lives in this browser; the record that
// leaves the page is the Markdown of discussions/README.md, and the same Markdown can be read back in.
(function () {
  "use strict";
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  var meta = JSON.parse($("#talk-meta").textContent);
  var KEY = "smc-book-talk";
  var listeners = [];
  var savers = [];
  var state = { v: 2, session: { date: "", who: "", tag: "", off: false }, notes: {}, added: [], seq: 0 };

  function today() {
    var d = new Date();
    return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
  }
  function filled(n) { return Boolean(n && (n.option || n.verdict || n.text)); }
  function adopt(s) {
    if (!s || typeof s !== "object") return;
    Object.assign(state.session, s.session || {});
    state.notes = s.notes && typeof s.notes === "object" ? s.notes : {};
    state.added = Array.isArray(s.added) ? s.added : [];
    state.seq = Number(s.seq) || state.added.length;
  }
  function load() {
    try {
      var raw = localStorage.getItem(KEY);
      if (raw) { adopt(JSON.parse(raw)); return; }
      // what was picked with the first version of this page
      var old = JSON.parse(localStorage.getItem("smc-book-answers") || "{}");
      Object.keys(old).forEach(function (id) {
        state.notes[id] = { option: String(old[id].pick || ""), verdict: "", text: old[id].note || "", who: "", date: "", at: 0 };
      });
    } catch (e) { /* the page works without a stored draft */ }
  }
  function store() {
    try { localStorage.setItem(KEY, JSON.stringify(state)); } catch (e) { /* kept in memory only */ }
  }
  function count() {
    return Object.keys(state.notes).filter(function (id) { return filled(state.notes[id]); }).length + state.added.length;
  }

  // ---- the items ---------------------------------------------------------------------------------------------
  var hosts = $$("[data-talk]");
  var order = {};
  hosts.forEach(function (h, i) { order[h.dataset.talk] = i; });

  function grow(box) {
    if (!box || !box.offsetParent) return;
    box.style.height = "auto";
    box.style.height = Math.max(box.scrollHeight + 2, 28) + "px";
  }
  function controls(host) {
    return { options: $$("input.talk-option", host), verdict: $(".talk-verdict", host), text: $(".talk-text", host) };
  }
  function show(host) {
    var n = state.notes[host.dataset.talk] || {}, c = controls(host);
    c.options.forEach(function (r) { r.checked = String(n.option || "") === r.value; });
    if (c.verdict) c.verdict.value = n.verdict || "";
    if (c.verdict && c.verdict.value !== (n.verdict || "")) c.verdict.value = "";
    if (c.text) { c.text.value = n.text || ""; grow(c.text); }
    host.classList.toggle("answered", filled(n));
  }
  function remember(host) {
    var c = controls(host), picked = c.options.filter(function (r) { return r.checked; })[0];
    var now = { option: picked ? picked.value : "", verdict: c.verdict ? c.verdict.value : "", text: c.text ? c.text.value.trim() : "" };
    if (filled(now)) {
      now.who = state.session.who;
      now.date = state.session.date;
      now.at = Date.now();
      state.notes[host.dataset.talk] = now;
    } else {
      delete state.notes[host.dataset.talk];
    }
    host.classList.toggle("answered", filled(now));
    changed();
  }
  hosts.forEach(function (host) {
    var c = controls(host);
    c.options.forEach(function (r) {
      // an option and a verdict such as 延後 exclude each other; a second click on a picked option takes it back
      r.addEventListener("click", function () {
        if (r.dataset.was === "1") r.checked = false;
        c.options.forEach(function (o) { o.dataset.was = o.checked ? "1" : ""; });
        if (r.checked && c.verdict) c.verdict.value = "";
        remember(host);
      });
    });
    if (c.verdict) c.verdict.addEventListener("change", function () {
      if (c.verdict.value) c.options.forEach(function (o) { o.checked = false; o.dataset.was = ""; });
      remember(host);
    });
    if (c.text) c.text.addEventListener("input", function () { grow(c.text); remember(host); });
  });

  // ---- take the recommendation --------------------------------------------------------------------------------
  // A question whose recommendation opens with the number of one of its options carries data-advised. The button
  // of the card picks that option. The button of the bar does it for every question in view that has no answer
  // yet, on the second click: the first one only says how many that would be.
  function advise(host) {
    var c = controls(host), want = host.dataset.advised;
    var pick = c.options.filter(function (o) { return o.value === want; })[0];
    if (!pick) return false;
    c.options.forEach(function (o) { o.checked = o === pick; o.dataset.was = o === pick ? "1" : ""; });
    if (c.verdict) c.verdict.value = "";
    remember(host);
    return true;
  }
  $$(".talk-advise").forEach(function (b) {
    b.addEventListener("click", function () { advise(b.closest("[data-talk]")); });
  });
  var adviseAll = $("#talk-advise-all"), armed = null;
  function waiting() {
    return $$("#question-list .question[data-advised]").filter(function (c) {
      return !c.hidden && !c.classList.contains("off-focus") && !filled(state.notes[c.dataset.talk]);
    });
  }
  function drawAdviseAll() {
    if (!adviseAll) return;
    adviseAll.hidden = !$("#question-list .question[data-advised]");
    if (armed) return;   // a redraw that an earlier answer set off must not take the question back
    adviseAll.classList.remove("armed");
    adviseAll.textContent = "沒答的照建議";
  }
  function disarm() {
    clearTimeout(armed); armed = null;
    drawAdviseAll();
  }
  if (adviseAll) adviseAll.addEventListener("click", function () {
    // counted at the click: the filters of the list may have changed since the bar was drawn
    var todo = waiting();
    if (armed && adviseAll.classList.contains("armed")) {
      disarm();
      todo.forEach(advise);
      return;
    }
    clearTimeout(armed);
    adviseAll.classList.toggle("armed", todo.length > 0);
    adviseAll.textContent = todo.length ? "再按一次：" + todo.length + " 題照建議" : "看得到的題目都答了，或沒有可以照填的建議";
    armed = setTimeout(disarm, todo.length ? 5000 : 3000);
  });

  // ---- new items of a component ------------------------------------------------------------------------------
  var boxes = $$(".talk-add");
  function drawAdded() {
    boxes.forEach(function (box) {
      var list = $(".added-list", box);
      list.textContent = "";
      state.added.filter(function (a) { return a.owner === box.dataset.owner; }).forEach(function (a) {
        var li = document.createElement("li"), kind = document.createElement("b"), text = document.createElement("span"), drop = document.createElement("button");
        kind.textContent = a.kind;
        text.textContent = a.text;
        drop.type = "button";
        drop.className = "add-drop";
        drop.textContent = "拿掉";
        drop.addEventListener("click", function () {
          state.added = state.added.filter(function (x) { return x.id !== a.id; });
          changed();
        });
        li.appendChild(kind); li.appendChild(text); li.appendChild(drop);
        list.appendChild(li);
      });
      box.classList.toggle("answered", list.children.length > 0);
    });
  }
  boxes.forEach(function (box) {
    var kind = $(".add-kind", box), text = $(".add-text", box);
    var hint = function () { text.placeholder = meta.hints[kind.value] || ""; };
    kind.addEventListener("change", hint);
    hint();
    text.addEventListener("input", function () { grow(text); });
    $(".add-go", box).addEventListener("click", function () {
      var value = text.value.trim();
      if (!value) { text.focus(); return; }
      state.seq += 1;
      state.added.push({ id: "n" + state.seq, owner: box.dataset.owner, kind: kind.value, text: value, who: state.session.who, date: state.session.date, at: Date.now() });
      text.value = "";
      grow(text);
      changed();
    });
  });

  // ---- the record that leaves the page -----------------------------------------------------------------------
  function cell(s) {
    return String(s == null ? "" : s).replace(/\r/g, "").replace(/\|/g, "｜").replace(/\n+/g, "<br>").trim();
  }
  function uncell(s) { return String(s || "").replace(/<br\s*\/?>/g, "\n").trim(); }
  function verdictOf(n) { return n.option ? "選 " + n.option : n.verdict || "記下"; }
  function ids() {
    return Object.keys(state.notes).filter(function (id) { return filled(state.notes[id]); }).sort(function (a, b) {
      return (order[a] == null ? 1e9 : order[a]) - (order[b] == null ? 1e9 : order[b]);
    });
  }
  function record() {
    var list = ids(), s = state.session;
    if (!list.length && !state.added.length) return "";
    var who = function (x) { return cell(x.who || s.who || "（請填）"); };
    var out = ["# 討論紀錄 " + [s.date, s.who].filter(Boolean).join(" "), "", "- 頁面的版本：" + meta.commit, ""];
    if (list.length) {
      out.push("## 結論", "", "| 項目 | 結論 | 內容 | 和誰談 | 日期 | 處理 |", "|---|---|---|---|---|---|");
      list.forEach(function (id) {
        var n = state.notes[id];
        out.push("| " + cell(id) + " | " + verdictOf(n) + " | " + cell(n.text) + " | " + who(n) + " | " + (n.date || s.date) + " |  |");
      });
      out.push("");
    }
    if (state.added.length) {
      out.push("## 新增的項目", "", "| 元件 | 種類 | 內容 | 和誰談 | 日期 | 處理 |", "|---|---|---|---|---|---|");
      state.added.forEach(function (a) {
        out.push("| " + cell(a.owner) + " | " + cell(a.kind) + " | " + cell(a.text) + " | " + who(a) + " | " + (a.date || s.date) + " |  |");
      });
      out.push("");
    }
    return out.join("\n");
  }
  function filename() {
    var tag = (state.session.tag || "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "") || "discussion";
    return (state.session.date || today()) + "-" + tag + ".md";
  }
  function parse(text) {
    var mode = "", head = null, notes = {}, added = [];
    String(text || "").split(/\r?\n/).forEach(function (line) {
      if (/^## /.test(line)) { mode = line.slice(3).trim(); head = null; return; }
      if (!/^\|/.test(line)) return;
      var cells = line.trim().replace(/^\|/, "").replace(/\|$/, "").split("|").map(function (c) { return c.trim(); });
      if (!head) { head = cells; return; }
      if (cells.every(function (c) { return /^:?-+:?$/.test(c); })) return;
      var r = {};
      head.forEach(function (h, i) { r[h] = uncell(cells[i]); });
      if (mode === "結論" && r["項目"]) {
        var pick = /^選 (\d+)$/.exec(r["結論"] || "");
        notes[r["項目"].replace(/`/g, "")] = { option: pick ? pick[1] : "", verdict: pick ? "" : r["結論"] || "", text: r["內容"] || "", who: r["和誰談"] || "", date: r["日期"] || "", at: Date.now() };
      }
      if (mode === "新增的項目" && r["內容"]) added.push({ owner: r["元件"] || meta.anywhere, kind: r["種類"] || "其他", text: r["內容"], who: r["和誰談"] || "", date: r["日期"] || "" });
    });
    return { notes: notes, added: added };
  }
  // What comes from elsewhere fills what is empty here; where both have something, the newer one stays
  function merge(other) {
    var took = 0, kept = 0;
    if (!other || typeof other !== "object") return { took: 0, kept: 0 };
    Object.keys(other.notes || {}).forEach(function (id) {
      var theirs = other.notes[id], mine = state.notes[id];
      if (!filled(theirs)) return;
      if (!filled(mine) || (theirs.at || 0) > (mine.at || 0)) {
        if (!filled(mine) || mine.option !== theirs.option || mine.verdict !== theirs.verdict || mine.text !== theirs.text) took += 1;
        state.notes[id] = theirs;
      } else if (mine.option !== theirs.option || mine.verdict !== theirs.verdict || mine.text !== theirs.text) {
        kept += 1;
      }
    });
    (other.added || []).forEach(function (a) {
      if (!a || !a.text) return;
      if (state.added.some(function (x) { return x.owner === a.owner && x.kind === a.kind && x.text === a.text; })) return;
      state.seq += 1;
      state.added.push({ id: "n" + state.seq, owner: a.owner, kind: a.kind, text: a.text, who: a.who || "", date: a.date || "", at: a.at || Date.now() });
      took += 1;
    });
    if (other.session) ["who", "tag"].forEach(function (k) { if (!state.session[k] && other.session[k]) state.session[k] = other.session[k]; });
    return { took: took, kept: kept };
  }

  // ---- the bar on top and the records section ----------------------------------------------------------------
  var on = $("#talk-on"), date = $("#talk-date"), who = $("#talk-who"), focus = $("#talk-focus");
  var tag = $("#rec-tag"), out = $("#rec-out"), box = $("#rec-in"), status = $("#rec-status");
  var say = function (text) { status.textContent = text; };
  var timer = 0;

  function drawRecord() {
    var text = record(), n = count();
    out.value = text;
    $("#talk-count").textContent = n ? "這次填了 " + n + " 筆" : "這次還沒填";
    $("#rec-where").textContent = n
      ? "存成 " + meta.dir + "/" + filename() + (state.session.who ? "" : "。「和誰談」還沒填，請在上面那一列補上")
      : "還沒有填任何結論。每一項底下的「結論」就是填的地方。";
    var list = $("#rec-list");
    list.textContent = "";
    ids().forEach(function (id) {
      var n2 = state.notes[id], host = hosts.filter(function (h) { return h.dataset.talk === id; })[0];
      var li = document.createElement("li"), a = document.createElement("a"), b = document.createElement("b"), t = document.createElement("span");
      a.textContent = host ? host.dataset.label : id;
      if (host && host.id) a.href = "#" + host.id;
      b.textContent = verdictOf(n2);
      t.textContent = n2.text;
      li.appendChild(a); li.appendChild(b); li.appendChild(t);
      list.appendChild(li);
    });
    state.added.forEach(function (x) {
      var li = document.createElement("li"), a = document.createElement("span"), b = document.createElement("b"), t = document.createElement("span");
      a.textContent = x.owner;
      b.textContent = "新增：" + x.kind;
      t.textContent = x.text;
      li.appendChild(a); li.appendChild(b); li.appendChild(t);
      list.appendChild(li);
    });
  }
  function changed() {
    store();
    drawAdded();
    clearTimeout(timer);
    timer = setTimeout(function () {
      drawRecord();
      drawAdviseAll();
      listeners.forEach(function (f) { try { f(); } catch (e) { /* a listener must not stop the page */ } });
    }, 200);
  }
  function redraw() {
    hosts.forEach(show);
    drawAdded();
    drawRecord();
    drawAdviseAll();
  }
  function mode() {
    document.body.classList.toggle("talking", on.checked);
    state.session.off = !on.checked;
    if (on.checked) $$(".talk-text, .add-text").forEach(grow);
  }
  function look() {
    var code = focus.value;
    $$("article.page").forEach(function (a) { a.hidden = Boolean(code) && a.dataset.code !== code; });
    document.body.dataset.focus = code;
    filterCards();
  }
  // the cards of the questions follow two filters: whose they are (the page's own script) and which component
  function filterCards() {
    var code = focus.value;
    $$("#question-list .question").forEach(function (c) { c.classList.toggle("off-focus", Boolean(code) && c.dataset.page !== code); });
    drawAdviseAll();
  }

  load();
  if (!state.session.date) state.session.date = today();
  date.value = state.session.date;
  who.value = state.session.who || "";
  tag.value = state.session.tag || "";
  on.checked = !state.session.off;
  mode();
  redraw();

  on.addEventListener("change", function () { mode(); store(); });
  date.addEventListener("change", function () { state.session.date = date.value || today(); changed(); });
  who.addEventListener("input", function () { state.session.who = who.value.trim(); changed(); });
  tag.addEventListener("input", function () { state.session.tag = tag.value.trim(); changed(); });
  focus.addEventListener("change", look);
  window.addEventListener("hashchange", function () {
    // a link into a component that the focus hides shows everything again
    var el = location.hash.length > 1 ? document.getElementById(location.hash.slice(1)) : null;
    var page = el && el.closest ? el.closest("article.page, .question") : null;
    if (page && (page.hidden || page.classList.contains("off-focus"))) { focus.value = ""; look(); el.scrollIntoView(); }
  });

  $("#rec-copy").addEventListener("click", function () {
    drawRecord();
    if (!out.value) { say("還沒有填任何結論"); return; }
    out.select();
    var manual = function () { say("這個瀏覽器不讓網頁複製，請在框裡按 Ctrl 或 ⌘ 加 C"); };
    if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(out.value).then(function () { say("複製了"); }, manual); else manual();
  });
  $("#rec-save").addEventListener("click", function () {
    drawRecord();
    if (!out.value) { say("還沒有填任何結論"); return; }
    var save = savers[savers.length - 1];
    Promise.resolve().then(function () { return save(filename(), out.value); }).then(function () { say("存了 " + filename()); }, function () { say("沒有存成，請改用「複製」"); });
  });
  function take(text) {
    var found = parse(text), n = Object.keys(found.notes).length + found.added.length;
    if (!n) { say("讀不到結論：要是這一頁產生的討論紀錄"); return; }
    var result = merge(found);
    store();
    redraw();
    say("匯入 " + result.took + " 筆" + (result.kept ? "；" + result.kept + " 筆這裡已經有不同的內容，保留這裡的" : ""));
    listeners.forEach(function (f) { try { f(); } catch (e) { /* see above */ } });
  }
  $("#rec-file").addEventListener("change", function (e) {
    var file = e.target.files && e.target.files[0];
    if (!file) return;
    var reader = new FileReader();
    reader.onload = function () { take(String(reader.result || "")); e.target.value = ""; };
    reader.onerror = function () { say("這個檔案讀不了"); };
    reader.readAsText(file);
  });
  $("#rec-paste").addEventListener("click", function () {
    if (box.hidden) { box.hidden = false; box.focus(); say("貼上之後再按一次「貼上匯入」"); return; }
    if (box.value.trim()) take(box.value);
    box.value = "";
    box.hidden = true;
  });
  var armed = 0;
  $("#rec-clear").addEventListener("click", function (e) {
    // the frame of an artifact shows no confirm dialog, so the button asks for a second press
    if (Date.now() - armed > 4000) { armed = Date.now(); e.target.textContent = "再按一次就清掉"; setTimeout(function () { e.target.textContent = "清掉這次填的"; }, 4000); return; }
    armed = 0;
    e.target.textContent = "清掉這次填的";
    state.notes = {};
    state.added = [];
    store();
    redraw();
    say("清掉了");
    listeners.forEach(function (f) { try { f(); } catch (err) { /* see above */ } });
  });

  // ---- long tables with a search box -------------------------------------------------------------------------
  var filters = $$("input[data-rows]").map(function (input) {
    var scope = $(input.dataset.rows), shown = input.parentNode.querySelector(".count");
    var rows = scope ? $$("tbody tr", scope) : [];
    var box = scope && scope.closest ? scope.closest("details") : null;
    function run() {
      var text = input.value.trim().toLowerCase(), n = 0;
      rows.forEach(function (tr) { var ok = !text || tr.textContent.toLowerCase().indexOf(text) >= 0; tr.hidden = !ok; if (ok) n += 1; });
      if (shown) shown.textContent = n + " / " + rows.length + " 列";
      if (box && text) box.open = true;
    }
    input.addEventListener("input", run);
    run();
    return { input: input, scope: scope, run: run };
  });
  // a link to a row that a search hides, or that sits in a closed box, shows it
  function reveal() {
    var el = location.hash.length > 1 ? document.getElementById(location.hash.slice(1)) : null;
    if (!el) return;
    var hidden = el.hidden;
    filters.forEach(function (f) { if (hidden && f.scope && f.scope.contains(el)) { f.input.value = ""; f.run(); } });
    for (var box = el.closest ? el.closest("details") : null; box; box = box.parentNode && box.parentNode.closest ? box.parentNode.closest("details") : null) box.open = true;
    if (hidden || el.tagName === "TR") el.scrollIntoView();
  }
  window.addEventListener("hashchange", reveal);
  reveal();

  function offerSave(fn) {
    savers.push(fn);
    $("#rec-save").hidden = false;
  }
  // opened as a file, the browser can write the record next to it; inside an artifact that is the adapter's job
  if (location.protocol === "file:") {
    offerSave(function (name, text) {
      var a = document.createElement("a");
      a.href = URL.createObjectURL(new Blob([text], { type: "text/markdown;charset=utf-8" }));
      a.download = name;
      document.body.appendChild(a);
      a.click();
      a.remove();
    });
  }

  // what the artifact adapter (scripts/book-artifact.js) and the tests use
  window.smcTalk = {
    getState: function () { return JSON.parse(JSON.stringify(state)); },
    merge: function (other) { var r = merge(other); store(); redraw(); return r; },
    onChange: function (f) { listeners.push(f); },
    count: count,
    record: record,
    filename: filename,
    offerSave: offerSave,
    status: function (text) { $("#talk-sync").textContent = text; }
  };
})();
