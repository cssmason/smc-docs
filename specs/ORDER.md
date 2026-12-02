# 票的先後

**這一頁是 `scripts/check-tickets.mjs` 從每一張票的「Blocked by」那一行算出來的，不要手改。** 票改了之後執行 `node scripts/check-tickets.mjs --write`；`scripts/check.sh` 會比對。

- **第幾輪**：一張票等的票都在前面幾輪。同一輪的票彼此不等，可以同時做（同一個 repo 同時做兩張時用 worktree 隔開）。
- 「等誰」寫的是規格的編號和票的編號（`0002/01、03` 是 FEAT-0002 的票 01 和票 03）。帶 `*` 的只擋這張票的一部分（某一條 AC、畫面的部分）：票上寫了是哪一部分。
- 「里程碑」是這張票交得出去的里程碑，怎麼算的寫在〈里程碑〉那一節。它可能比規格的里程碑晚。
- 票上只寫到一份規格、沒有寫到哪一張時，算成等那一份的每一張票：只動後端的票只等它後端的票，寫的是畫面時只等它前端的票。
- **沒有算進輪次的**：平台的前置工作（每一份規格〈平台要先做的事〉；票上寫到的那幾項列在下面一節）、要先定的題目、要等公司答案的事。
- **輪次只看票等誰，不看哪一個里程碑先。** 同一輪裡先做哪幾張，看每一張票的「里程碑」那一欄：前面里程碑的先。
- 狀態是 `draft` 的票要等規格核定（PR 合併）才能做。這張表只回答「可以做了之後照什麼順序」。

一共 240 張票、31 輪：只動後端的 153 張、只動前端的 53 張、兩邊都動的 34 張。動到前端的票最晚在第 21 輪，動到後端的最晚在第 31 輪。

## 每一輪有幾張

| 輪 | 張數 | 後端 | 前端 | 哪幾份規格 |
|---|---|---|---|---|
| 1 | 5 | 4 | 2 | 0002、0003、0004、0005、0029 |
| 2 | 14 | 8 | 11 | 0002、0004、0005、0006、0011、0018、0019、0022、0030、0037 |
| 3 | 21 | 12 | 15 | 0003、0004、0006、0009、0011、0012、0013、0017、0018、0020、0022、0025、0035、0037、0038 |
| 4 | 15 | 10 | 8 | 0003、0004、0006、0010、0011、0012、0014、0018、0020、0021、0022、0023、0038 |
| 5 | 6 | 6 | 2 | 0006、0007、0011、0012、0018、0043 |
| 6 | 4 | 3 | 2 | 0007、0011、0013、0018 |
| 7 | 5 | 5 | 1 | 0007、0011、0012、0019、0027 |
| 8 | 4 | 4 | 2 | 0007、0011、0038 |
| 9 | 8 | 5 | 5 | 0007、0009、0013、0019、0026、0027 |
| 10 | 14 | 7 | 10 | 0008、0009、0013、0014、0015、0016、0019、0027、0028、0029、0039、0040 |
| 11 | 15 | 11 | 7 | 0008、0009、0010、0013、0015、0017、0020、0026、0027、0028、0032 |
| 12 | 12 | 9 | 4 | 0010、0014、0016、0017、0020、0026、0028、0033、0035、0043 |
| 13 | 19 | 11 | 9 | 0010、0014、0015、0016、0017、0020、0021、0022、0023、0024、0026、0030、0035、0037、0040、0043 |
| 14 | 13 | 8 | 5 | 0015、0016、0017、0024、0026、0031、0034、0036、0037、0040、0041 |
| 15 | 8 | 7 | 1 | 0015、0016、0017、0020、0022、0025、0026、0027 |
| 16 | 11 | 11 | 0 | 0015、0016、0020、0022、0025、0028、0029、0034、0039、0041 |
| 17 | 10 | 10 | 1 | 0021、0022、0025、0029、0034、0041、0043 |
| 18 | 6 | 6 | 1 | 0021、0022、0024、0029、0030、0043 |
| 19 | 6 | 6 | 0 | 0022、0023、0024、0025、0030 |
| 20 | 9 | 9 | 0 | 0023、0024、0025、0031、0033、0037 |
| 21 | 7 | 7 | 1 | 0023、0025、0031、0033、0037、0043 |
| 22 | 9 | 9 | 0 | 0023、0031、0033、0034、0035、0039、0040、0041、0042 |
| 23 | 7 | 7 | 0 | 0031、0032、0033、0035、0036、0040、0042 |
| 24 | 4 | 4 | 0 | 0031、0032、0034、0036 |
| 25 | 2 | 2 | 0 | 0032 |
| 26 | 1 | 1 | 0 | 0032 |
| 27 | 1 | 1 | 0 | 0032 |
| 28 | 1 | 1 | 0 | 0033 |
| 29 | 1 | 1 | 0 | 0034 |
| 30 | 1 | 1 | 0 | 0035 |
| 31 | 1 | 1 | 0 | 0036 |

## 每一份規格從第幾輪到第幾輪

| 規格 | 票 | 最早 | 最晚 |
|---|---|---|---|
| FEAT-0002 網路區域樹與資料範圍 | 5 | 1 | 2 |
| FEAT-0003 平台稽核 | 4 | 1 | 4 |
| FEAT-0004 登入、角色與權限 | 7 | 1 | 4 |
| FEAT-0005 資料模型與事件 | 3 | 1 | 2 |
| FEAT-0006 資料來源與匯入（第一份） | 4 | 2 | 5 |
| FEAT-0007 資產清冊（第一份） | 6 | 5 | 9 |
| FEAT-0008 資產清冊（第二份） | 3 | 10 | 11 |
| FEAT-0009 任務、指派與期限（第一份） | 6 | 3 | 11 |
| FEAT-0010 儀表板 | 6 | 4 | 13 |
| FEAT-0011 控制項與黃金規則 | 7 | 2 | 8 |
| FEAT-0012 框架、條文與對應 | 4 | 3 | 7 |
| FEAT-0013 規則評估：設定快照、檢查、結果 | 6 | 3 | 11 |
| FEAT-0014 規則評估：重評、評估的紀錄、設定太舊、試算 | 5 | 4 | 13 |
| FEAT-0015 合規率：存起來的數字、合規總覽、規則庫和框架上的數字、總覽的小工具 | 8 | 10 | 16 |
| FEAT-0016 由發現開任務：分組、加進現有的任務、自動開、發現解決後自動結束 | 7 | 10 | 16 |
| FEAT-0017 用檔案匯入控制項：一批變更一起送出、一起核准 | 7 | 3 | 15 |
| FEAT-0018 區域矩陣：每一對區域之間允許什麼 | 7 | 2 | 6 |
| FEAT-0019 設備規則：防火牆的規則收進來 | 5 | 2 | 10 |
| FEAT-0020 設備規則比區域矩陣：違規 | 8 | 3 | 16 |
| FEAT-0021 沒有政策管的流量、矩陣變更的試算、小工具 | 6 | 4 | 18 |
| FEAT-0022 例外：申請、簽核、生效 | 9 | 2 | 19 |
| FEAT-0023 例外：到期、撤銷、續期、快到期 | 7 | 4 | 22 |
| FEAT-0024 例外之後：任務、合規率、畫面上的標記 | 7 | 13 | 20 |
| FEAT-0025 降噪規則：把符合條件的發現先收起來 | 7 | 3 | 21 |
| FEAT-0026 資產清冊（第三份）：標籤、規則和關鍵度 | 7 | 9 | 15 |
| FEAT-0027 弱點發現（第一份）：掃描結果進來 | 6 | 7 | 15 |
| FEAT-0028 弱點發現（第二份）：弱點的情資 | 4 | 10 | 16 |
| FEAT-0029 分數與解釋（第一份）：發現的分數和嚴重度 | 5 | 1 | 18 |
| FEAT-0030 分數與解釋（第二份）：資產的分數 | 4 | 2 | 19 |
| FEAT-0031 例外和降噪進分數；對弱點的例外 | 7 | 14 | 24 |
| FEAT-0032 公式的修改：提出、試算、核准、重算 | 7 | 11 | 27 |
| FEAT-0033 弱點的排行和弱點發現的筆數 | 6 | 12 | 28 |
| FEAT-0034 掃描的涵蓋和太久沒確認的發現 | 7 | 14 | 29 |
| FEAT-0035 修法：發現帶著修法、照修法開任務 | 6 | 3 | 30 |
| FEAT-0036 先做哪一個修法：做了之後資產的分數降多少 | 4 | 14 | 31 |
| FEAT-0037 區域的搬移：把一個區域換到另一個上層 | 8 | 2 | 21 |
| FEAT-0038 用 CSV 匯入網段：先看每一列會做什麼，再整份套用 | 5 | 3 | 8 |
| FEAT-0039 依資產的關鍵度看弱點的發現 | 3 | 10 | 22 |
| FEAT-0040 防火牆規則的檢查 | 5 | 10 | 23 |
| FEAT-0041 用標籤指派任務和降噪 | 4 | 14 | 22 |
| FEAT-0042 任務這一邊的發現筆數存起來 | 2 | 22 | 23 |
| FEAT-0043 里程碑的走查 | 6 | 5 | 21 |

## 最長的一串（31 張）

一張等一張、不能同時做的最長的一串。它有幾張，全部做完至少就要幾輪：人再多也不會更少。要縮短，看這一串上的票。這一串有 3 個地方前一張只擋一部分；只算整張被擋住的，最長的一串是 29 張。最長的一串不只一條時，這裡列編號最前面的那一條。

| 輪 | 票 | 做什麼 | 動哪裡 | 前一張擋住它的 |
|---|---|---|---|---|
| 1 | [0002/01](/specs/FEAT-0002-zone-tree/issues/01-zone-tree-and-scope.md) | 建立區域，依資料範圍看區域樹 | 後端、前端 | — |
| 2 | [0002/03](/specs/FEAT-0002-zone-tree/issues/03-segments-and-address-lookup.md) | 網段和用位址查區域 | 後端、前端 | 整張 |
| 3 | [0003/04](/specs/FEAT-0003-platform-audit/issues/04-read-events.md) | 讀取敏感資料留下紀錄 | 後端、前端 | 一部分 |
| 4 | [0006/03](/specs/FEAT-0006-data-sources-and-uploads/issues/03-upload-csv.md) | 上傳 CSV：先預覽，確認了才寫 | 後端、前端 | 一部分 |
| 5 | [0007/01](/specs/FEAT-0007-asset-inventory/issues/01-asset-csv-and-source-records.md) | 資產的 CSV 和來源紀錄 | 後端 | 整張 |
| 6 | [0007/02](/specs/FEAT-0007-asset-inventory/issues/02-merge-into-assets.md) | 併成資產：認出同一台、每個屬性聽誰的 | 後端 | 整張 |
| 7 | [0007/03](/specs/FEAT-0007-asset-inventory/issues/03-zones-and-unzoned.md) | 歸區和未分區 | 後端、前端 | 整張 |
| 8 | [0007/06](/specs/FEAT-0007-asset-inventory/issues/06-for-other-modules.md) | 給其他模組讀的資產、查找和事件 | 後端 | 整張 |
| 9 | [0013/02](/specs/FEAT-0013-evaluation/issues/02-config-snapshots.md) | 設定快照：進來、存下來、對到資產 | 後端 | 整張 |
| 10 | [0013/03](/specs/FEAT-0013-evaluation/issues/03-checks-and-observe-mode.md) | 檢查寫在控制項裡、只觀察、試一條檢查 | 後端 | 整張 |
| 11 | [0013/04](/specs/FEAT-0013-evaluation/issues/04-evaluation-results-findings.md) | 評估、結果和發現 | 後端 | 整張 |
| 12 | [0016/01](/specs/FEAT-0016-tasks-from-findings/issues/01-tracked-findings.md) | 任務這一邊跟上發現 | 後端 | 整張 |
| 13 | [0016/02](/specs/FEAT-0016-tasks-from-findings/issues/02-list-and-count.md) | 還在的發現：清單和筆數 | 後端 | 整張 |
| 14 | [0016/03](/specs/FEAT-0016-tasks-from-findings/issues/03-open-from-findings.md) | 分組，人從發現開任務 | 後端 | 整張 |
| 15 | [0022/02](/specs/FEAT-0022-exceptions/issues/02-drafts-and-what-can-be-named.md) | 草稿、範圍，和申請的人說得出什麼 | 後端 | 整張 |
| 16 | [0022/03](/specs/FEAT-0022-exceptions/issues/03-preview-and-coverage.md) | 試算：蓋住什麼、要誰核准、到哪一天 | 後端 | 整張 |
| 17 | [0022/04](/specs/FEAT-0022-exceptions/issues/04-submit-and-approve.md) | 送出和簽核 | 後端 | 整張 |
| 18 | [0022/05](/specs/FEAT-0022-exceptions/issues/05-taking-effect.md) | 生效：蓋住哪些發現、寫回處置、之後才符合的 | 後端 | 整張 |
| 19 | [0023/01](/specs/FEAT-0023-exception-lifecycle/issues/01-expiry-and-what-ending-does.md) | 到期，和例外結束時做的事 | 後端 | 整張 |
| 20 | [0023/02](/specs/FEAT-0023-exception-lifecycle/issues/02-revoke-close-and-resolved.md) | 撤銷、申請人自己結束、問題都修好了 | 後端 | 整張 |
| 21 | [0031/02](/specs/FEAT-0031-exceptions-in-scores/issues/02-effects-on-the-finding.md) | 例外對分數的效果寫在發現上 | 後端 | 整張 |
| 22 | [0031/03](/specs/FEAT-0031-exceptions-in-scores/issues/03-scores-with-exceptions.md) | 分數照例外算 | 後端 | 整張 |
| 23 | [0032/01](/specs/FEAT-0032-formula-changes/issues/01-drafts-and-content-checks.md) | 一份修改的草稿和內容的檢查 | 後端 | 整張 |
| 24 | [0032/03](/specs/FEAT-0032-formula-changes/issues/03-trial-weaknesses-and-assets.md) | 試算：一次試算、弱點、資產 | 後端 | 整張 |
| 25 | [0032/02](/specs/FEAT-0032-formula-changes/issues/02-submit-approve-reject.md) | 送出、收回、核准、退回 | 後端 | 一部分 |
| 26 | [0032/05](/specs/FEAT-0032-formula-changes/issues/05-recalculation-after-approval.md) | 核准之後的重算 | 後端 | 整張 |
| 27 | [0032/07](/specs/FEAT-0032-formula-changes/issues/07-one-change-end-to-end.md) | 一份修改從頭走到尾 | 後端 | 整張 |
| 28 | [0033/06](/specs/FEAT-0033-weakness-ranking-and-counts/issues/06-ranking-and-counts-end-to-end.md) | 排行和筆數從頭走到尾 | 後端 | 整張 |
| 29 | [0034/07](/specs/FEAT-0034-scan-coverage-and-staleness/issues/07-coverage-and-lapse-end-to-end.md) | 涵蓋和太久沒確認從頭走到尾 | 後端 | 整張 |
| 30 | [0035/06](/specs/FEAT-0035-remediations/issues/06-remediations-end-to-end.md) | 修法和照修法分的任務從頭走到尾 | 後端 | 整張 |
| 31 | [0036/04](/specs/FEAT-0036-remediation-impacts/issues/04-remediation-impacts-end-to-end.md) | 修法的排行從頭走到尾 | 後端 | 整張 |

