# 模組與相依

22 個模組各負責什麼、彼此誰需要誰。路線圖（`product/roadmap.md`）用這張表檢查順序；`README.md` 只列契約的 tag 可以用的 11 個。

- **讀者。** 排路線圖的人、寫元件頁的人、要判斷一個新功能該放哪個模組的人。
- **資料範圍。** 模組名稱是 2026-11-16 定案的 22 個。「需要」那一欄除了標「已定」的一項，都是功能拆解時整理的資料流向，不是定案的相依：每一條在對應的元件頁或規格確認之後，才寫進後端的 `package-info.java`。
- **每個模組都用得到 `core`**（區域、資產、稽核、共用的型別），後端的 pom 已經宣告。表裡照來源抄，沒寫 `core` 的不代表用不到。

## 模組

「功能領域」是功能編號的前綴，見 `product/features.md`。「現況」寫「有骨架」的，後端已經有這個模組的資料夾和 schema，契約的 tag 也可以用；「契約先用」的，契約已經用了它的 tag，後端的骨架還沒建，由備註寫的那份規格去建；「只定名」的要用到才建。

| 模組 | 負責 | 功能領域 | 現況 | 需要 | 備註 |
|---|---|---|---|---|---|
| `core` | 資產與身分解析、負責人、區域、權限與稽核、資料來源與匯入、連接器框架 | AST、PLT | 有骨架 | | 資產關係圖（AST-07）在 `graph`，自動化規則（PLT-04）在 `workflow` |
| `vuln` | 發現的匯入與正規化、弱點情資 | EXP | 有骨架 | core | |
| `ctem` | 有毒組合與曝險訊號、外部攻擊面、曝險驗證 | EXP | 有骨架 | vuln、core | P2 起才有功能 |
| `graph` | 資產關係圖、攻擊路徑、阻塞點（read model） | AST、EXP | 有骨架 | vuln、core | P2 起才有功能 |
| `scoring` | 風險評分：發現、資產、群組三層 | SCR | 有骨架 | ctem（已定）、vuln、core、exception | 計算放在 `smc-scoring-engine`；例外的效果由 `exception` 提供：FEAT-0031 的草稿讓它跟著處置寫在 `core` 的發現上，`scoring` 讀 `core.pub_finding`，不直接讀 `exception`。FEAT-0032 的草稿：公式的試算要問任務和降噪那兩邊會跟著動多少，經過 `core` 公開的介面（暫名 `SeverityTrialSource`），`workflow` 和 `exception` 各自實作；`scoring` 不依賴 `workflow`。FEAT-0033 的草稿：弱點的排行由 `scoring` 提供，發現的筆數讀 `vuln` 開放的 view（已經有的 `vuln.pub_finding_detail`，加上兩個新的：每個區域存起來的筆數；每個弱點全部區域的總數，只在讀的人的範圍涵蓋每一筆還在的發現時才回得出列）；`vuln` 不讀 `scoring` |
| `compliance` | 控制項、框架對應、黃金規則的評估 | GRC | 有骨架 | core | |
| `connectivity` | 區域矩陣、設備規則的比對與分析 | NET | 有骨架 | core、compliance | |
| `exception` | 資安例外：申請、簽核、到期 | EXC | 有骨架 | vuln、compliance、connectivity | FEAT-0022 的草稿用到的是 `core` 和 `connectivity`（一對區域的例外要讀違規的位置）。FEAT-0031 的草稿起用到 `vuln`：讀 `vuln.pub_weakness`（弱點是不是已知被利用）、訂 `smc.vuln.weakness-intel-changed`。`compliance` 不能反過來讀 `exception`：例外的效果寫在 `core` 的發現上 |
| `workflow` | 任務、指派、期限、工單整合、自動化規則 | REM、PLT | 有骨架 | vuln、compliance、exception | |
| `report` | 儀表板、趨勢、合規報表 | RPT | 契約先用 | 全部 | 只讀，讀快照與事件。骨架由 FEAT-0010〈平台要先做的事〉建 |
| `notification` | 期限政策、通知規則、寄送 | NTF | 只定名 | core、workflow、exception | 2026-11-16 從 `workflow` 分出來 |
| `governance` | 風險登錄冊、政策文件、適用性聲明、管理審查 | GOV | 只定名 | compliance、exception、audit、core | |
| `audit` | 稽核發現追蹤：登錄、矯正措施、結案 | AUD | 只定名 | compliance、workflow | 平台的稽核紀錄在 `core`，是另一件事 |
| `awareness` | 社交工程演練、教育訓練、政策簽署、宣導 | AWR | 只定名 | core | 演練和課程的引擎自建 |
| `intel` | 情資來源、公告與資產比對、生命週期（EoL） | EWL | 只定名 | core、vuln、exception | 2026-11-16 決定不放在 `vuln` |
| `identity` | 身分與帳號清冊、再認證 | IAM | 只定名 | core、exception | |
| `vendor` | 供應商分級、問卷、廠商存取 | TPR | 只定名 | core、connectivity、exception | 問卷引擎自建 |
| `incident` | 事件紀錄與事後改善 | | 只定名 | | 功能還沒拆，相依還沒分析 |
| `datainventory` | 資料盤點與分級 | | 只定名 | | 功能還沒拆，相依還沒分析 |
| `continuity` | 營運持續 | | 只定名 | | 功能還沒拆，相依還沒分析 |
| `appsec` | 應用程式安全 | | 只定名 | | 功能還沒拆，相依還沒分析 |
| `search` | 跨模組搜尋（read model） | | 有骨架 | | 由各模組的事件更新，不讀別人的資料表；沒有對應的功能編號 |

## 這張表怎麼用

- 「需要」的方向是「左邊這一列要用到右邊寫的模組」。一個模組排在它需要的模組之後做。
- 表裡不能有繞一圈回到自己的相依；`scripts/check.sh` 會擋。
- 部署單位另有限制：`portal-api` 不能含 `ctem`、`connectivity`、`graph` 和任何 `*-engine`（smc-backend 的 enforcer 會擋）。
- 新增或改名模組先寫 ADR。契約要用到新模組的 tag 時，把它加進 `README.md` 的表和 `.spectral.yaml`。

## 來源

- 模組名稱與功能領域的歸屬：2026-11-16 定案的模組命名和功能對照表。
- 「需要」：Benchmark 文件〈模組對應〉的依賴欄，2026-11-22 抄錄。`scoring` 需要 `ctem` 是唯一寫進建置的相依。
