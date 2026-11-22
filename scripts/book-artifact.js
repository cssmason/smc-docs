// Only in the page built with --artifact, for a copy that is published as a Claude artifact. The frame of an
// artifact refuses downloads and keeps browser storage per browser, so two capabilities of that runtime are used
// when they are there: `downloads` to hand the record over as a file, and `db` to keep the draft with the
// artifact (document discussion/draft, readable by its owner only). Opened anywhere else, window.claude does not
// exist and nothing here runs. Must not contain a closing script tag.
(function () {
  "use strict";
  var talk = window.smcTalk;
  if (!talk || !window.claude || typeof window.claude.use !== "function") return;
  var quiet = function () { /* the page works without the capability */ };

  window.claude.use("downloads").then(function (downloads) {
    if (!downloads) return;
    talk.offerSave(function (filename, text) { return downloads.save({ filename: filename, data: text }); });
  }).catch(quiet);

  window.claude.use("db").then(function (db) {
    if (!db) return;
    var ref = db.doc("discussion/draft");
    var last = "", writing = false, again = false, timer = 0;
    function push() {
      var json = JSON.stringify(talk.getState());
      if (json === last) return;
      if (writing) { again = true; return; }
      if (json.length > 200000) { talk.status("草稿太大，沒有同步；請先存成紀錄"); return; }
      writing = true;
      ref.set({ json: json, count: talk.count(), updatedAt: new Date().toISOString() }).then(function () {
        last = json;
        talk.status("草稿已同步");
      }, function () {
        talk.status("草稿沒有同步到，仍然留在這個瀏覽器");
      }).then(function () {
        writing = false;
        if (again) { again = false; push(); }
      });
    }
    function later() {
      clearTimeout(timer);
      timer = setTimeout(push, 1500);
    }
    var slow = setTimeout(function () { talk.status("還讀不到同步的草稿，先用這個瀏覽器裡的"); }, 10000);
    ref.get().then(function (snap) {
      clearTimeout(slow);
      if (snap && snap.exists) {
        var data = snap.data() || {};
        try {
          last = String(data.json || "");
          talk.merge(JSON.parse(last));
        } catch (e) { last = ""; }
      }
      talk.status("草稿會同步");
      talk.onChange(later);
      if (talk.count()) push();
    }, function () {
      clearTimeout(slow);
      talk.status("草稿只留在這個瀏覽器");
    });
  }).catch(quiet);
})();