## 最多票在等的 12 張

這幾張晚了，後面晚的票最多。「直接等它的」是票上寫到它的；「連帶等它的」再加上等那些票的票。

| 票 | 做什麼 | 輪 | 直接等它的 | 連帶等它的 |
|---|---|---|---|---|
| [0002/01](/specs/FEAT-0002-zone-tree/issues/01-zone-tree-and-scope.md) | 建立區域，依資料範圍看區域樹 | 1 | 26 | 215 |
| [0004/02](/specs/FEAT-0004-sign-in-and-roles/issues/02-console-shell.md) | Console 的外殼：登入的導向、共用的請求層、選單和「我的帳號」 | 1 | 19 | 215 |
| [0003/01](/specs/FEAT-0003-platform-audit/issues/01-write-audit-events.md) | 每個改變狀態的操作留下一筆稽核紀錄，串成鏈 | 1 | 29 | 209 |
| [0002/03](/specs/FEAT-0002-zone-tree/issues/03-segments-and-address-lookup.md) | 網段和用位址查區域 | 2 | 10 | 193 |
| [0002/04](/specs/FEAT-0002-zone-tree/issues/04-zone-scope-grants.md) | 指派和收回資料範圍 | 2 | 7 | 189 |
| [0003/04](/specs/FEAT-0003-platform-audit/issues/04-read-events.md) | 讀取敏感資料留下紀錄 | 3 | 10 | 187 |
| [0004/01](/specs/FEAT-0004-sign-in-and-roles/issues/01-people-roles-and-current-session.md) | 人、角色和對應的資料；每個請求的權限；「我是誰」 | 2 | 11 | 181 |
| [0006/01](/specs/FEAT-0006-data-sources-and-uploads/issues/01-register-data-sources.md) | 登錄資料來源，看它新不新鮮 | 2 | 13 | 178 |
| [0006/02](/specs/FEAT-0006-data-sources-and-uploads/issues/02-run-pipeline.md) | 一批資料走的路：收、對應、算、寫 | 3 | 9 | 177 |
| [0006/03](/specs/FEAT-0006-data-sources-and-uploads/issues/03-upload-csv.md) | 上傳 CSV：先預覽，確認了才寫 | 4 | 10 | 176 |
| [0002/02](/specs/FEAT-0002-zone-tree/issues/02-rename-retire-zone.md) | 改名、改環境、停用和恢復區域 | 2 | 3 | 172 |
| [0007/01](/specs/FEAT-0007-asset-inventory/issues/01-asset-csv-and-source-records.md) | 資產的 CSV 和來源紀錄 | 5 | 5 | 171 |

## 平台的前置工作（票上寫到的 32 項）

每一份規格〈平台要先做的事〉列的工作不是票，沒有算進輪次。下面是票上寫到的那幾項：等它的票最早在第幾輪，它就要在那一輪開始之前做好。帶 `*` 的只擋那張票的一部分。有幾項是同一件事在兩份規格各列了一次，點進去那一項自己有寫。規格裡另外列的、沒有票寫到的（檢查的工具要認得新的表、模組的骨架這一類）不在這裡，看各份規格。

| 最早第幾輪 | 平台的前置工作 | 等它的票 |
|---|---|---|
| 1 | [FEAT-0002 第 1 項](/specs/FEAT-0002-zone-tree/spec.md)：把登入的人和他的資料範圍帶進每個請求 | 0002/01 |
| 1 | [FEAT-0003 第 1 項](/specs/FEAT-0003-platform-audit/spec.md)：`Actor` 分得出是人還是背景工作 | 0003/01 |
| 1 | [FEAT-0003 第 2 項](/specs/FEAT-0003-platform-audit/spec.md)：交易結束前的掛鉤 | 0003/01 |
| 2 | [FEAT-0002 第 2 項](/specs/FEAT-0002-zone-tree/spec.md)：`If-Match`（API-50） | 0002/02、0002/03*、0002/04*、0009/01、0011/01、0012/01 |
| 2 | [FEAT-0004 第 1 項](/specs/FEAT-0004-sign-in-and-roles/spec.md)：OpenID Connect 登入和登出 | 0004/01 |
| 2 | [FEAT-0004 第 3 項](/specs/FEAT-0004-sign-in-and-roles/spec.md)：CSRF 只認標頭 | 0004/01 |
| 2 | [FEAT-0004 第 4 項](/specs/FEAT-0004-sign-in-and-roles/spec.md)：每個請求向 `core` 問權限和範圍 | 0004/01 |
| 2 | [FEAT-0004 第 6 項](/specs/FEAT-0004-sign-in-and-roles/spec.md)：登入時通知 `core` | 0004/01 |
| 2 | [FEAT-0006 第 2 項](/specs/FEAT-0006-data-sources-and-uploads/spec.md)：PATCH 裡的 `null` | 0006/01 |
| 3 | [FEAT-0003 第 3 項](/specs/FEAT-0003-platform-audit/spec.md)：依契約的 `x-smc-read-audit` 記讀取 | 0003/04、0017/05 |
| 3 | [FEAT-0004 第 2 項](/specs/FEAT-0004-sign-in-and-roles/spec.md)：session 存資料庫 | 0004/04 |
| 3 | [FEAT-0004 第 5 項](/specs/FEAT-0004-sign-in-and-roles/spec.md)：定期向身分提供者確認 | 0004/05 |
| 3 | [FEAT-0011 第 1 項](/specs/FEAT-0011-controls/spec.md)：一次回好幾個錯 | 0018/01、0011/01、0022/01、0017/01 |
| 3 | [FEAT-0017 第 1 項](/specs/FEAT-0017-control-imports/spec.md)：前端要能拿契約的 schema 驗一份 JSON | 0017/06 |
| 4 | [FEAT-0006 第 3 項](/specs/FEAT-0006-data-sources-and-uploads/spec.md)：202 的回應 | 0006/03 |
| 4 | [FEAT-0009 第 1 項](/specs/FEAT-0009-tasks/spec.md)：把這個請求的群組放進交易 | 0022/01、0009/04 |
| 4 | [FEAT-0010 第 1 項](/specs/FEAT-0010-dashboard/spec.md)：`report` 模組的骨架 | 0010/03 |
| 4 | [FEAT-0010 第 2 項](/specs/FEAT-0010-dashboard/spec.md)：這個請求的角色給別的模組讀 | 0010/03 |
| 4 | [FEAT-0011 第 2 項](/specs/FEAT-0011-controls/spec.md)：POST 也認 `If-Match` | 0022/01、0011/02、0018/03、0017/03 |
| 4 | [FEAT-0022 第 1 項](/specs/FEAT-0022-exceptions/spec.md)：`exception` 的 pom 要宣告對 `connectivity` 的相依 | 0022/01 |
| 5 | [FEAT-0043 第 1 項](/specs/FEAT-0043-milestone-walks/spec.md)：測試用的身分提供者 | 0043/01*、0043/02*、0043/03*、0043/04*、0043/05*、0043/06* |
| 5 | [FEAT-0043 第 3 項](/specs/FEAT-0043-milestone-walks/spec.md)：smc-frontend 的走查 | 0043/01*、0043/02*、0043/03*、0043/04*、0043/05*、0043/06* |
| 5 | [FEAT-0043 第 4 項](/specs/FEAT-0043-milestone-walks/spec.md)：`.docs-ref` 同一版才走 | 0043/01*、0043/02*、0043/03*、0043/04*、0043/05*、0043/06* |
| 7 | [FEAT-0011 第 3 項](/specs/FEAT-0011-controls/spec.md)：檢查 `SECURITY DEFINER` 函數的寫法 | 0011/05 |
| 8 | [FEAT-0007 第 1 項](/specs/FEAT-0007-asset-inventory/spec.md)：用 POST 查的清單，前端要產生成「查詢」用的 hook | 0007/04 |
| 8 | [FEAT-0007 第 2 項](/specs/FEAT-0007-asset-inventory/spec.md)：後端的契約探針加一個用 POST 查、帶 body 和分頁參數的操作 | 0007/04 |
| 11 | [FEAT-0010 第 4 項](/specs/FEAT-0010-dashboard/spec.md)：用 POST 查的操作要產生成查詢的 hook | 0010/04 |
| 12 | [FEAT-0043 第 2 項](/specs/FEAT-0043-milestone-walks/spec.md)：可以撥的時鐘和叫得動的背景工作 | 0043/02*、0043/03*、0043/06* |
| 13 | [FEAT-0017 第 2 項](/specs/FEAT-0017-control-imports/spec.md)：advisory lock 的編號要有地方登記 | 0017/03 |
| 13 | [FEAT-0017 第 3 項](/specs/FEAT-0017-control-imports/spec.md)：一次回好幾個錯（FEAT-0011 的第 1 項）要能用在 409 | 0017/03 |
| 19 | [FEAT-0023 第 1 項](/specs/FEAT-0023-exception-lifecycle/spec.md)：背景的工作怎麼排（每小時、啟動時、只有一個程式在跑）照 FEAT-0010 的那一個 | 0023/01 |
| 19 | [FEAT-0023 第 2 項](/specs/FEAT-0023-exception-lifecycle/spec.md)：測試要能把「今天」往後撥 | 0023/01 |

## 里程碑

一份規格的里程碑是它的元件的里程碑（`product/roadmap.md`〈元件〉；規格開頭寫它從哪一個元件頁來）。一張票等的票在後面的里程碑時，它要到那個里程碑才做得完。所以這裡每一張票算在「它自己和它等的每一張票裡，最後面的那個里程碑」：這樣算，一個里程碑的票只等自己和前面里程碑的票，里程碑可以一個接一個交付。

畫面的票另外多看一件事：它可以對著 mock 先做（輪次是這樣算的），但要有後端才交得出去。所以它至少算在它那一份後端的票所在的里程碑：票上寫了「後端的票 NN 可以同時做」的看那幾張，沒寫的看那一份全部後端的票。

