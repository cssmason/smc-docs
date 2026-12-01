# 種類代碼

一種實體在每個地方用同一個代碼：稽核紀錄的對象、讀取紀錄的對象、事件的實體、搜尋的類型、發現的依據。寫錯一個字就對不起來，所以只有這一份清單；`scripts/check.sh` 核對契約和事件用到的代碼都在裡面。這是 MODEL-Q13 的建議，跟著 FEAT-0005 的草稿進來，還沒核定。

- 代碼是小寫英文，單字之間用連字號，用單數，例如 `zone-segment`。加了就不改。
- 新增一種實體時，在它的規格的 PR 裡加一列。
- 有自己頁面的實體，在「頁面」那一欄寫網址的樣子；前端共用的連結元件照它把種類和識別碼變成連結。沒有寫的種類只顯示文字。

| 代碼 | 是什麼 | 模組 | 頁面 | 從哪份規格開始 |
|---|---|---|---|---|
| `zone` | 區域 | `core` | | FEAT-0002（草稿） |
| `zone-segment` | 區域的網段 | `core` | | FEAT-0002（草稿） |
| `address-space` | 位址空間 | `core` | | FEAT-0002（草稿） |
| `zone-scope-grant` | 資料範圍的指派 | `core` | | FEAT-0002（草稿） |
| `zone-segment-import` | 一次網段的匯入：一批新增、換區域、改備註、移除，一起生效或都不生效。只出現在稽核紀錄裡，沒有自己的表 | `core` | | FEAT-0038（草稿） |
| `zone-move` | 區域的搬移：把一個區域連同底下的區域換到另一個上層，第二個人確認才生效 | `core` | `/settings/zones/moves/{id}` | FEAT-0037（草稿） |
| `audit-trail` | 整條稽核紀錄，驗證的對象 | `core` | | FEAT-0003（草稿） |
| `audit-event` | 一筆稽核紀錄 | `core` | | FEAT-0003（草稿） |
| `read-event` | 一筆讀取紀錄 | `core` | | FEAT-0003（草稿） |
| `user-account` | 使用者 | `core` | | FEAT-0004（草稿） |
| `user-session` | 登入中的 session | `core` | | FEAT-0004（草稿） |
| `role-binding` | 角色的對應 | `core` | | FEAT-0004（草稿） |
| `finding` | 發現 | `core` | 等產生它的元件的規格 | FEAT-0005（草稿） |
| `event-subscriber` | 事件的訂閱者 | `core` | | FEAT-0005（草稿） |
| `data-source` | 資料來源 | `core` | | FEAT-0006（草稿） |
| `ingest-run` | 匯入批次 | `core` | | FEAT-0006（草稿） |
| `asset` | 資產 | `core` | `/assets/{id}` | FEAT-0007（草稿） |
| `asset-classification-rule` | 把來源的寫法轉成類型或作業系統家族的規則 | `core` | | FEAT-0007（草稿） |
| `asset-merge-candidate` | 可能是同一台的一對資產 | `core` | | FEAT-0008（草稿） |
| `asset-tag` | 資產的標籤（清單上的一個詞） | `core` | | FEAT-0026（草稿） |
| `asset-rule` | 替資產貼標籤或定關鍵度的規則 | `core` | | FEAT-0026（草稿） |
| `task` | 任務 | `workflow` | `/tasks/{id}` | FEAT-0009（草稿） |
| `assignee-group` | 可以被指派任務的群組 | `workflow` | | FEAT-0009（草稿） |
| `assignment-rule` | 指派規則 | `workflow` | | FEAT-0009（草稿） |
| `due-policy` | 期限政策的一列 | `workflow` | | FEAT-0009（草稿） |
| `grouping-rule` | 分組規則：一種發現怎麼變成任務，從哪個嚴重度起自動開、一張任務最多幾筆 | `workflow` | | FEAT-0016（草稿） |
| `dashboard-default` | 一個角色預設的總覽版面 | `report` | | FEAT-0010（草稿） |
| `metric-snapshot` | 某一天存下來的一個數字，每個區域各一筆 | `report` | | FEAT-0010（草稿） |
| `control` | 控制項：規則庫裡的一條 | `compliance` | `/controls/{id}` | FEAT-0011（草稿） |
| `control-change` | 對一個控制項的一次變更：改內容、改區域規則或退役，核准才生效 | `compliance` | `/control-changes/{id}` | FEAT-0011（草稿） |
| `control-change-set` | 變更批次：好幾條控制項的變更合成一批，一起送出、一起核准或退回 | `compliance` | `/control-change-sets/{id}` | FEAT-0017（草稿） |
| `zone-matrix` | 區域矩陣：只有一張 | `connectivity` | `/zone-matrix` | FEAT-0018（草稿） |
| `zone-matrix-cell` | 矩陣的一格：一個來源到一個目的允許什麼 | `connectivity` | | FEAT-0018（草稿） |
| `zone-matrix-change` | 對區域矩陣的一次變更：改幾格，核准才生效 | `connectivity` | `/zone-matrix/changes/{id}` | FEAT-0018（草稿） |
| `device-zone-map` | 設備的區域對照：一台設備自己的區域各是 SMC 的哪些區域。識別碼是資產的 | `connectivity` | `/zone-matrix/devices/{id}` | FEAT-0020（草稿） |
| `device-comparison` | 一台設備的規則和區域矩陣比對的結果。識別碼是資產的 | `connectivity` | `/zone-matrix/devices/{id}` | FEAT-0020（草稿） |
| `matrix-violation` | 違規：一條設備規則放行的超出矩陣的一格 | `connectivity` | `/zone-matrix/violations/{id}` | FEAT-0020（草稿） |
| `matrix-comparison-run` | 一次比對：為什麼比、比了幾台、多了和拿掉幾筆違規 | `connectivity` | | FEAT-0020（草稿） |
| `zone-rule` | 區域規則：一個區域自己對一個控制項訂的事，綁不綁、參數的值 | `compliance` | | FEAT-0011（草稿） |
| `framework` | 框架：一套成組的要求，外部標準或內部政策 | `compliance` | `/frameworks/{id}` | FEAT-0012（草稿） |
| `framework-requirement` | 條文：框架裡的一條 | `compliance` | | FEAT-0012（草稿） |
| `config-platform` | 平台：一種設定檔的寫法，怎麼分區塊、哪些字後面是密碼 | `compliance` | | FEAT-0013（草稿） |
| `config-snapshot` | 設定快照：一台設備目前拿來評估的那一份設定，遮過密碼之後的 | `compliance` | | FEAT-0013（草稿） |
| `evaluation-result` | 評估結果：一台設備對一條控制項，合格、不合格或評估不了 | `compliance` | | FEAT-0013（草稿） |
| `evaluation-run` | 一次評估：為什麼跑、評了幾台、幾個不合格 | `compliance` | | FEAT-0013（草稿） |
| `device-rule-set` | 規則集：一個資料來源給的一台設備的防火牆規則 | `compliance` | `/compliance/device-rules/{id}` | FEAT-0019（草稿） |
| `device-rule` | 設備規則：防火牆上的一條規則，來源、目的、服務、動作 | `compliance` | | FEAT-0019（草稿） |
| `exception-request` | 例外：一張申請，從草稿、簽核到生效和結束都是同一筆 | `exception` | `/exceptions/{id}` | FEAT-0022（草稿） |
| `exception-policy` | 例外的政策：一個區域、一級嚴重度的例外最長幾天、要誰核准 | `exception` | | FEAT-0022（草稿） |
| `mute-rule` | 降噪規則：一個區域裡符合條件的發現先收起來，有理由和到期日，不用簽核，不改任何數字 | `exception` | `/exceptions/mute-rules/{id}` | FEAT-0025（草稿） |
| `weakness` | 弱點：一個問題本身，例如一個公開編號的漏洞 | `vuln` | `/vulnerabilities/weaknesses/{id}` | FEAT-0027（草稿） |
| `scan-host` | 掃描器報的一台主機（對不到資產的那些會被列出來） | `vuln` | | FEAT-0027（草稿） |
| `remediation` | 修法：把發現修好要做的那一件事，例如升級一個套件、裝一個修補。一個修法解決很多筆發現 | `vuln` | `/vulnerabilities/remediations/{id}` | FEAT-0035（草稿） |
| `finding-lapse-run` | 每天找一次太久沒有再確認的弱點發現的那一趟：找到幾筆、結束了幾筆、是不是被擋下 | `vuln` | | FEAT-0034（草稿） |
| `scoring-run` | 一次重算：為什麼算、算了幾個弱點、幾筆發現換了嚴重度 | `scoring` | | FEAT-0029（草稿） |
| `scoring-formula` | 公式的一版：每個因子占幾分、門檻、係數 | `scoring` | `/scoring/formula` | FEAT-0032（草稿） |
| `scoring-formula-change` | 對公式的一次修改：改幾個數字，核准才生效 | `scoring` | `/scoring/formula/changes/{id}` | FEAT-0032（草稿） |

`exception-request`（例外）原本是先保留的代碼，FEAT-0022 的草稿把它加進表裡。它和資產、發現、任務、控制項是 MODEL-C04 說的有自己頁面的五種實體。
