# 01: 一台資產被掃到的紀錄

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0027 的票 02（對到資產）、03（寫入的一側）、05（跟著資產）；FEAT-0007 的票 06（`core.pub_asset`）；FEAT-0006 的票 01（`core.pub_data_source`）。只動 smc-backend。

**What to build:** `vuln.scan_host` 多一欄 `last_authenticated_scan_at`；`vuln.asset_scan`（一台被掃到過的資產一列）和保住它的程式：一批掃描結果處理的時候、主機換了對到的資產的時候、資產合併和拆開的時候；`getAssetScanCoverage`。

## 不能動的

- `vuln.asset_scan` 只從 `vuln.scan_host` 合出來：不另外記一份「這台被掃過」。合的那一句只有一個地方寫，三種時機都叫它。
- 那一列和 `scan_host` 在同一個交易裡變。
- 看的是掃描自己說的時間（`scannedAt`），不是收到的時間。
- 對不到資產的主機不進這張表。
- 資產的名稱、類型、關鍵度、狀態都從 `core.pub_asset` 讀，`vuln` 不存。
- log 只有識別碼和筆數。

## Backend

- [ ] AC-0034-01 `vuln.scan_host.last_authenticated_scan_at`：登入掃的那一批把它寫成那一次的 `scannedAt`；沒有登入的那一批不動它，`last_scanned_at` 和 `is_authenticated` 照 FEAT-0027。規格〈例子〉web-01 在甲那裡的主機，12 月 15 日之後：`last_scanned_at` 是 12 月 15 日、`is_authenticated` 是 false、`last_authenticated_scan_at` 是 12 月 8 日。
- [ ] AC-0034-02 migration 填現有的主機：`is_authenticated` 是 true 的填成它的 `last_scanned_at`，其餘是空的；`vuln.asset_scan` 從現有的主機合出來。測試先放主機再跑 migration。
- [ ] AC-0034-03 一批放行之後，對得到資產的每一台主機的資產各有一列：`last_scanned_at` 是對到它的主機裡最晚的，`last_authenticated_scan_at` 一樣取最晚的（都沒有就是空的），`source_count` 是有主機對到它的來源數。〈例子〉12 月 20 日之後 web-01：12 月 20 日、12 月 8 日、2。
- [ ] AC-0034-04 同一個交易：處理一批的那個交易裡，動到的資產的那一列和 `scan_host` 一起變；交易失敗時兩邊都沒有變。比現有的還舊的那一批（FEAT-0027 拒絕的）不會讓時間往回走。
- [ ] AC-0034-05 對不到資產的主機沒有列：`198.51.100.77` 還沒進清冊時 `vuln.asset_scan` 沒有它；資產進來、主機重對上之後（FEAT-0027 的那一趟）才有，時間是 12 月 1 日，不是對上的那一天。
- [ ] AC-0034-06 主機換了對到的資產：一台主機從資產 A 改對到資產 B，A 和 B 的列都重新合；A 沒有別的主機對到它時，那一列刪掉。
- [ ] AC-0034-07 資產合併和拆開：兩台各有掃描紀錄的資產併成一台，留下的那一台的列是兩邊合起來的（時間取最晚、來源數重新數），併進來的那一台沒有列。拆開之後各自照自己的主機重新合。
- [ ] AC-0034-08 資產換區域：那一列的 `zone_id` 跟著變（外鍵 `ON UPDATE CASCADE`），沒有另外的程式；只看得到原來區域的人讀不到它了。
- [ ] AC-0034-09 退場和恢復：資產退場之後那一列還在、時間不變；恢復之後 `getAssetScanCoverage` 回的時間和退場前一樣。
- [ ] AC-0034-10 資料庫這一層：外鍵擋得下不存在的資產、和資產不一致的區域；沒有設 `app.zones` 時一列都讀不到；別的模組的帳號讀不到這張表。
- [ ] AC-0034-11 `getAssetScanCoverage`：〈例子〉1 月 25 日讀 web-01 和 sw-02，回應和規格寫的一樣（狀態、兩個時間、`windowDays`、`sources` 每一筆的六欄和順序）；沒有的時間那一欄不出現。最後一次掃剛好 30 天前是 `recent`，多一秒是 `stale`。已經退場的資產照回。
- [ ] AC-0034-12 `getAssetScanCoverage` 的錯誤和紀錄：不存在、不在範圍內、已經併入別台的資產都是 404 `asset.not-found`，三種的回應一樣；沒登入 401；沒有 `vuln:read` 403。成功的每一次留一筆讀取紀錄，對象是那台資產、帶區域。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0034 smc-backend` 的輸出。
- 要附的數字，不當門檻，和量測〈掃描涵蓋到哪些資產、多久沒掃了〉並排：一批一萬台主機，合那些列多久；一台對到很多個來源（例如 20 個）的資產合一次多久（量測沒有量這個）。