| 里程碑 | 票 | 後端 | 前端 | 最晚第幾輪 | 哪幾份規格（括號是只有幾張在這裡） |
|---|---|---|---|---|---|
| MVP-1 登入、區域與資料範圍 | 22 | 19 | 15 | 5 | 0002、0003、0004、0037（1）、0038（4）、0043（1） |
| MVP-2 資料來源與資產清冊 | 23 | 23 | 12 | 14 | 0005、0006、0007、0008、0026（3）、0037（2）、0038（1）、0043（1） |
| MVP-3 任務與總覽 | 18 | 14 | 10 | 16 | 0009、0010、0026（4）、0041（1）、0043（1） |
| MVP-4 黃金規則評估 | 47 | 32 | 17 | 17 | 0011、0012、0013、0014、0015、0016、0017、0040（1）、0041（1）、0043（1） |
| MVP-5 區域矩陣與違規 | 29 | 21 | 9 | 18 | 0018、0019、0020、0021、0037（1）、0040（1）、0043（1） |
| MVP-6 例外 | 40 | 29 | 12 | 23 | 0022、0023、0024、0025、0037（4）、0040（3）、0042、0043（1） |
| MVP-7 弱點與分數 | 61 | 49 | 12 | 31 | 0027、0028、0029、0030、0031、0032、0033、0034、0035、0036、0039、0041（2） |

### 比自己那一份規格的里程碑晚的票（28 張）

這些票因為等後面里程碑的票（畫面的票：因為它的後端在後面），算在後面。要讓它留在原來的里程碑，得把它等的那一部分拆出去或換個做法。帶 `*` 的只擋一部分。

| 票 | 做什麼 | 規格的里程碑 | 算在 | 把它往後推的票 |
|---|---|---|---|---|
| [0016/01](/specs/FEAT-0016-tasks-from-findings/issues/01-tracked-findings.md) | 任務這一邊跟上發現 | MVP-3 | MVP-4 | 0013/04 |
| [0016/02](/specs/FEAT-0016-tasks-from-findings/issues/02-list-and-count.md) | 還在的發現：清單和筆數 | MVP-3 | MVP-4 | 0016/01 |
| [0016/03](/specs/FEAT-0016-tasks-from-findings/issues/03-open-from-findings.md) | 分組，人從發現開任務 | MVP-3 | MVP-4 | 0016/01、0016/02 |
| [0016/04](/specs/FEAT-0016-tasks-from-findings/issues/04-join-and-auto-open.md) | 新的發現自己加進去、自動開；分組規則 | MVP-3 | MVP-4 | 0016/03 |
| [0016/05](/specs/FEAT-0016-tasks-from-findings/issues/05-task-follows-findings.md) | 任務跟著它的發現：解決、回報之後、離開 | MVP-3 | MVP-4 | 0016/04 |
| [0016/06](/specs/FEAT-0016-tasks-from-findings/issues/06-findings-page-and-dialog.md) | 發現的清單和開任務的畫面 | MVP-3 | MVP-4 | 0013/06*、0016/01、0016/02、0016/03、0016/04、0016/05 |
| [0016/07](/specs/FEAT-0016-tasks-from-findings/issues/07-task-detail-settings-widget.md) | 由發現開的任務的明細、分組的設定、總覽的小工具 | MVP-3 | MVP-4 | 0016/01、0016/02、0016/03、0016/04、0016/05 |
| [0026/04](/specs/FEAT-0026-asset-tags-and-criticality/issues/04-criticality-by-hand-lists-and-counts.md) | 人指定關鍵度、清單和筆數 | MVP-2 | MVP-3 | 0010/01、0010/06 |
| [0026/05](/specs/FEAT-0026-asset-tags-and-criticality/issues/05-source-tags-merges-and-views.md) | 來源的標籤、合併和拆開、給別的模組的 | MVP-2 | MVP-3 | 0026/04 |
| [0026/06](/specs/FEAT-0026-asset-tags-and-criticality/issues/06-asset-list-and-detail-screens.md) | 資產清單和明細上的標籤與關鍵度 | MVP-2 | MVP-3 | 0026/04 |
| [0026/07](/specs/FEAT-0026-asset-tags-and-criticality/issues/07-settings-and-overview-screens.md) | 設定裡的標籤和規則，總覽的小工具 | MVP-2 | MVP-3 | 0010/04、0010/05、0026/04 |
| [0037/02](/specs/FEAT-0037-zone-moves/issues/02-impact-and-digest.md) | 影響：`core` 自己算的那一半、問各模組的介面、摘要 | MVP-1 | MVP-2 | 0007/04、0026/02 |
| [0037/03](/specs/FEAT-0037-zone-moves/issues/03-impact-of-controls-and-matrix.md) | 影響裡 `compliance` 和 `connectivity` 的那幾行 | MVP-1 | MVP-5 | 0018/02、0019/02 |
| [0037/04](/specs/FEAT-0037-zone-moves/issues/04-impact-of-exceptions-and-tasks.md) | 影響裡 `exception` 和 `workflow` 的那幾行 | MVP-1 | MVP-6 | 0022/01、0022/03、0022/05、0025/03 |
| [0037/05](/specs/FEAT-0037-zone-moves/issues/05-confirming-a-move.md) | 確認：上層真的換了，和 `core` 自己跟上的事 | MVP-1 | MVP-2 | 0005/01、0026/03、0037/02 |
| [0037/06](/specs/FEAT-0037-zone-moves/issues/06-after-a-move.md) | 確認之後：重評、重比、把那裡的發現重看一遍 | MVP-1 | MVP-6 | 0022/05、0025/03 |
| [0037/07](/specs/FEAT-0037-zone-moves/issues/07-zone-move-screens.md) | 畫面：搬到別的上層、一次搬移、搬移的清單 | MVP-1 | MVP-6 | 0037/04、0037/06、0037/08 |
| [0037/08](/specs/FEAT-0037-zone-moves/issues/08-zone-moves-end-to-end.md) | 整個例子：從看影響到搬回去，四個模組一起 | MVP-1 | MVP-6 | 0037/04、0037/06 |
| [0038/05](/specs/FEAT-0038-zone-segment-imports/issues/05-assets-follow-and-end-to-end.md) | 資產跟著重新歸區，和整個例子 | MVP-1 | MVP-2 | 0007/03 |
| [0040/02](/specs/FEAT-0040-firewall-rule-checks/issues/02-compare-and-trial.md) | 比對，和試一條檢查 | MVP-4 | MVP-5 | 0019/01、0019/02、0019/03 |
| [0040/03](/specs/FEAT-0040-firewall-rule-checks/issues/03-evaluation-results-findings.md) | 評估、結果和發現 | MVP-4 | MVP-6 | 0022/05*、0024/03*、0024/04*、0025/05* |
| [0040/04](/specs/FEAT-0040-firewall-rule-checks/issues/04-rules-that-count.md) | 不符合的是哪幾條 | MVP-4 | MVP-6 | 0022/05*、0024/03*、0025/05*、0040/03 |
| [0040/05](/specs/FEAT-0040-firewall-rule-checks/issues/05-screens.md) | 畫面 | MVP-4 | MVP-6 | 0022/07*、0040/03、0040/04 |
| [0041/02](/specs/FEAT-0041-tag-conditions/issues/02-findings-pick-groups.md) | 替發現挑群組時看標籤和種類 | MVP-3 | MVP-4 | 0016/03、0016/04 |
| [0041/03](/specs/FEAT-0041-tag-conditions/issues/03-mute-rules-follow-tags.md) | 降噪規則的條件多標籤，蓋住的發現跟著標籤走 | MVP-3 | MVP-7 | 0031/05 |
| [0041/04](/specs/FEAT-0041-tag-conditions/issues/04-screens.md) | 規則的表單和清單上的標籤 | MVP-3 | MVP-7 | 0041/03 |
| [0042/01](/specs/FEAT-0042-tracked-finding-counts/issues/01-kept-counts.md) | 存的數字：記增減、交易結束時寫、每天比一次 | MVP-3 | MVP-6 | 0024/01、0025/05 |
| [0042/02](/specs/FEAT-0042-tracked-finding-counts/issues/02-counts-read-kept.md) | 筆數操作和每天的快照讀存的數字 | MVP-3 | MVP-6 | 0025/05、0042/01 |

### 出場條件由哪幾條驗收條件驗（27 條）

里程碑的出場條件寫在 `product/roadmap.md`〈里程碑〉。驗一條出場條件的驗收條件，那一行寫著「（MVP-1 的出場條件 ①）」；這張表從那些記號排出來。有票的里程碑，每一條出場條件至少要有一條驗收條件寫到它，沒有的會被擋下。

- 「在哪裡驗」是那幾條驗收條件寫在票的哪一段。只有後端：這一條是從 HTTP 驗的，沒有在畫面上驗。只有前端：這一條是在畫面上對著契約產生的 mock 驗的。
- 「交得出去」是那幾張票算在哪一個里程碑（算法在上面），取最晚的。比出場條件自己的里程碑晚時標「晚」：那個里程碑要到那時候才驗收得完。票後面括號裡的里程碑，是那一張比出場條件晚、算在哪裡。

