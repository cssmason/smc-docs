# 05: 來源的標籤、合併和拆開、給別的模組的

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** 票 03、04；FEAT-0007 的票 01（資產的 CSV）、票 06（給其他模組的）；FEAT-0008 的票 02、03（合併、拆開、退場）。只動 smc-backend。

**What to build:** 資產的 CSV 多 `tags` 這個欄位，來源紀錄多 `tags_raw`，資產帶出 `sourceTags`，規則的條件 `sourceTags` 用它；合併、拆開、退場時人貼的標籤和人指定的關鍵度怎麼辦；`core.pub_asset` 多兩欄、`core.pub_asset_tag`、`core.pub_tag`。

## 不能動的

- 來源的標籤不是 SMC 的標籤：不進標籤的清單，別的模組讀不到。
- 來源的標籤只當文字（T-10）。
- 合併的結果不看哪一批先匯入（DC-119）：人貼的標籤和人指定的關鍵度照規格〈合併、拆開、退場〉的規則搬。
- 公開的 view 不受資料表的 policy 限制，要自己寫出範圍的條件（DC-19）。

## Backend

- [ ] AC-0026-56 CSV 的 `tags`：來源的對應把 `tags` 對到檔案的一欄。一格 `tier-2; pci ;;PCI`：來源紀錄的 `tags_raw` 是［`tier-2`、`pci`、`PCI`］；資產的 `sourceTags` 是 `tier-2` 和 `pci` 兩筆（`pci` 和 `PCI` 算同一個，顯示先看到的寫法），各附上那個來源。沒有對應這一欄的來源照舊，`sourceTags` 是空的。
- [ ] AC-0026-57 上限：一個詞 101 個字、或一筆 51 個詞：那一筆被拒絕，原因是 `over-limit`，`detail` 寫是 `tags`；同一批的其他筆照常。
- [ ] AC-0026-58 兩個來源的聯集：資產管理說 `tier-1`，端點防護說 `Tier-1` 和 `vip`：`sourceTags` 兩筆，`tier-1` 的 `dataSourceIds` 有兩個來源。端點防護那一筆變成來源不再回報：`vip` 不見了，`tier-1` 只剩一個來源。
- [ ] AC-0026-59 規則用來源的標籤：T2（`sourceTags`［`pci`］）讓 web-01 貼上「PCI」，K6 讓它是關鍵。下一批不再帶 `pci`：那一批處理完，「PCI」就拿掉了，規則算的變成高（K5）。條件寫 `PCI` 或全形的 `ｐｃｉ` 都對得到；寫 `pc` 對不到。
- [ ] AC-0026-60 來源的標籤不是 SMC 的標籤：`listAssetTags` 沒有 `tier-1`；`listAssets` 的 `tagIds` 篩不到它；`core.pub_asset_tag` 沒有它。
- [ ] AC-0026-61 合併時人貼的標籤：甲手動貼著「PCI」，乙手動貼著「待汰換」和「PCI」。乙併進甲（`mergeAssets`，或匯入讓它們併成一台，兩種都測）：甲貼著兩個，都是人貼的；乙沒有標籤。甲的關鍵度照合併之後的標籤重算。
- [ ] AC-0026-62 合併時人指定的關鍵度：留下的有、併進來的沒有：用留下的。留下的沒有、併進來的有：搬過來，理由、誰、什麼時候都跟著。兩邊都有、不一樣：取高的，稽核紀錄寫出另一個的級別和理由。兩邊都有、一樣：留下那一台的。
- [ ] AC-0026-63 拆開和退場：`splitAsset` 分出去的那一台沒有人貼的標籤、沒有人指定的關鍵度，原來那一台的還在；兩台都照現在的規則算過。`retireAsset` 之後改規則、重算，不影響它；`reactivateAsset` 之後照現在的規則。
- [ ] AC-0026-64 `core.pub_asset` 和 `core.pub_tag`：別的模組的帳號讀得到每台資產的 `criticality`（代碼，未分級是空的）和 `criticality_rank`；`core.pub_tag` 讀得到每個標籤的識別碼和名稱，不用設範圍。兩個 view 都沒有理由、規則、來源的標籤。
- [ ] AC-0026-65 `core.pub_asset_tag`：別的模組的帳號設了範圍，讀得到範圍內資產的（資產、區域、標籤），人貼的和規則貼的都有，一台資產、一個標籤一列；沒有設 `app.zones` 是 0 筆；它碰不到 `core.asset_tag` 和 `core.asset_rule`。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0026 smc-backend` 的輸出。