| 出場條件 | 驗它的驗收條件 | 在哪裡驗 | 交得出去 |
|---|---|---|---|
| **MVP-1 ①** 兩個範圍不同的帳號登入，各自只列得出自己區域的資料，範圍外的網址回 404 | [0002/01](/specs/FEAT-0002-zone-tree/issues/01-zone-tree-and-scope.md)：AC-0002-03、AC-0002-07；[0043/01](/specs/FEAT-0043-milestone-walks/issues/01-mvp-1-walk.md)：AC-0043-03、AC-0043-08 | 後端、前端 | MVP-1 |
| **MVP-1 ②** 區域樹的新增、搬移、停用和範圍的指派都留下稽核紀錄 | [0002/01](/specs/FEAT-0002-zone-tree/issues/01-zone-tree-and-scope.md)：AC-0002-11；[0002/02](/specs/FEAT-0002-zone-tree/issues/02-rename-retire-zone.md)：AC-0002-24；[0002/04](/specs/FEAT-0002-zone-tree/issues/04-zone-scope-grants.md)：AC-0002-47；[0003/01](/specs/FEAT-0003-platform-audit/issues/01-write-audit-events.md)：AC-0003-01；[0003/02](/specs/FEAT-0003-platform-audit/issues/02-query-and-history.md)：AC-0003-11；[0037/05](/specs/FEAT-0037-zone-moves/issues/05-confirming-a-move.md)：AC-0037-56（MVP-2）；[0043/01](/specs/FEAT-0043-milestone-walks/issues/01-mvp-1-walk.md)：AC-0043-06、AC-0043-09 | 後端、前端 | **MVP-2（晚）** |
| **MVP-1 ③** 沒有設定範圍的帳號查不到任何資料 | [0002/01](/specs/FEAT-0002-zone-tree/issues/01-zone-tree-and-scope.md)：AC-0002-05；[0043/01](/specs/FEAT-0043-milestone-walks/issues/01-mvp-1-walk.md)：AC-0043-04、AC-0043-08 | 後端、前端 | MVP-1 |
| **MVP-2 ①** 兩個來源描述同一台資產時併成一筆，查得到每個屬性來自哪個來源 | [0007/02](/specs/FEAT-0007-asset-inventory/issues/02-merge-into-assets.md)：AC-0007-10；[0007/04](/specs/FEAT-0007-asset-inventory/issues/04-list-search-and-detail.md)：AC-0007-53；[0043/02](/specs/FEAT-0043-milestone-walks/issues/02-mvp-2-walk.md)：AC-0043-12、AC-0043-17 | 後端、前端 | MVP-2 |
| **MVP-2 ②** 資產依網段落到正確的區域，落不到的列在未分區 | [0007/03](/specs/FEAT-0007-asset-inventory/issues/03-zones-and-unzoned.md)：AC-0007-33、AC-0007-34；[0043/02](/specs/FEAT-0043-milestone-walks/issues/02-mvp-2-walk.md)：AC-0043-11、AC-0043-17 | 後端、前端 | MVP-2 |
| **MVP-2 ③** 來源超過預期的間隔沒更新時，清冊和來源清單都標出過期 | [0006/01](/specs/FEAT-0006-data-sources-and-uploads/issues/01-register-data-sources.md)：AC-0006-06；[0007/04](/specs/FEAT-0007-asset-inventory/issues/04-list-search-and-detail.md)：AC-0007-55；[0043/02](/specs/FEAT-0043-milestone-walks/issues/02-mvp-2-walk.md)：AC-0043-14、AC-0043-18 | 後端、前端 | MVP-2 |
| **MVP-2 ④** 手動改的值不會被下一次匯入蓋掉 | [0008/01](/specs/FEAT-0008-asset-corrections/issues/01-manual-values.md)：AC-0008-06；[0043/02](/specs/FEAT-0043-milestone-walks/issues/02-mvp-2-walk.md)：AC-0043-13、AC-0043-17 | 後端、前端 | MVP-2 |
| **MVP-3 ①** 一個任務依區域和資產類型派到對的群組，沒有規則符合時落到預設規則 | [0009/02](/specs/FEAT-0009-tasks/issues/02-open-assign-list.md)：AC-0009-16、AC-0009-19；[0043/03](/specs/FEAT-0043-milestone-walks/issues/03-mvp-3-walk.md)：AC-0043-20、AC-0043-27 | 後端、前端 | MVP-3 |
| **MVP-3 ②** 任務依期限規則算出到期日，逾期看得出來 | [0009/03](/specs/FEAT-0009-tasks/issues/03-due-dates.md)：AC-0009-29、AC-0009-36；[0043/03](/specs/FEAT-0043-milestone-walks/issues/03-mvp-3-walk.md)：AC-0043-21、AC-0043-23、AC-0043-27 | 後端、前端 | MVP-3 |
| **MVP-3 ③** 總覽的每個數字點得進對應的清單，並標出資料的更新時間 | [0010/04](/specs/FEAT-0010-dashboard/issues/04-overview-page.md)：AC-0010-44、AC-0010-48；[0043/03](/specs/FEAT-0043-milestone-walks/issues/03-mvp-3-walk.md)：AC-0043-24、AC-0043-28 | 後端、前端 | MVP-3 |
| **MVP-4 ①** 一組黃金規則對一個區域的網路設備設定評估，結果附當時的設定片段 | [0013/04](/specs/FEAT-0013-evaluation/issues/04-evaluation-results-findings.md)：AC-0013-37、AC-0013-38；[0043/04](/specs/FEAT-0043-milestone-walks/issues/04-mvp-4-walk.md)：AC-0043-32、AC-0043-37 | 後端、前端 | MVP-4 |
| **MVP-4 ②** 子區域的參數只能比上層嚴，放寬會被擋下 | [0011/05](/specs/FEAT-0011-controls/issues/05-zone-rules-only-stricter.md)：AC-0011-54；[0043/04](/specs/FEAT-0043-milestone-walks/issues/04-mvp-4-walk.md)：AC-0043-30、AC-0043-37 | 後端、前端 | MVP-4 |
| **MVP-4 ③** 一條控制項對得到至少一個框架的條文，合規率可以依框架和區域算出來 | [0012/02](/specs/FEAT-0012-frameworks/issues/02-mappings-and-gaps.md)：AC-0012-14；[0015/04](/specs/FEAT-0015-compliance-rate/issues/04-frameworks.md)：AC-0015-41；[0043/04](/specs/FEAT-0043-milestone-walks/issues/04-mvp-4-walk.md)：AC-0043-31、AC-0043-33、AC-0043-38 | 後端、前端 | MVP-4 |
| **MVP-4 ④** 評估出來的結果可以分組成任務（REM-02 在這裡驗收，見 X-01） | [0016/03](/specs/FEAT-0016-tasks-from-findings/issues/03-open-from-findings.md)：AC-0016-22；[0043/04](/specs/FEAT-0043-milestone-walks/issues/04-mvp-4-walk.md)：AC-0043-34、AC-0043-38 | 後端、前端 | MVP-4 |
| **MVP-5 ①** 矩陣可以從範本或 CSV 建立 | [0018/07](/specs/FEAT-0018-zone-matrix/issues/07-templates-and-csv.md)：AC-0018-67、AC-0018-70；[0043/05](/specs/FEAT-0043-milestone-walks/issues/05-mvp-5-walk.md)：AC-0043-39、AC-0043-45 | 後端、前端 | MVP-5 |
| **MVP-5 ②** 匯入一台設備的規則後，違反矩陣的規則列成違規並標出區域對 | [0020/06](/specs/FEAT-0020-matrix-violations/issues/06-read.md)：AC-0020-62；[0043/05](/specs/FEAT-0043-milestone-walks/issues/05-mvp-5-walk.md)：AC-0043-41、AC-0043-46 | 後端、前端 | MVP-5 |
| **MVP-5 ③** 違規進得了任務 | [0020/04](/specs/FEAT-0020-matrix-violations/issues/04-findings-and-enforcement.md)：AC-0020-37；[0043/05](/specs/FEAT-0043-milestone-walks/issues/05-mvp-5-walk.md)：AC-0043-42、AC-0043-46 | 後端、前端 | MVP-5 |
| **MVP-6 ①** 一個例外從申請、核准到到期走完，申請人自己核准會被擋下 | [0022/04](/specs/FEAT-0022-exceptions/issues/04-submit-and-approve.md)：AC-0022-35、AC-0022-39；[0022/05](/specs/FEAT-0022-exceptions/issues/05-taking-effect.md)：AC-0022-47；[0023/01](/specs/FEAT-0023-exception-lifecycle/issues/01-expiry-and-what-ending-does.md)：AC-0023-01、AC-0023-03；[0043/06](/specs/FEAT-0043-milestone-walks/issues/06-mvp-6-walk.md)：AC-0043-49、AC-0043-50、AC-0043-53、AC-0043-56 | 後端、前端 | MVP-6 |
| **MVP-6 ②** 例外的範圍可以是單一結果、資產、區域、區域對、控制項 | [0022/03](/specs/FEAT-0022-exceptions/issues/03-preview-and-coverage.md)：AC-0022-23 到 AC-0022-27；[0043/06](/specs/FEAT-0043-milestone-walks/issues/06-mvp-6-walk.md)：AC-0043-48、AC-0043-56 | 後端、前端 | MVP-6 |
| **MVP-6 ③** 到期後項目回到不合格，延期要重新核准並計次 | [0023/01](/specs/FEAT-0023-exception-lifecycle/issues/01-expiry-and-what-ending-does.md)：AC-0023-03；[0023/03](/specs/FEAT-0023-exception-lifecycle/issues/03-renewal.md)：AC-0023-24、AC-0023-27；[0024/02](/specs/FEAT-0024-after-exceptions/issues/02-return-after-exception-and-pending.md)：AC-0024-10、AC-0024-12；[0024/04](/specs/FEAT-0024-after-exceptions/issues/04-rate-with-exceptions.md)：AC-0024-37；[0043/06](/specs/FEAT-0043-milestone-walks/issues/06-mvp-6-walk.md)：AC-0043-52、AC-0043-53、AC-0043-57 | 後端、前端 | MVP-6 |
| **MVP-6 ④** 每種例外類型對合規率的影響和畫面上寫的一致 | [0024/04](/specs/FEAT-0024-after-exceptions/issues/04-rate-with-exceptions.md)：AC-0024-30、AC-0024-37；[0024/07](/specs/FEAT-0024-after-exceptions/issues/07-rate-and-marks-screens.md)：AC-0024-55；[0043/06](/specs/FEAT-0043-milestone-walks/issues/06-mvp-6-walk.md)：AC-0043-51、AC-0043-57 | 後端、前端 | MVP-6 |
| **MVP-6 ⑤** 申請、核准、修改都查得到紀錄 | [0022/06](/specs/FEAT-0022-exceptions/issues/06-read-and-records.md)：AC-0022-65、AC-0022-66；[0043/06](/specs/FEAT-0043-milestone-walks/issues/06-mvp-6-walk.md)：AC-0043-54、AC-0043-57 | 後端、前端 | MVP-6 |
| **MVP-7 ①** 同一個弱點出現在多台資產時，看得到一筆弱點和多筆發現 | [0027/03](/specs/FEAT-0027-scan-results/issues/03-weaknesses-and-findings.md)：AC-0027-30；[0027/05](/specs/FEAT-0027-scan-results/issues/05-lists-following-assets-and-views.md)：AC-0027-58 | 後端 | MVP-7 |
| **MVP-7 ②** 發現的分數用到情資，資產的分數用到關鍵度和是否對外 | [0029/03](/specs/FEAT-0029-finding-scores/issues/03-weakness-scores-and-recalculation.md)：AC-0029-28；[0030/02](/specs/FEAT-0030-asset-scores/issues/02-asset-scores-and-following.md)：AC-0030-15、AC-0030-16 | 後端 | MVP-7 |
| **MVP-7 ③** 分數拆得回每個因子的貢獻 | [0029/04](/specs/FEAT-0029-finding-scores/issues/04-reading-scores.md)：AC-0029-43；[0030/03](/specs/FEAT-0030-asset-scores/issues/03-reading-asset-scores.md)：AC-0030-32 | 後端 | MVP-7 |
| **MVP-7 ④** 例外對分數的影響和畫面上寫的一致（EXC-07 的另一半，見 X-05） | [0031/03](/specs/FEAT-0031-exceptions-in-scores/issues/03-scores-with-exceptions.md)：AC-0031-28；[0031/06](/specs/FEAT-0031-exceptions-in-scores/issues/06-screens.md)：AC-0031-59 | 後端、前端 | MVP-7 |
| **MVP-7 ⑤** 一個區域走完整個閉環：資產匯入、黃金規則評估、分數、例外簽核、修補任務 | [0031/07](/specs/FEAT-0031-exceptions-in-scores/issues/07-one-zone-end-to-end.md)：AC-0031-69 到 AC-0031-76、AC-0031-78 | 後端 | MVP-7 |

有驗收條件的 27 條裡：只在後端驗的 4 條，只在前端驗的 0 條，兩邊都驗的 23 條。要等後面的里程碑的 1 條：MVP-1 ②（MVP-2）。

## 第 1 輪（5 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0002/01](/specs/FEAT-0002-zone-tree/issues/01-zone-tree-and-scope.md) | 建立區域，依資料範圍看區域樹 | 後端、前端 | MVP-1 | — |
| [0003/01](/specs/FEAT-0003-platform-audit/issues/01-write-audit-events.md) | 每個改變狀態的操作留下一筆稽核紀錄，串成鏈 | 後端 | MVP-1 | — |
| [0004/02](/specs/FEAT-0004-sign-in-and-roles/issues/02-console-shell.md) | Console 的外殼：登入的導向、共用的請求層、選單和「我的帳號」 | 前端 | MVP-1 | — |
| [0005/01](/specs/FEAT-0005-findings-and-events/issues/01-events-through-the-outbox.md) | 事件：和資料一起寫入，每個訂閱者各自取件 | 後端 | MVP-2 | — |
| [0029/01](/specs/FEAT-0029-finding-scores/issues/01-formula-and-engine.md) | 公式和引擎 | 後端 | MVP-7 | — |

## 第 2 輪（14 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0002/02](/specs/FEAT-0002-zone-tree/issues/02-rename-retire-zone.md) | 改名、改環境、停用和恢復區域 | 後端、前端 | MVP-1 | 0002/01 |
| [0002/03](/specs/FEAT-0002-zone-tree/issues/03-segments-and-address-lookup.md) | 網段和用位址查區域 | 後端、前端 | MVP-1 | 0002/01 |
| [0002/04](/specs/FEAT-0002-zone-tree/issues/04-zone-scope-grants.md) | 指派和收回資料範圍 | 後端、前端 | MVP-1 | 0002/01 |
| [0002/05](/specs/FEAT-0002-zone-tree/issues/05-scope-filter-top-bar.md) | 頂部列的環境範圍和共用的區域篩選 | 前端 | MVP-1 | 0002/01 |
| [0004/01](/specs/FEAT-0004-sign-in-and-roles/issues/01-people-roles-and-current-session.md) | 人、角色和對應的資料；每個請求的權限；「我是誰」 | 後端 | MVP-1 | 0003/01* |
| [0005/02](/specs/FEAT-0005-findings-and-events/issues/02-register-findings.md) | 登記發現：同一件事認得出是同一筆 | 後端 | MVP-2 | 0002/01；0005/01 |
| [0005/03](/specs/FEAT-0005-findings-and-events/issues/03-event-backlog.md) | 看事件的積壓，重送失敗的 | 後端、前端 | MVP-2 | 0003/01*；0004/02*；0005/01 |
| [0006/01](/specs/FEAT-0006-data-sources-and-uploads/issues/01-register-data-sources.md) | 登錄資料來源，看它新不新鮮 | 後端、前端 | MVP-2 | 0003/01*；0004/02* |
| [0011/03](/specs/FEAT-0011-controls/issues/03-library-and-change-screens.md) | 規則庫和變更的畫面 | 前端 | MVP-4 | 0004/02 |
| [0018/05](/specs/FEAT-0018-zone-matrix/issues/05-matrix-screen.md) | 矩陣的畫面、查一對、版本 | 前端 | MVP-5 | 0002/01；0004/02 |
| [0019/05](/specs/FEAT-0019-device-rules/issues/05-screens.md) | 畫面：設備規則 | 前端 | MVP-5 | 0004/02 |
| [0022/07](/specs/FEAT-0022-exceptions/issues/07-apply-screen.md) | 申請的畫面 | 前端 | MVP-6 | 0004/02 |
| [0030/01](/specs/FEAT-0030-asset-scores/issues/01-asset-formula.md) | 公式裡資產的那一段和引擎 | 後端 | MVP-7 | 0029/01 |
| [0037/07](/specs/FEAT-0037-zone-moves/issues/07-zone-move-screens.md) | 畫面：搬到別的上層、一次搬移、搬移的清單 | 前端 | MVP-6 | 0002/01；0004/02 |

## 第 3 輪（21 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0003/02](/specs/FEAT-0003-platform-audit/issues/02-query-and-history.md) | 查全部的稽核紀錄，在區域的頁面看歷程 | 後端、前端 | MVP-1 | 0002/01*、03*；0003/01 |
| [0003/04](/specs/FEAT-0003-platform-audit/issues/04-read-events.md) | 讀取敏感資料留下紀錄 | 後端、前端 | MVP-1 | 0002/03*、04*；0003/01 |
| [0004/03](/specs/FEAT-0004-sign-in-and-roles/issues/03-roles-and-bindings.md) | 角色的清單，把群組或人對到角色 | 後端、前端 | MVP-1 | 0004/01、02* |
| [0004/04](/specs/FEAT-0004-sign-in-and-roles/issues/04-users-and-sessions.md) | 查使用者和登入中的 session，把一個人登出 | 後端、前端 | MVP-1 | 0004/01、02* |
| [0004/05](/specs/FEAT-0004-sign-in-and-roles/issues/05-changes-at-the-identity-provider.md) | 身分提供者那邊的異動跟著生效 | 後端 | MVP-1 | 0004/01 |
| [0004/06](/specs/FEAT-0004-sign-in-and-roles/issues/06-scope-grants-to-groups.md) | 資料範圍可以指派給群組 | 後端、前端 | MVP-1 | 0002/01、04；0004/01、02* |
| [0006/02](/specs/FEAT-0006-data-sources-and-uploads/issues/02-run-pipeline.md) | 一批資料走的路：收、對應、算、寫 | 後端 | MVP-2 | 0006/01 |
| [0009/01](/specs/FEAT-0009-tasks/issues/01-assignee-groups-and-rules.md) | 可以指派的群組和指派規則 | 後端、前端 | MVP-3 | 0002/01；0003/01*；0004/01、02 |
| [0011/07](/specs/FEAT-0011-controls/issues/07-zone-values-and-zone-page.md) | 適用範圍、各區域的值、區域頁的黃金規則 | 前端 | MVP-4 | 0002/01；0011/03 |
| [0012/03](/specs/FEAT-0012-frameworks/issues/03-framework-screens.md) | 框架和條文的畫面 | 前端 | MVP-4 | 0011/03 |
| [0013/05](/specs/FEAT-0013-evaluation/issues/05-check-editor-and-trial.md) | 檢查的編輯、模式和試一下 | 前端 | MVP-4 | 0011/03 |
| [0017/06](/specs/FEAT-0017-control-imports/issues/06-import-page.md) | 匯入頁：檔案、從試算表貼上、先只觀察 | 前端 | MVP-4 | 0011/03 |
| [0018/01](/specs/FEAT-0018-zone-matrix/issues/01-matrix-and-draft-changes.md) | 矩陣、格子，起草一份變更 | 後端 | MVP-5 | 0002/01；0003/01；0004/01 |
| [0018/06](/specs/FEAT-0018-zone-matrix/issues/06-edit-and-approve.md) | 修改矩陣、變更頁、核准 | 前端 | MVP-5 | 0018/05 |
| [0020/07](/specs/FEAT-0020-matrix-violations/issues/07-violation-screens.md) | 畫面：違規、矩陣上的數字 | 前端 | MVP-5 | 0018/05 |
| [0022/08](/specs/FEAT-0022-exceptions/issues/08-list-page-and-review.md) | 清單、例外頁、審核 | 前端 | MVP-6 | 0022/07 |
| [0025/06](/specs/FEAT-0025-mute-rules/issues/06-rule-screens.md) | 降噪規則的畫面 | 前端 | MVP-6 | 0022/07 |
| [0035/01](/specs/FEAT-0035-remediations/issues/01-fix-on-core-findings.md) | `core` 的發現帶著修法 | 後端 | MVP-7 | 0005/02 |
| [0037/01](/specs/FEAT-0037-zone-moves/issues/01-proposing-a-move.md) | 搬移本身：提出、清單、退回、撤回，和區域樹的鎖 | 後端 | MVP-1 | 0002/01、02；0003/01；0004/01 |
| [0038/02](/specs/FEAT-0038-zone-segment-imports/issues/02-row-outcomes-and-preview.md) | 一列會做什麼，和預覽 | 後端 | MVP-1 | 0002/01、03；0004/01 |
| [0038/04](/specs/FEAT-0038-zone-segment-imports/issues/04-segments-tab-export-and-import.md) | 畫面：網段分頁、匯出、匯入 | 前端 | MVP-1 | 0002/01、03；0004/02 |

## 第 4 輪（15 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0003/03](/specs/FEAT-0003-platform-audit/issues/03-verify-the-chain.md) | 驗證稽核紀錄沒有被改過 | 後端、前端 | MVP-1 | 0003/01、02* |
| [0004/07](/specs/FEAT-0004-sign-in-and-roles/issues/07-names-next-to-identifiers.md) | 歷程和清單顯示人名 | 後端、前端 | MVP-1 | 0002/04；0003/02、04；0004/01、02* |
| [0006/03](/specs/FEAT-0006-data-sources-and-uploads/issues/03-upload-csv.md) | 上傳 CSV：先預覽，確認了才寫 | 後端、前端 | MVP-2 | 0003/04*；0004/02*；0006/01*、02 |
| [0010/03](/specs/FEAT-0010-dashboard/issues/03-layouts.md) | 總覽的版面 | 後端 | MVP-3 | 0003/01*；0004/03 |
| [0011/01](/specs/FEAT-0011-controls/issues/01-draft-a-new-control.md) | 規則庫的資料，和起草一條新的控制項 | 後端 | MVP-4 | 0002/01；0003/01*、04*；0004/03 |
| [0012/04](/specs/FEAT-0012-frameworks/issues/04-control-requirements-and-library-filters.md) | 控制項的條文，和規則庫的篩選 | 前端 | MVP-4 | 0011/03；0012/03 |
| [0014/05](/specs/FEAT-0014-re-evaluation/issues/05-change-trial-screens.md) | 試算的畫面 | 前端 | MVP-4 | 0011/03；0013/05 |
| [0018/02](/specs/FEAT-0018-zone-matrix/issues/02-what-holds-for-a-pair.md) | 一對區域算數的是什麼；只能更嚴 | 後端 | MVP-5 | 0018/01 |
| [0018/04](/specs/FEAT-0018-zone-matrix/issues/04-templates-and-services.md) | 範本、有名稱的服務、矩陣上的區域 | 後端 | MVP-5 | 0018/01 |
| [0020/08](/specs/FEAT-0020-matrix-violations/issues/08-device-screens.md) | 畫面：設備的比對、對照表、矩陣變更多的兩個設定 | 前端 | MVP-5 | 0018/06 |
| [0021/05](/specs/FEAT-0021-matrix-gaps-and-trial/issues/05-uncovered-screens.md) | 畫面：沒有政策管的流量、照現況起草一格 | 前端 | MVP-5 | 0018/06；0020/07 |
| [0022/01](/specs/FEAT-0022-exceptions/issues/01-kinds-policies-and-roles.md) | 類型、政策、權限和角色 | 後端 | MVP-6 | 0002/01；0004/03 |
| [0023/06](/specs/FEAT-0023-exception-lifecycle/issues/06-ending-and-renewal-screens.md) | 例外頁：結束、撤銷、續期 | 前端 | MVP-6 | 0022/07、08 |
| [0038/01](/specs/FEAT-0038-zone-segment-imports/issues/01-all-segments-list.md) | 全部網段的清單 | 後端 | MVP-1 | 0002/01、03；0003/04* |
| [0038/03](/specs/FEAT-0038-zone-segment-imports/issues/03-applying-an-import.md) | 整份套用 | 後端 | MVP-1 | 0003/01、02*；0038/02 |

## 第 5 輪（6 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0006/04](/specs/FEAT-0006-data-sources-and-uploads/issues/04-guards-and-run-pages.md) | 擋下看起來不對的批次；批次的清單和被拒絕的資料 | 後端、前端 | MVP-2 | 0004/02*；0006/02、03 |
| [0007/01](/specs/FEAT-0007-asset-inventory/issues/01-asset-csv-and-source-records.md) | 資產的 CSV 和來源紀錄 | 後端 | MVP-2 | 0002/03；0006/02、03 |
| [0011/02](/specs/FEAT-0011-controls/issues/02-submit-approve-reject.md) | 送出、收回、核准、退回：一條新的控制項生效 | 後端 | MVP-4 | 0011/01 |
| [0012/01](/specs/FEAT-0012-frameworks/issues/01-frameworks-and-requirements.md) | 框架和條文 | 後端 | MVP-4 | 0002/01；0003/01*；0004/03；0011/01 |
| [0018/03](/specs/FEAT-0018-zone-matrix/issues/03-submit-approve-versions.md) | 送出、核准、退回；矩陣的版本 | 後端 | MVP-5 | 0018/02 |
| [0043/01](/specs/FEAT-0043-milestone-walks/issues/01-mvp-1-walk.md) | MVP-1 的走查：登入、區域與資料範圍 | 後端、前端 | MVP-1 | 0002/01、02、03、04、05*；0003/01、02、03、04*；0004/01、02*、03、04*、06*、07* |

## 第 6 輪（4 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0007/02](/specs/FEAT-0007-asset-inventory/issues/02-merge-into-assets.md) | 併成資產：認出同一台、每個屬性聽誰的 | 後端 | MVP-2 | 0003/01*；0007/01 |
| [0011/04](/specs/FEAT-0011-controls/issues/04-versions-and-retirement.md) | 改版和退役 | 後端、前端 | MVP-4 | 0011/02、03* |
| [0013/01](/specs/FEAT-0013-evaluation/issues/01-platforms-masking-blocks.md) | 平台、遮蔽和分區塊 | 後端 | MVP-4 | 0003/01；0006/02、03、04；0011/01 |
| [0018/07](/specs/FEAT-0018-zone-matrix/issues/07-templates-and-csv.md) | 從範本或 CSV 建立矩陣；匯出 | 前端 | MVP-5 | 0018/03*、04*、06 |

## 第 7 輪（5 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0007/03](/specs/FEAT-0007-asset-inventory/issues/03-zones-and-unzoned.md) | 歸區和未分區 | 後端、前端 | MVP-2 | 0002/01、02、03、04；0003/01*；0007/02 |
| [0011/05](/specs/FEAT-0011-controls/issues/05-zone-rules-only-stricter.md) | 區域規則：綁在哪些區域、各區域的值、只能更嚴 | 後端 | MVP-4 | 0002/01、04；0011/04 |
| [0012/02](/specs/FEAT-0012-frameworks/issues/02-mappings-and-gaps.md) | 對應和缺口 | 後端 | MVP-4 | 0011/02、04；0012/01 |
| [0019/01](/specs/FEAT-0019-device-rules/issues/01-connector.md) | 連接器：一列一條規則 | 後端 | MVP-5 | 0006/02；0013/01 |
| [0027/01](/specs/FEAT-0027-scan-results/issues/01-connector-and-rows.md) | 掃描結果的連接器和一列怎麼讀 | 後端 | MVP-7 | 0006/01、02、03；0013/01 |

## 第 8 輪（4 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0007/04](/specs/FEAT-0007-asset-inventory/issues/04-list-search-and-detail.md) | 資產的清單、搜尋和明細 | 後端、前端 | MVP-2 | 0003/04*；0004/02*；0007/02、03 |
| [0007/06](/specs/FEAT-0007-asset-inventory/issues/06-for-other-modules.md) | 給其他模組讀的資產、查找和事件 | 後端 | MVP-2 | 0005/01*；0007/03 |
| [0011/06](/specs/FEAT-0011-controls/issues/06-golden-rules-of-a-zone.md) | 黃金規則：每個區域實際算數的值 | 後端 | MVP-4 | 0011/05 |
| [0038/05](/specs/FEAT-0038-zone-segment-imports/issues/05-assets-follow-and-end-to-end.md) | 資產跟著重新歸區，和整個例子 | 後端、前端 | MVP-2 | 0007/03；0038/01、02、03、04 |

## 第 9 輪（8 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0007/05](/specs/FEAT-0007-asset-inventory/issues/05-type-and-os-classification.md) | 類型和作業系統的分類 | 後端、前端 | MVP-2 | 0003/01*；0007/04 |
| [0009/02](/specs/FEAT-0009-tasks/issues/02-open-assign-list.md) | 開任務、照規則派、清單和明細 | 後端、前端 | MVP-3 | 0003/04*；0007/03、06；0009/01 |
| [0013/02](/specs/FEAT-0013-evaluation/issues/02-config-snapshots.md) | 設定快照：進來、存下來、對到資產 | 後端 | MVP-4 | 0002/01；0006/01、03、04；0007/03、06；0013/01 |
| [0013/06](/specs/FEAT-0013-evaluation/issues/06-results-snapshots-platforms-screens.md) | 結果、快照和平台的畫面 | 前端 | MVP-4 | 0007/04；0011/03 |
| [0019/02](/specs/FEAT-0019-device-rules/issues/02-write-and-match.md) | 寫入：規則集、整台換新、對到資產 | 後端 | MVP-5 | 0007/06；0019/01 |
| [0026/06](/specs/FEAT-0026-asset-tags-and-criticality/issues/06-asset-list-and-detail-screens.md) | 資產清單和明細上的標籤與關鍵度 | 前端 | MVP-3 | 0007/04 |
| [0027/02](/specs/FEAT-0027-scan-results/issues/02-matching-hosts-to-assets.md) | 對到資產，和對不到的主機 | 後端 | MVP-7 | 0007/06；0027/01 |
| [0027/06](/specs/FEAT-0027-scan-results/issues/06-vulnerability-screens.md) | 弱點的畫面 | 前端 | MVP-7 | 0006/03；0007/04 |

## 第 10 輪（14 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0008/01](/specs/FEAT-0008-asset-corrections/issues/01-manual-values.md) | 手動新增、修改和還原 | 後端、前端 | MVP-2 | 0003/01*；0004/03；0007/02、04、05 |
| [0009/03](/specs/FEAT-0009-tasks/issues/03-due-dates.md) | 期限：政策、到期日、逾期 | 後端、前端 | MVP-3 | 0003/01*；0009/02 |
| [0009/04](/specs/FEAT-0009-tasks/issues/04-handlers.md) | 處理的人：看得到派給自己群組的任務、回報、留言、確認 | 後端、前端 | MVP-3 | 0003/01*；0004/03；0009/02 |
| [0013/03](/specs/FEAT-0013-evaluation/issues/03-checks-and-observe-mode.md) | 檢查寫在控制項裡、只觀察、試一條檢查 | 後端 | MVP-4 | 0011/01、02、04；0013/01、02 |
| [0014/04](/specs/FEAT-0014-re-evaluation/issues/04-runs-and-stale-screens.md) | 評估的紀錄、重新評估和設定太舊的畫面 | 前端 | MVP-4 | 0013/06 |
| [0015/06](/specs/FEAT-0015-compliance-rate/issues/06-compliance-overview.md) | 合規總覽 | 前端 | MVP-4 | 0002/05；0004/02；0013/06 |
| [0016/06](/specs/FEAT-0016-tasks-from-findings/issues/06-findings-page-and-dialog.md) | 發現的清單和開任務的畫面 | 前端 | MVP-4 | 0009/02；0013/06* |
| [0019/03](/specs/FEAT-0019-device-rules/issues/03-read-rules.md) | 讀：規則集和規則 | 後端 | MVP-5 | 0019/02 |
| [0019/04](/specs/FEAT-0019-device-rules/issues/04-for-other-modules.md) | 給別的模組：公開的 view、事件、跟著資產 | 後端 | MVP-5 | 0005/01；0019/02 |
| [0027/03](/specs/FEAT-0027-scan-results/issues/03-weaknesses-and-findings.md) | 弱點，和把結果登記成發現 | 後端 | MVP-7 | 0005/02；0027/01、02 |
| [0028/04](/specs/FEAT-0028-weakness-intel/issues/04-intel-screens.md) | 情資的畫面 | 前端 | MVP-7 | 0006/01、03；0027/06 |
| [0029/05](/specs/FEAT-0029-finding-scores/issues/05-score-screens.md) | 分數的畫面 | 前端 | MVP-7 | 0013/06；0020/07；0027/06 |
| [0039/03](/specs/FEAT-0039-findings-by-asset-criticality/issues/03-screens.md) | 畫面：依資產的關鍵度篩和排 | 前端 | MVP-7 | 0026/06；0027/06 |
| [0040/05](/specs/FEAT-0040-firewall-rule-checks/issues/05-screens.md) | 畫面 | 前端 | MVP-6 | 0011/03；0013/05、06；0019/05；0022/07* |

## 第 11 輪（15 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0008/02](/specs/FEAT-0008-asset-corrections/issues/02-merge-split-and-candidates.md) | 合併、拆開和「可能是同一台」 | 後端、前端 | MVP-2 | 0003/01*；0007/02、04；0008/01 |
| [0008/03](/specs/FEAT-0008-asset-corrections/issues/03-missing-and-retired.md) | 可能已不存在和退場 | 後端、前端 | MVP-2 | 0003/01*；0005/01*；0007/02、04、06；0008/01 |
| [0009/05](/specs/FEAT-0009-tasks/issues/05-reassign-change-cancel.md) | 改派、修改、取消 | 後端、前端 | MVP-3 | 0003/01*；0009/02、04 |
| [0009/06](/specs/FEAT-0009-tasks/issues/06-follow-assets-and-pub-view.md) | 跟著資產變；給別的模組讀的任務 | 後端 | MVP-3 | 0005/01；0007/06；0009/02、04 |
| [0010/02](/specs/FEAT-0010-dashboard/issues/02-task-counts.md) | 任務的筆數 | 後端 | MVP-3 | 0009/02、03、04 |
| [0010/04](/specs/FEAT-0010-dashboard/issues/04-overview-page.md) | 總覽這一頁 | 前端 | MVP-3 | 0002/05；0004/02；0007/04；0009/02、03、04 |
| [0013/04](/specs/FEAT-0013-evaluation/issues/04-evaluation-results-findings.md) | 評估、結果和發現 | 後端 | MVP-4 | 0005/01、02；0007/06；0011/05、06；0013/01、02、03 |
| [0015/07](/specs/FEAT-0015-compliance-rate/issues/07-numbers-on-library-and-frameworks.md) | 規則庫、控制項、框架和條文上的數字 | 前端 | MVP-4 | 0011/03；0012/03；0013/06；0015/06 |
| [0017/01](/specs/FEAT-0017-control-imports/issues/01-create-a-set.md) | 從一份清單建立一批草稿 | 後端 | MVP-4 | 0011/01、02、04；0013/03 |
| [0017/07](/specs/FEAT-0017-control-imports/issues/07-set-page-and-export.md) | 批次頁、變更頁上的批次、匯出 | 前端 | MVP-4 | 0011/03；0014/04；0017/06 |
| [0020/01](/specs/FEAT-0020-matrix-violations/issues/01-device-zone-map.md) | 設備的區域對照 | 後端 | MVP-5 | 0018/01；0019/04 |
| [0026/01](/specs/FEAT-0026-asset-tags-and-criticality/issues/01-tags-and-manual-tagging.md) | 標籤的清單和手動貼標籤 | 後端 | MVP-2 | 0003/01；0007/01、02、04；0008/01 |
| [0027/04](/specs/FEAT-0027-scan-results/issues/04-what-a-batch-no-longer-reports.md) | 一批裡沒出現的問題，和怎麼算修好了 | 後端 | MVP-7 | 0027/03 |
| [0028/01](/specs/FEAT-0028-weakness-intel/issues/01-intel-connectors-and-records.md) | 三種情資的連接器、來源紀錄，和掃描結果多的五個欄位 | 後端 | MVP-7 | 0006/01、02、03；0027/01、03 |
| [0032/06](/specs/FEAT-0032-formula-changes/issues/06-screens.md) | 畫面：公式的修改、試算、核准 | 前端 | MVP-7 | 0029/05 |

## 第 12 輪（12 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0010/01](/specs/FEAT-0010-dashboard/issues/01-asset-and-source-counts.md) | 資產和來源的筆數 | 後端 | MVP-3 | 0006/01；0007/03、04；0008/03* |
| [0010/05](/specs/FEAT-0010-dashboard/issues/05-customise-and-role-defaults.md) | 調整版面、角色的預設 | 前端 | MVP-3 | 0010/04 |
| [0014/01](/specs/FEAT-0014-re-evaluation/issues/01-re-evaluation-and-runs.md) | 重評的三種起因和評估的紀錄 | 後端 | MVP-4 | 0011/02、04、05；0013/04 |
| [0016/01](/specs/FEAT-0016-tasks-from-findings/issues/01-tracked-findings.md) | 任務這一邊跟上發現 | 後端 | MVP-4 | 0005/01、02；0009/03；0013/04 |
| [0016/07](/specs/FEAT-0016-tasks-from-findings/issues/07-task-detail-settings-widget.md) | 由發現開的任務的明細、分組的設定、總覽的小工具 | 前端 | MVP-4 | 0009/02、04；0010/04* |
| [0017/02](/specs/FEAT-0017-control-imports/issues/02-read-sets.md) | 讀批次、成員和清單 | 後端 | MVP-4 | 0017/01 |
| [0020/02](/specs/FEAT-0020-matrix-violations/issues/02-rule-spans.md) | 一條規則落在哪些區域 | 後端 | MVP-5 | 0002/03；0020/01 |
| [0026/02](/specs/FEAT-0026-asset-tags-and-criticality/issues/02-rules-and-preview.md) | 規則和試算 | 後端 | MVP-2 | 0002/01；0026/01 |
| [0028/02](/specs/FEAT-0028-weakness-intel/issues/02-effective-values-and-events.md) | 弱點上算數的值、什麼時候算、事件 | 後端 | MVP-7 | 0005/01；0027/03；0028/01 |
| [0033/05](/specs/FEAT-0033-weakness-ranking-and-counts/issues/05-screens.md) | 畫面：弱點的排行、清單的兩個切換、資產頁的弱點、三種小工具 | 前端 | MVP-7 | 0007/04；0010/04；0027/06 |
| [0035/02](/specs/FEAT-0035-remediations/issues/02-remediations-from-scan-records.md) | 修法怎麼來、發現的修法、上線時補算 | 後端 | MVP-7 | 0027/01、03、04；0035/01 |
| [0043/02](/specs/FEAT-0043-milestone-walks/issues/02-mvp-2-walk.md) | MVP-2 的走查：資料來源與資產清冊 | 後端、前端 | MVP-2 | 0006/01、02、03、04；0007/01、02、03、04、05*；0008/01、02*、03*；0043/01 |

## 第 13 輪（19 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0010/06](/specs/FEAT-0010-dashboard/issues/06-daily-snapshot.md) | 每天的快照 | 後端 | MVP-3 | 0010/01、02、03 |
| [0014/02](/specs/FEAT-0014-re-evaluation/issues/02-stale-configs.md) | 設定太舊 | 後端 | MVP-4 | 0014/01 |
| [0014/03](/specs/FEAT-0014-re-evaluation/issues/03-change-trial.md) | 試算一份變更 | 後端 | MVP-4 | 0011/02、05；0013/03、04；0014/01 |
| [0015/01](/specs/FEAT-0015-compliance-rate/issues/01-kept-counts.md) | 存起來的數字 | 後端 | MVP-4 | 0013/04；0014/01 |
| [0015/08](/specs/FEAT-0015-compliance-rate/issues/08-dashboard-widgets.md) | 總覽的三個合規小工具 | 前端 | MVP-4 | 0010/04、05；0015/06 |
| [0016/02](/specs/FEAT-0016-tasks-from-findings/issues/02-list-and-count.md) | 還在的發現：清單和筆數 | 後端 | MVP-4 | 0010/02；0016/01 |
| [0017/03](/specs/FEAT-0017-control-imports/issues/03-submit-withdraw-delete.md) | 送出、收回、刪除；成員不能單獨動 | 後端 | MVP-4 | 0011/02；0017/01、02 |
| [0020/03](/specs/FEAT-0020-matrix-violations/issues/03-compare-and-violations.md) | 比矩陣、每一條規則的結果、違規 | 後端 | MVP-5 | 0018/02；0020/02 |
| [0021/06](/specs/FEAT-0021-matrix-gaps-and-trial/issues/06-trial-screens-and-widgets.md) | 畫面：變更上的試算、總覽的兩種小工具 | 前端 | MVP-5 | 0010/04、05；0018/06；0020/08 |
| [0022/09](/specs/FEAT-0022-exceptions/issues/09-policy-settings-and-entry-points.md) | 政策的設定，和從別的畫面開始申請 | 前端 | MVP-6 | 0011/03；0016/07；0020/07；0022/07 |
| [0023/07](/specs/FEAT-0023-exception-lifecycle/issues/07-list-and-widgets.md) | 清單的「快到期」，和總覽的四種小工具 | 前端 | MVP-6 | 0010/04、05；0022/08 |
| [0024/06](/specs/FEAT-0024-after-exceptions/issues/06-task-screens.md) | 任務和發現的畫面上的例外 | 前端 | MVP-6 | 0016/06、07；0022/08 |
| [0026/03](/specs/FEAT-0026-asset-tags-and-criticality/issues/03-two-steps-and-recalculation.md) | 貼標籤、定關鍵度這兩步，和重算一遍 | 後端 | MVP-2 | 0005/01；0007/02、03；0026/01、02 |
| [0026/07](/specs/FEAT-0026-asset-tags-and-criticality/issues/07-settings-and-overview-screens.md) | 設定裡的標籤和規則，總覽的小工具 | 前端 | MVP-3 | 0002/01；0010/04、05 |
| [0030/04](/specs/FEAT-0030-asset-scores/issues/04-asset-score-screens.md) | 資產分數的畫面 | 前端 | MVP-7 | 0007/04；0010/04、05；0029/05 |
| [0035/05](/specs/FEAT-0035-remediations/issues/05-remediation-screens.md) | 畫面：發現上的修法、修法的頁面、照修法分的任務 | 前端 | MVP-7 | 0016/06、07；0027/06 |
| [0037/02](/specs/FEAT-0037-zone-moves/issues/02-impact-and-digest.md) | 影響：`core` 自己算的那一半、問各模組的介面、摘要 | 後端 | MVP-2 | 0002/03、04；0004/06；0007/04；0026/02；0037/01 |
| [0040/01](/specs/FEAT-0040-firewall-rule-checks/issues/01-rule-checks-in-controls.md) | 設備規則的檢查是控制項內容的一部分 | 後端 | MVP-4 | 0011/01、02、04；0013/03；0017/01*、02* |
| [0043/03](/specs/FEAT-0043-milestone-walks/issues/03-mvp-3-walk.md) | MVP-3 的走查：任務與總覽 | 後端、前端 | MVP-3 | 0009/01、02、03、04、05*；0010/01、02、03、04*、05*；0043/02 |

## 第 14 輪（13 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0015/02](/specs/FEAT-0015-compliance-rate/issues/02-compliance-rate.md) | 合規率和依一種分類的合規率 | 後端 | MVP-4 | 0015/01 |
| [0015/03](/specs/FEAT-0015-compliance-rate/issues/03-zone-tree.md) | 區域的樹 | 後端 | MVP-4 | 0002/01；0015/01 |
| [0016/03](/specs/FEAT-0016-tasks-from-findings/issues/03-open-from-findings.md) | 分組，人從發現開任務 | 後端 | MVP-4 | 0009/02、03；0016/01、02 |
| [0017/04](/specs/FEAT-0017-control-imports/issues/04-approve-reject.md) | 核准和退回一批；核准之後評估一次 | 後端 | MVP-4 | 0011/02、04；0014/01；0017/03 |
| [0024/07](/specs/FEAT-0024-after-exceptions/issues/07-rate-and-marks-screens.md) | 兩個合規率，和評估結果、違規上的標記 | 前端 | MVP-6 | 0013/06；0015/06、08；0020/07；0022/08 |
| [0026/04](/specs/FEAT-0026-asset-tags-and-criticality/issues/04-criticality-by-hand-lists-and-counts.md) | 人指定關鍵度、清單和筆數 | 後端 | MVP-3 | 0010/01、06；0026/03 |
| [0031/06](/specs/FEAT-0031-exceptions-in-scores/issues/06-screens.md) | 畫面：對弱點申請例外、算幾分、降噪的條件 | 前端 | MVP-7 | 0022/07、08、09；0025/06；0027/06；0029/05；0030/04 |
| [0034/06](/specs/FEAT-0034-scan-coverage-and-staleness/issues/06-screens.md) | 畫面：涵蓋、資產頁的掃描、發現的最後確認、三種小工具 | 前端 | MVP-7 | 0007/04；0010/04；0015/08；0027/06 |
| [0036/03](/specs/FEAT-0036-remediation-impacts/issues/03-remediation-ranking-screens.md) | 畫面：修法的排行、修法的頁面多一塊、資產上先做哪一個修法 | 前端 | MVP-7 | 0030/04；0035/05 |
| [0037/03](/specs/FEAT-0037-zone-moves/issues/03-impact-of-controls-and-matrix.md) | 影響裡 `compliance` 和 `connectivity` 的那幾行 | 後端 | MVP-5 | 0011/05、06；0013/02；0018/02；0019/02；0037/02 |
| [0037/05](/specs/FEAT-0037-zone-moves/issues/05-confirming-a-move.md) | 確認：上層真的換了，和 `core` 自己跟上的事 | 後端 | MVP-2 | 0003/01、02；0005/01；0026/03；0037/01、02 |
| [0040/02](/specs/FEAT-0040-firewall-rule-checks/issues/02-compare-and-trial.md) | 比對，和試一條檢查 | 後端 | MVP-5 | 0019/01、02、03；0040/01 |
| [0041/04](/specs/FEAT-0041-tag-conditions/issues/04-screens.md) | 規則的表單和清單上的標籤 | 前端 | MVP-7 | 0009/01；0025/06；0026/07 |

## 第 15 輪（8 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0015/04](/specs/FEAT-0015-compliance-rate/issues/04-frameworks.md) | 依框架和條文的合規率 | 後端 | MVP-4 | 0012/01、02；0015/02、03 |
| [0016/04](/specs/FEAT-0016-tasks-from-findings/issues/04-join-and-auto-open.md) | 新的發現自己加進去、自動開；分組規則 | 後端 | MVP-4 | 0016/03 |
| [0017/05](/specs/FEAT-0017-control-imports/issues/05-control-definitions.md) | 讀出整個規則庫 | 後端 | MVP-4 | 0011/01；0013/03；0017/01*、04* |
| [0020/04](/specs/FEAT-0020-matrix-violations/issues/04-findings-and-enforcement.md) | 發現、只觀察和算數 | 後端 | MVP-5 | 0005/02；0016/03*；0018/03；0020/03 |
| [0022/02](/specs/FEAT-0022-exceptions/issues/02-drafts-and-what-can-be-named.md) | 草稿、範圍，和申請的人說得出什麼 | 後端 | MVP-6 | 0005/02；0007/06；0016/03；0022/01 |
| [0025/07](/specs/FEAT-0025-mute-rules/issues/07-lists-marks-and-widget.md) | 三張清單的「顯示被降噪的」、標記、小工具 | 前端 | MVP-6 | 0024/06、07；0025/06 |
| [0026/05](/specs/FEAT-0026-asset-tags-and-criticality/issues/05-source-tags-merges-and-views.md) | 來源的標籤、合併和拆開、給別的模組的 | 後端 | MVP-3 | 0007/01、06；0008/02、03；0026/03、04 |
| [0027/05](/specs/FEAT-0027-scan-results/issues/05-lists-following-assets-and-views.md) | 清單和明細、跟著資產、給別的模組的 | 後端 | MVP-7 | 0007/06；0016/01、03；0027/03、04 |

## 第 16 輪（11 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0015/05](/specs/FEAT-0015-compliance-rate/issues/05-counts-widgets-snapshots.md) | 評估結果的筆數、小工具的數字、每天的快照 | 後端 | MVP-4 | 0006/01；0010/03、06；0015/01、02、04 |
| [0016/05](/specs/FEAT-0016-tasks-from-findings/issues/05-task-follows-findings.md) | 任務跟著它的發現：解決、回報之後、離開 | 後端 | MVP-4 | 0009/04、05、06；0010/06*；0016/04 |
| [0020/05](/specs/FEAT-0020-matrix-violations/issues/05-when-to-compare.md) | 什麼時候比、比對的紀錄 | 後端 | MVP-5 | 0019/04；0020/03、04 |
| [0020/06](/specs/FEAT-0020-matrix-violations/issues/06-read.md) | 讀：設備的比對、規則的結果、違規、矩陣上每一格幾筆 | 後端 | MVP-5 | 0020/03、04 |
| [0022/03](/specs/FEAT-0022-exceptions/issues/03-preview-and-coverage.md) | 試算：蓋住什麼、要誰核准、到哪一天 | 後端 | MVP-6 | 0020/03；0022/01、02 |
| [0025/01](/specs/FEAT-0025-mute-rules/issues/01-rules-and-their-limits.md) | 降噪規則和四條限制 | 後端 | MVP-6 | 0004/01；0022/01、02 |
| [0028/03](/specs/FEAT-0028-weakness-intel/issues/03-reading-intel.md) | 讀：弱點的情資、發現上的三個值、依已知被利用篩、給別的模組的 | 後端 | MVP-7 | 0027/05；0028/02 |
| [0029/02](/specs/FEAT-0029-finding-scores/issues/02-severity-by-subject.md) | 依據的嚴重度：`core` 的那一段，和跟著它的兩個模組 | 後端 | MVP-7 | 0005/01、02；0016/01；0027/03、05 |
| [0034/01](/specs/FEAT-0034-scan-coverage-and-staleness/issues/01-asset-scan-records.md) | 一台資產被掃到的紀錄 | 後端 | MVP-7 | 0006/01；0007/06；0027/02、03、05 |
| [0039/01](/specs/FEAT-0039-findings-by-asset-criticality/issues/01-findings-carry-asset-criticality.md) | 發現帶著資產的關鍵度 | 後端 | MVP-7 | 0026/03、04、05；0027/03、05 |
| [0041/01](/specs/FEAT-0041-tag-conditions/issues/01-assignment-rule-conditions.md) | 指派規則的條件多標籤和發現的種類 | 後端 | MVP-3 | 0009/01、02、05；0026/01、05 |

## 第 17 輪（10 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0021/01](/specs/FEAT-0021-matrix-gaps-and-trial/issues/01-uncovered-flows.md) | 沒有政策管的流量 | 後端 | MVP-5 | 0020/03、06 |
| [0021/02](/specs/FEAT-0021-matrix-gaps-and-trial/issues/02-trial-compute.md) | 試算：怎麼算 | 後端 | MVP-5 | 0018/03；0020/03、05 |
| [0021/04](/specs/FEAT-0021-matrix-gaps-and-trial/issues/04-counts-and-widgets.md) | 筆數操作和小工具 | 後端 | MVP-5 | 0010/03、06；0020/06 |
| [0022/04](/specs/FEAT-0022-exceptions/issues/04-submit-and-approve.md) | 送出和簽核 | 後端 | MVP-6 | 0022/03 |
| [0025/02](/specs/FEAT-0025-mute-rules/issues/02-preview-and-condition.md) | 預覽，和一筆發現符不符合 | 後端 | MVP-6 | 0005/02；0007/06；0025/01 |
| [0029/03](/specs/FEAT-0029-finding-scores/issues/03-weakness-scores-and-recalculation.md) | 弱點的分數、什麼時候算、重算的紀錄 | 後端 | MVP-7 | 0003/01；0028/02、03；0029/01、02 |
| [0034/02](/specs/FEAT-0034-scan-coverage-and-staleness/issues/02-coverage-numbers.md) | 涵蓋的數字 | 後端 | MVP-7 | 0006/01；0010/01；0015/02；0026/05；0034/01 |
| [0034/03](/specs/FEAT-0034-scan-coverage-and-staleness/issues/03-asset-coverage-list.md) | 資產的清單：哪幾台沒被掃到 | 後端 | MVP-7 | 0003/04；0007/06；0026/05；0034/01 |
| [0041/02](/specs/FEAT-0041-tag-conditions/issues/02-findings-pick-groups.md) | 替發現挑群組時看標籤和種類 | 後端 | MVP-4 | 0016/03、04；0041/01 |
| [0043/04](/specs/FEAT-0043-milestone-walks/issues/04-mvp-4-walk.md) | MVP-4 的走查：黃金規則評估 | 後端、前端 | MVP-4 | 0011/01、02、03*、04*、05、06、07*；0012/01、02、03*、04*；0013/01、02、03、04、05*、06*；0015/01、02、03、04、06*、07*、08*；0016/01、02、03、05、06*、07*；0043/03 |

## 第 18 輪（6 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0021/03](/specs/FEAT-0021-matrix-gaps-and-trial/issues/03-trial-read.md) | 試算：讀 | 後端 | MVP-5 | 0021/02 |
| [0022/05](/specs/FEAT-0022-exceptions/issues/05-taking-effect.md) | 生效：蓋住哪些發現、寫回處置、之後才符合的 | 後端 | MVP-6 | 0005/02；0022/04 |
| [0024/05](/specs/FEAT-0024-after-exceptions/issues/05-violations-and-pending-view.md) | 違規上的例外；給任務讀的「申請中」 | 後端 | MVP-6 | 0020/03、04；0022/02、04 |
| [0029/04](/specs/FEAT-0029-finding-scores/issues/04-reading-scores.md) | 讀：分數的解釋、一批分數、弱點的分數、公式、重算的紀錄 | 後端 | MVP-7 | 0003/04；0004/03；0029/03 |
| [0030/02](/specs/FEAT-0030-asset-scores/issues/02-asset-scores-and-following.md) | 資產的分數那張表、佇列、怎麼跟上 | 後端 | MVP-7 | 0007/03；0026/03、04、05；0029/02、03；0030/01 |
| [0043/05](/specs/FEAT-0043-milestone-walks/issues/05-mvp-5-walk.md) | MVP-5 的走查：區域矩陣與違規 | 後端、前端 | MVP-5 | 0018/01、02、03、04、05*、06*、07*；0019/01、02、03、04、05*；0020/01、02、03、04、05、06、07*、08*；0043/04 |

## 第 19 輪（6 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0022/06](/specs/FEAT-0022-exceptions/issues/06-read-and-records.md) | 清單、誰看得到、紀錄 | 後端 | MVP-6 | 0022/04、05 |
| [0023/01](/specs/FEAT-0023-exception-lifecycle/issues/01-expiry-and-what-ending-does.md) | 到期，和例外結束時做的事 | 後端 | MVP-6 | 0022/05 |
| [0024/01](/specs/FEAT-0024-after-exceptions/issues/01-excepted-findings-leave-tasks.md) | 有例外的發現離開任務 | 後端 | MVP-6 | 0016/01、02、03、04、05；0022/05 |
| [0024/03](/specs/FEAT-0024-after-exceptions/issues/03-results-carry-their-exception.md) | 評估結果記著它的例外 | 後端 | MVP-6 | 0013/04；0022/05 |
| [0025/03](/specs/FEAT-0025-mute-rules/issues/03-applying-and-disposition.md) | 套用：蓋住哪些發現、處置怎麼算 | 後端 | MVP-6 | 0022/05；0025/02 |
| [0030/03](/specs/FEAT-0030-asset-scores/issues/03-reading-asset-scores.md) | 讀：風險排行、筆數、一台資產的分數、一批分數、小工具的數字 | 後端 | MVP-7 | 0003/04；0010/06；0030/02 |

## 第 20 輪（9 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0023/02](/specs/FEAT-0023-exception-lifecycle/issues/02-revoke-close-and-resolved.md) | 撤銷、申請人自己結束、問題都修好了 | 後端 | MVP-6 | 0023/01 |
| [0023/03](/specs/FEAT-0023-exception-lifecycle/issues/03-renewal.md) | 續期 | 後端 | MVP-6 | 0022/02、03、04、05；0023/01 |
| [0024/02](/specs/FEAT-0024-after-exceptions/issues/02-return-after-exception-and-pending.md) | 例外結束之後發現回來；申請中 | 後端 | MVP-6 | 0022/02；0024/01 |
| [0024/04](/specs/FEAT-0024-after-exceptions/issues/04-rate-with-exceptions.md) | 計入例外的合規率 | 後端 | MVP-6 | 0015/01、02、03、04、05；0024/03 |
| [0025/04](/specs/FEAT-0025-mute-rules/issues/04-expiry-renewal.md) | 到期和續期 | 後端 | MVP-6 | 0023/01；0025/03 |
| [0031/01](/specs/FEAT-0031-exceptions-in-scores/issues/01-exceptions-for-weaknesses.md) | 對弱點的例外 | 後端 | MVP-7 | 0022/01、02、03、04、05、06；0027/03、05 |
| [0033/01](/specs/FEAT-0033-weakness-ranking-and-counts/issues/01-disposition-and-list-filters.md) | 發現的處置和清單的兩個條件 | 後端 | MVP-7 | 0022/05；0025/03；0027/03、05 |
| [0037/04](/specs/FEAT-0037-zone-moves/issues/04-impact-of-exceptions-and-tasks.md) | 影響裡 `exception` 和 `workflow` 的那幾行 | 後端 | MVP-6 | 0009/01、03；0022/01、03、05；0025/03；0037/02 |
| [0037/06](/specs/FEAT-0037-zone-moves/issues/06-after-a-move.md) | 確認之後：重評、重比、把那裡的發現重看一遍 | 後端 | MVP-6 | 0014/01；0020/05；0022/05；0025/03；0037/05 |

## 第 21 輪（7 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0023/04](/specs/FEAT-0023-exception-lifecycle/issues/04-expiring-soon-and-list.md) | 快到期，和清單多的條件 | 後端 | MVP-6 | 0023/01、03* |
| [0025/05](/specs/FEAT-0025-mute-rules/issues/05-muted-findings-elsewhere.md) | 被降噪的發現在任務、評估結果、違規那一邊 | 後端 | MVP-6 | 0024/01、02、03、04、05；0025/03 |
| [0031/02](/specs/FEAT-0031-exceptions-in-scores/issues/02-effects-on-the-finding.md) | 例外對分數的效果寫在發現上 | 後端 | MVP-7 | 0022/05；0023/01、02；0025/03；0031/01 |
| [0031/05](/specs/FEAT-0031-exceptions-in-scores/issues/05-mute-rules-and-known-exploited.md) | 降噪：弱點當條件、已知被利用的不能降噪 | 後端 | MVP-7 | 0025/01、02、03、04；0028/02、03；0029/02 |
| [0033/02](/specs/FEAT-0033-weakness-ranking-and-counts/issues/02-kept-counts-and-finding-counts.md) | 存起來的數字和弱點發現的筆數 | 後端 | MVP-7 | 0006/01；0010/01；0027/05；0028/03；0033/01 |
| [0037/08](/specs/FEAT-0037-zone-moves/issues/08-zone-moves-end-to-end.md) | 整個例子：從看影響到搬回去，四個模組一起 | 後端 | MVP-6 | 0037/01、02、03、04、05、06 |
| [0043/06](/specs/FEAT-0043-milestone-walks/issues/06-mvp-6-walk.md) | MVP-6 的走查：例外 | 後端、前端 | MVP-6 | 0022/01、02、03、04、05、06、07*、08*、09*；0023/01、03、06*、07*；0024/01、02、03、04、05、06*、07*；0043/05 |

## 第 22 輪（9 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0023/05](/specs/FEAT-0023-exception-lifecycle/issues/05-counts-and-snapshots.md) | 有幾張例外：筆數、快照、總覽的預設 | 後端 | MVP-6 | 0010/03、06；0023/04 |
| [0031/03](/specs/FEAT-0031-exceptions-in-scores/issues/03-scores-with-exceptions.md) | 分數照例外算 | 後端 | MVP-7 | 0029/01；0030/01、02；0031/02 |
| [0033/03](/specs/FEAT-0033-weakness-ranking-and-counts/issues/03-weakness-ranking.md) | 弱點的排行 | 後端 | MVP-7 | 0028/03；0029/01、03；0033/02 |
| [0034/04](/specs/FEAT-0034-scan-coverage-and-staleness/issues/04-staleness-and-the-daily-lapse.md) | 太久沒確認的發現和每天那一趟 | 後端 | MVP-7 | 0003/01；0005/02；0027/03、04、05；0033/01、02 |
| [0035/03](/specs/FEAT-0035-remediations/issues/03-reading-remediations.md) | 讀修法：一個修法、清單的欄位和條件、修法的說明 | 後端 | MVP-7 | 0016/03；0027/05；0033/01、02；0035/02 |
| [0039/02](/specs/FEAT-0039-findings-by-asset-criticality/issues/02-filter-sort-and-count.md) | 依資產的關鍵度篩、排、數 | 後端 | MVP-7 | 0027/05；0033/02；0039/01 |
| [0040/03](/specs/FEAT-0040-firewall-rule-checks/issues/03-evaluation-results-findings.md) | 評估、結果和發現 | 後端 | MVP-6 | 0013/04；0014/01、02、03；0015/01*；0019/02；0022/05*；0024/03*、04*；0025/05*；0040/02 |
| [0041/03](/specs/FEAT-0041-tag-conditions/issues/03-mute-rules-follow-tags.md) | 降噪規則的條件多標籤，蓋住的發現跟著標籤走 | 後端 | MVP-7 | 0025/01、02、03；0026/01、03、05；0031/05 |
| [0042/01](/specs/FEAT-0042-tracked-finding-counts/issues/01-kept-counts.md) | 存的數字：記增減、交易結束時寫、每天比一次 | 後端 | MVP-6 | 0016/01、03、05；0024/01；0025/05 |

## 第 23 輪（7 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0031/04](/specs/FEAT-0031-exceptions-in-scores/issues/04-reading-what-counts.md) | 讀：一筆發現算幾分、資產的解釋 | 後端 | MVP-7 | 0029/04；0030/03；0031/03 |
| [0032/01](/specs/FEAT-0032-formula-changes/issues/01-drafts-and-content-checks.md) | 一份修改的草稿和內容的檢查 | 後端 | MVP-7 | 0003/01；0004/03；0029/01、04；0031/03 |
| [0033/04](/specs/FEAT-0033-weakness-ranking-and-counts/issues/04-ranking-counts-widgets-and-snapshots.md) | 排行的筆數、小工具、快照和預設 | 後端 | MVP-7 | 0010/03、06；0030/03；0033/02、03 |
| [0035/04](/specs/FEAT-0035-remediations/issues/04-tasks-grouped-by-a-fix.md) | 任務照修法分組 | 後端 | MVP-7 | 0016/01、02、03、04、05；0035/01、03 |
| [0036/01](/specs/FEAT-0036-remediation-impacts/issues/01-fix-impact-rows.md) | 一個修法在一台資產上降幾分：引擎的函數和存的那張表 | 後端 | MVP-7 | 0030/01、02；0031/03；0035/01 |
| [0040/04](/specs/FEAT-0040-firewall-rule-checks/issues/04-rules-that-count.md) | 不符合的是哪幾條 | 後端 | MVP-6 | 0022/05*；0024/03*；0025/05*；0040/03 |
| [0042/02](/specs/FEAT-0042-tracked-finding-counts/issues/02-counts-read-kept.md) | 筆數操作和每天的快照讀存的數字 | 後端 | MVP-6 | 0010/01、06；0016/02；0025/05；0042/01 |

## 第 24 輪（4 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0031/07](/specs/FEAT-0031-exceptions-in-scores/issues/07-one-zone-end-to-end.md) | 一個區域走一圈（MVP-7 的出場條件 ⑤） | 後端 | MVP-7 | 0006/01、02、03、04；0007/01、02、03、04、05、06；0013/01、02、03、04；0015/01、02、03、04、05；0016/01、02、03、04、05；0022/01、02、03、04、05、06；0023/01、02、03、04、05；0024/01、02、03、04、05；0026/01、02、03、04、05；0027/01、02、03、04、05；0028/01、02、03；0029/01、02、03、04；0030/01、02、03；0031/01、02、03、04、05 |
| [0032/03](/specs/FEAT-0032-formula-changes/issues/03-trial-weaknesses-and-assets.md) | 試算：一次試算、弱點、資產 | 後端 | MVP-7 | 0029/01、03；0030/01、02；0031/03；0032/01 |
| [0034/05](/specs/FEAT-0034-scan-coverage-and-staleness/issues/05-widgets-snapshots-and-defaults.md) | 小工具、快照和預設 | 後端 | MVP-7 | 0010/03、06；0015/05；0033/04；0034/02、04 |
| [0036/02](/specs/FEAT-0036-remediation-impacts/issues/02-reading-remediation-impacts.md) | 讀：修法的排行、一個修法降多少、資產上先做哪一個修法 | 後端 | MVP-7 | 0030/03；0035/03；0036/01 |

## 第 25 輪（2 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0032/02](/specs/FEAT-0032-formula-changes/issues/02-submit-approve-reject.md) | 送出、收回、核准、退回 | 後端 | MVP-7 | 0032/01、03* |
| [0032/04](/specs/FEAT-0032-formula-changes/issues/04-trial-findings-tasks-mutes.md) | 試算：發現、任務、降噪 | 後端 | MVP-7 | 0016/01、04、05；0025/02、03；0029/02；0031/05；0032/03 |

## 第 26 輪（1 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0032/05](/specs/FEAT-0032-formula-changes/issues/05-recalculation-after-approval.md) | 核准之後的重算 | 後端 | MVP-7 | 0029/02、03、04；0030/02、03；0032/02、03*、04* |

## 第 27 輪（1 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0032/07](/specs/FEAT-0032-formula-changes/issues/07-one-change-end-to-end.md) | 一份修改從頭走到尾 | 後端 | MVP-7 | 0031/07；0032/01、02、03、04、05 |

## 第 28 輪（1 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0033/06](/specs/FEAT-0033-weakness-ranking-and-counts/issues/06-ranking-and-counts-end-to-end.md) | 排行和筆數從頭走到尾 | 後端 | MVP-7 | 0032/07；0033/01、02、03、04 |

## 第 29 輪（1 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0034/07](/specs/FEAT-0034-scan-coverage-and-staleness/issues/07-coverage-and-lapse-end-to-end.md) | 涵蓋和太久沒確認從頭走到尾 | 後端 | MVP-7 | 0026/01、02、03、04、05；0033/06；0034/01、02、03、04、05 |

## 第 30 輪（1 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0035/06](/specs/FEAT-0035-remediations/issues/06-remediations-end-to-end.md) | 修法和照修法分的任務從頭走到尾 | 後端 | MVP-7 | 0032/07；0034/07；0035/01、02、03、04 |

## 第 31 輪（1 張）

| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |
|---|---|---|---|---|
| [0036/04](/specs/FEAT-0036-remediation-impacts/issues/04-remediation-impacts-end-to-end.md) | 修法的排行從頭走到尾 | 後端 | MVP-7 | 0034/07；0035/06；0036/01、02 |
