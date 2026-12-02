# FEAT-0018 區域矩陣：每一對區域之間允許什麼（MVP-5 的第一份）

**草稿，還不能實作（2026-11-30）。** 這份規格從元件頁 `domains/connectivity/zone-matrix.md` 寫出來。元件頁有九題擋住規格，還沒有人決定；這裡先照每一題的建議寫，下面〈先假設的答案〉列出假設了什麼、決定不同時要改哪裡。題目定了、改完之後才合併；在那之前票的狀態是 `draft`，不要 `/implement`。

元件頁分成兩半，這是前一半：矩陣本身。

| | 這一份 | 第二份（還沒寫） |
|---|---|---|
| 元件頁的編號 | MATRIX-C01 到 C05、C07 | MATRIX-C06、C08 到 C14 |
| 功能 | NET-01 | NET-02 |
| 內容 | 矩陣的畫面；改一格；範本；CSV 匯入和匯出；變更要別人核准、每一版都留著；格子可以訂在區域樹的任何一層，下層只能更嚴 | 設備的規則對到區域；超出矩陣的列成違規；每一格幾筆違規；判斷不了的；沒有政策管的流量；登記成發現；試算 |
| 擋住它的 | 元件頁的題目；區域樹（FEAT-0002）、稽核（FEAT-0003）、角色（FEAT-0004） | 這一份；設備的規則從哪裡來（MATRIX-Q08）、怎麼收成共同的寫法（EVAL-Q09） |

這一份做完，MVP-5 的第一個出場條件驗得到：矩陣可以從範本或 CSV 建立（票 07 的 AC-0018-67、AC-0018-70）。它做完的時候矩陣還沒有拿去比任何設備：那是第二份。

這是 `connectivity` 模組的第一份規格。這一份疊在 smc-docs #65 上面。

## 先假設的答案

| 題目 | 這份草稿先假設 | 決定不同時要改哪裡 |
|---|---|---|
| MATRIX-Q01 沒訂的格子怎麼算 | 選項 1：沒訂就是沒訂。矩陣上有一個設定 `defaultPolicy`，一開始是 `undefined`；之後可以經過核准改成 `block` | `MatrixDefaultPolicy`；選 2 時拿掉這個設定，一律當成封鎖 |
| MATRIX-Q02 格子訂在區域樹的哪一層 | 選項 1：任何一層。這一份把「往上找最近一層」說死成：**上面每一格都算數，合起來取最嚴的**，下層的格子存的時候不能比上面合起來的寬（MATRIX-Q15） | 〈一對區域算數的是什麼〉；票 02 |
| MATRIX-Q03 「外面」和「同一區裡面」 | 選項 1：矩陣多一個「外面」，不是區域樹裡的區域。同一個區域到自己，沒有任何格子管到時是允許 | `MatrixEndpointKind`；選 2 時「外面」變成一個內建的區域，是 FEAT-0002 的事 |
| MATRIX-Q04 限制的格子，服務怎麼寫 | 選項 1：協定加埠號。格子裡存的是協定和埠號，不是名稱；名稱只是打字和顯示用的 | `NetworkServiceInput`；選 2 時要先有應用名稱的對照表 |
| MATRIX-Q10 矩陣誰看得到 | 選項 1：有 `connectivity:read` 的人看得到整張。這表示他看得到**每一個區域的名稱和代碼，包含自己資料範圍外的**；元件頁的建議沒有寫到這個後果 | 選 2 時每一個讀的操作都要照資料範圍濾，格子要有 row policy |
| MATRIX-Q11 範本給哪幾種 | 選項 1 的三種。內容是先填的（〈範本〉） | 範本是資料，改它不用改契約 |
| MATRIX-Q13 誰核准矩陣（新題目） | 選項 1：和規則同一個角色「規則核准人」；資安人員可以起草和送出 | `security/authorization.md`〈內建的角色〉 |
| MATRIX-Q14 網路團隊怎麼查矩陣（新題目） | 選項 1：先不給「任務處理人員」`connectivity:read`；要查矩陣的網路人員另外給「唯讀」的角色 | 選 2 時那個角色多一個權限 |
| MATRIX-Q15 上面有兩格、說的不一樣時怎麼算（新題目） | 選項 1：兩格都算數，取兩邊都放行的 | 〈一對區域算數的是什麼〉 |
| MATRIX-Q16 一次可以有幾份變更在等核准（新題目） | 選項 1：整張矩陣同時只有一份 | 選 2 時要定兩份互相影響的格子怎麼辦 |
| MATRIX-Q17 改矩陣的人要不要有那些區域的資料範圍（新題目） | 選項 1：不用。矩陣是全公司的政策，訂的人和核准的人看整張 | 選 2 時照 FEAT-0011 的區域規則：送的人和核准的人都要有動到的每個區域 |
| CONTROL-Q02、EVAL-Q09 矩陣和規則庫的關係 | 這一份的矩陣有自己的版本和核准，不經過 FEAT-0011 的變更。違規放哪裡是 FEAT-0020 定的：比對的結果和發現都在 `connectivity`，不是 `compliance` 的評估結果（MATRIX-Q23） | FEAT-0020 |
| CONTROL-Q17 上層後來改嚴了 | 同一個做法：下層原本的格子不改寫，標成「不再照原樣算數」；核准前列得出來 | `impact.overshadowed`、`isEffective` |
| CONTROL-Q18、Q20 草稿誰看得到、退回之後 | 同 FEAT-0011：草稿只有作者；退回就定了 | |
| AUDIT-Q03 哪些資料算敏感 | 元件頁寫矩陣是拓撲資料：讀格子、問一對區域、讀一份變更都記讀取 | 契約上標 `x-smc-read-audit` 的三個操作 |

MATRIX-Q05 到 Q09、Q12 是第二份的題目，這一份沒有用到。

### 和元件頁不一樣的地方

1. **核准記在「變更」上，矩陣不是一版一份整張的草稿。** 元件頁的 `zone_matrix` 一列是一版、帶著 `state`。這一份照 FEAT-0011：一次修改是一份變更，只帶它要改的格子；核准的時候矩陣多一版。這樣兩個人可以各自起草，核准的人看的是「改了哪幾格」。
2. **每一格的歷史放在同一張表**：一格從第幾版開始、到第幾版為止。任何一版的矩陣都查得出來，不用一版存一整份。
3. **沒有 `connectivity.service` 當外鍵。** 格子裡直接存協定和埠號；有名稱的服務是另外一張只用來對名稱的表。名稱被改了，政策不會跟著變。
4. **CSV 是畫面的事**，後端不收檔案也不給檔案（同 FEAT-0012、FEAT-0017）。
5. **試算（MATRIX-C06）不在這一份**：要有設備的規則才算得出「多幾筆、少幾筆違規」。這一份給的是不靠設備就算得出的那一半：這次修改會讓下面哪幾格不再照原樣算數。
6. **`device_zone_map`、`rule_span`、`violation` 三張表不在這一份**，是第二份的。

### 慣例沒寫到、草稿先這樣寫的

- **只有一份的資源。** 矩陣只有一張。路徑照 FEAT-0010 的 `dashboards/current`：`GET /api/v1/zone-matrices/current`。
- **CSV 的匯出。** `contracts/conventions.md` 的待定事項「批次操作與匯出」還沒定；這是第一個產生 CSV 的功能，由畫面產生。這一份先定兩件：以 `=`、`+`、`-`、`@`、Tab、換行開頭的欄位，前面加一個單引號（ASVS 1.2.10，威脅模型 T-11）；檔名由畫面決定，不從任何輸入來。定案時搬進慣例。FEAT-0038 的草稿（網段的 CSV）照這兩件寫。
- **問一批的查詢用 POST**（`lookupZoneMatrix`）：一次問最多 40 乘 40 對，放不進 query。照 FEAT-0013 的 `tryControlCheck`，說明開頭寫明不建立資源。
- **看得到資料範圍外區域的名稱**（MATRIX-Q10）：AUTHZ-13 說範圍外的資料和不存在的一樣。矩陣是例外，要寫進 `security/authorization.md`（這個 PR 加了一句）。

## Problem Statement

「從辦公區到機房可不可以開這個埠」這種問題，現在的答案在文件裡、在某幾個人的腦袋裡。每次有人要開防火牆規則都要問一次；問到的人不一樣，答案也可能不一樣。政策改了，沒有一個地方看得出前後差在哪裡、誰同意的。

SMC 之後要拿設備上實際的規則去比「政策允許什麼」。比之前，政策要先寫成比得了的樣子：哪一對區域之間，全部放行、只放行哪些服務，還是都不准。而且它要和區域樹一樣分層：公司訂「外面不能直接進內網」，各廠區在這底下只能訂得更嚴。

## Solution

- **一張矩陣。** 每一格是一個來源到一個目的：允許、限制（只放行列出的服務）或封鎖。來源和目的是區域樹上任何一層的區域，或「外面」。
- **上面的格子都算數。** 一格管它那一對，也管那一對底下的每一對區域。一對區域算數的，是管得到它的每一格合起來最嚴的結果；下層的格子存的時候不能比上面寬，要放寬請走例外。
- **改矩陣要別人核准。** 一次修改是一份變更：改幾格、寫為什麼，送出，另一個人核准或退回。核准的那一刻矩陣多一版；每一版都留著，查得到任何一版的任何一格。
- **查一對。** 給來源、目的，可以再給一個服務：現在的政策准不准、是哪幾格說的。網路團隊開規則之前查的就是這個。
- **從範本或 CSV 開始。** 範本講的是角色（對外的區域、內部），套用時指定哪些區域扮哪個角色，產生一份草稿；CSV 用區域的代碼。兩種都只是起草，一樣要送出和核准。

## User Stories

1. 身為訂政策的人，我想要看到一張矩陣，列是來源、欄是目的，每一格是允許、限制或封鎖，還沒訂的看得出來。（MATRIX-C01）
2. 身為訂政策的人，我想要矩陣照區域樹展開和收起來，因為區域有幾百個，一次只看得了一層。（MATRIX-C01、C07）
3. 身為訂政策的人，我想要改一格：選允許、限制或封鎖，限制的列出放行的服務，寫理由。（MATRIX-C02）
4. 身為訂政策的人，我想要在公司這一層訂一格，底下的區域自動跟著；個別區域可以在這底下訂得更嚴。（MATRIX-C07）
5. 身為資安主管，我想要下層的格子比上層寬的時候被擋下，並告訴他要放寬請走例外。（MATRIX-C07，`AGENTS.md` 底線 4）
6. 身為訂政策的人，我想要從一個範本開始，再照公司的情況改，這樣第一次打開不是一張空表。（MATRIX-C03）
7. 身為訂政策的人，我想要用 CSV 一次填很多格，也能把現在的矩陣匯出成 CSV。（MATRIX-C04）
8. 身為核准的人，我想要看到一份變更改了哪幾格、每一格改前改後是什麼、為什麼，以及它會讓底下哪幾格不再照原樣算數，然後核准或寫明原因退回。（MATRIX-C05）
9. 身為資安主管，我想要送出的人不能核准自己的變更，而且這件事不是靠畫面把按鈕藏起來。（MATRIX-C05）
10. 身為稽核人員，我想要看到矩陣的每一版：誰送的、誰核准的、什麼時候生效、改了哪幾格；也看得到某一版當時整張長什麼樣。（MATRIX-C05）
11. 身為網路團隊的人，我想要在開一條規則之前查：從這個區域到那個區域、這個服務，政策准不准，是哪一格說的。
12. 身為訂政策的人，我想要看到上面兩格說的不一樣時，底下那一對實際算數的是什麼、是哪幾格合出來的。
13. 身為訂政策的人，我想要知道哪些格子因為上層後來改嚴了而不再照原樣算數。
14. 身為稽核人員，我想要每一次起草、送出、核准、退回都有紀錄，讀過矩陣也有紀錄。

## Implementation Decisions

### 模組和契約

- 都在 `connectivity` 模組，契約的 tag 是 `connectivity`：這是它的第一批操作。這個 PR 加了十六個操作（共 178 個）。
- 新增三個權限：`connectivity:read`、`connectivity:write`、`connectivity:approve`，都在原本的四種動作裡。哪個角色拿到哪個，已經加進 `security/authorization.md`。
- 種類代碼多三個：`zone-matrix`（有自己的頁面）、`zone-matrix-cell`、`zone-matrix-change`（有自己的頁面）。
- `connectivity` 這一份只依賴 `core`：區域的上下層、名稱、代碼、狀態讀 `core.pub_zone`。它還不需要 `compliance`；第二份才需要。

### 操作

| 操作 | 方法和路徑 | 權限 | 另外的規則 | 讀取紀錄 |
|---|---|---|---|---|
| `getZoneMatrix` | `GET /api/v1/zone-matrices/current` | `connectivity:read` | | 不記：只有版次和數量 |
| `listZoneMatrixCells` | `GET /api/v1/zone-matrix-cells` | `connectivity:read` | 整張，不照資料範圍 | 記，每一格 |
| `lookupZoneMatrix` | `POST /api/v1/zone-matrix-lookups` | `connectivity:read` | 不建立資源 | 記，記在矩陣上 |
| `listZoneMatrixZones` | `GET /api/v1/zone-matrix-zones` | `connectivity:read` | 每一個區域的代碼和名稱，不照資料範圍 | 不記 |
| `listZoneMatrixVersions` | `GET /api/v1/zone-matrix-versions` | `connectivity:read` | | 不記 |
| `listZoneMatrixTemplates` | `GET /api/v1/zone-matrix-templates` | `connectivity:read` | | 不記 |
| `listNetworkServices` | `GET /api/v1/network-services` | `connectivity:read` | | 不記 |
| `listZoneMatrixChanges` | `GET /api/v1/zone-matrix-changes` | `connectivity:read` | 別人的草稿不在裡面 | 不記：清單不帶格子 |
| `createZoneMatrixChange` | `POST /api/v1/zone-matrix-changes` | `connectivity:write` | | |
| `getZoneMatrixChange` | `GET /api/v1/zone-matrix-changes/{changeId}` | `connectivity:read` | 別人的草稿是 404 | 記 |
| `replaceZoneMatrixChange` | `PUT /api/v1/zone-matrix-changes/{changeId}` | `connectivity:write` | 只有作者；只有草稿 | |
| `deleteZoneMatrixChange` | `DELETE /api/v1/zone-matrix-changes/{changeId}` | `connectivity:write` | 只有作者；只有草稿 | |
| `submitZoneMatrixChange` | `POST …/{changeId}/submission` | `connectivity:write` | 只有作者；同時只有一份在等 | |
| `withdrawZoneMatrixChange` | `POST …/{changeId}/withdrawal` | `connectivity:write` | 只有作者 | |
| `approveZoneMatrixChange` | `POST …/{changeId}/approval` | `connectivity:approve` | 不是作者 | |
| `rejectZoneMatrixChange` | `POST …/{changeId}/rejection` | `connectivity:approve` | 不是作者 | |

- 七個改變狀態的操作都留稽核紀錄。`replace`、`delete`、`approve`、`reject` 帶 `If-Match`，和 FEAT-0011 一樣。
- 矩陣不受區域管轄：沒有 API-39 的三個條件，不跟頂部列的環境範圍。

### 例子

驗收條件用同一個例子。區域樹（括號裡是代碼）：

```
對外服務區（dmz）
內網（intranet）
├─ 辦公室（office）
│  ├─ 台北（office-tpe）
│  └─ 新竹（office-hsz）
└─ 機房（dc）
```

**第 1 版的六格：**

| 來源 | 目的 | 政策 | 放行的服務 |
|---|---|---|---|
| 外面 | 對外服務區 | 限制 | tcp/443 |
| 外面 | 內網 | 封鎖 | |
| 對外服務區 | 內網 | 限制 | tcp/443、tcp/1433 |
| 內網 | 外面 | 限制 | tcp/80、tcp/443、udp/53 |
| 辦公室 | 機房 | 限制 | tcp/22、tcp/443、tcp/3389、tcp/8000-8100 |
| 新竹 | 機房 | 限制 | tcp/443 |

**一對區域算數的是什麼：**

| 來源 | 目的 | 算數的 | 從哪裡來 | 底下另外訂了幾格 |
|---|---|---|---|---|
| 外面 | 對外服務區 | 限制：tcp/443 | `own` | 0 |
| 外面 | 台北 | 封鎖 | `inherited`，外面到內網 | 0 |
| 對外服務區 | 機房 | 限制：tcp/443、tcp/1433 | `inherited`，對外服務區到內網 | 0 |
| 台北 | 機房 | 限制：tcp/22、tcp/443、tcp/3389、tcp/8000-8100 | `inherited`，辦公室到機房 | 0 |
| 新竹 | 機房 | 限制：tcp/443 | `own` | 0 |
| 辦公室 | 機房 | 限制：tcp/22、tcp/443、tcp/3389、tcp/8000-8100 | `own` | 1 |
| 台北 | 新竹 | 沒訂 | `none` | 0 |
| 台北 | 台北 | 允許 | `same-zone` | 0 |
| 台北 | 外面 | 限制：tcp/80、tcp/443、udp/53 | `inherited`，內網到外面 | 0 |
| 機房 | 對外服務區 | 沒訂 | `none` | 0 |
| 內網 | 內網 | 允許 | `same-zone` | 2 |

**在第 1 版上再訂一格，後端收不收：**

| 要訂的格子 | 要訂成 | 上面合起來給的 | 收不收 |
|---|---|---|---|
| 台北到機房 | 限制：tcp/22 | 限制：tcp/22、tcp/443、tcp/3389、tcp/8000-8100 | 收 |
| 台北到機房 | 限制：tcp/8080 | 同上 | 收：8080 在 8000 到 8100 裡 |
| 台北到機房 | 限制：tcp/8090-8200 | 同上 | 不收：8101 以後上面沒有放行 |
| 台北到機房 | 限制：tcp/9000 | 同上 | 不收 |
| 台北到機房 | 允許 | 同上 | 不收 |
| 台北到機房 | 封鎖 | 同上 | 收 |
| 外面到辦公室 | 限制：tcp/443 | 封鎖 | 不收 |
| 對外服務區到機房 | 限制：tcp/1433 | 限制：tcp/443、tcp/1433 | 收 |
| 對外服務區到機房 | 限制：udp/1433 | 同上 | 不收：協定不一樣 |
| 機房到對外服務區 | 允許 | 沒有 | 收 |
| 台北到內網 | 限制：tcp/443、tcp/8443 | 沒有 | 收 |

**上面有兩格、說的不一樣**（MATRIX-Q15）：最後一列收下之後，台北到機房有兩格管得到它：辦公室到機房（tcp/22、tcp/443、tcp/3389、tcp/8000-8100）和台北到內網（tcp/443、tcp/8443）。算數的是兩邊都放行的：限制 tcp/443，`combined`，寫著是這兩格。

**上層後來改嚴**（CONTROL-Q17 的做法）：

| 把辦公室到機房改成 | 新竹到機房自己的格子（限制 tcp/443） | 新竹到機房算數的 |
|---|---|---|
| 封鎖 | 留著，`isEffective` 是假的；這次變更的 `impact` 列出它 | 封鎖，`inherited` |
| 限制：tcp/22、tcp/3389 | 同上 | 封鎖，`combined`：兩格一個服務都不重疊 |

**`defaultPolicy` 改成 `block` 之後**：機房到對外服務區、台北到新竹是封鎖（`default`）；台北到台北仍然是允許（`same-zone`）。

這幾張表是用一支照下面的規則寫的小程式算出來的；第 1 版那六格的請求用契約的 `NewMatrixChange` 驗過。

### 格子

- **一格**是一個來源到一個目的，有方向：甲到乙和乙到甲是兩格。來源和目的各是一個區域，或「外面」。同一對只有一格。
- **外面**是不落在任何區域的網段裡的位址，例如網際網路。它不是區域樹裡的區域，沒有上層也沒有下層。外面到外面不是一格（422）。
- **政策**三種：`allow` 全部放行、`restricted` 只放行列出的服務、`block` 都不放行。
- **服務**是協定加埠號：`tcp` 和 `udp` 帶一個埠或一段埠（1 到 65535）；`icmp` 不帶埠，IPv4 和 IPv6 的都算；`other` 帶 IP 的協定號碼（0 到 255）。`other` 不能拿來寫 TCP、UDP、ICMP（號碼 6、17、1、58）。
- **存的是整理過的**：同一種協定重疊或相鄰的埠併成一段；順序是 `tcp`、`udp`、`icmp`、`other`，各自由小到大。tcp/80 和 tcp/81 存成 tcp/80-81。
- 限制的格子至少要有一個服務；允許和封鎖的不能帶服務。
- **`note`** 是理由，或政策文件的哪一段，最多 500 個字。
- 內建的「未分區」（FEAT-0007）是一個區域，可以當來源或目的。停用的區域不能再訂新的格子；原本的格子留著，可以拿掉。

### 一對區域算數的是什麼

`lookupZoneMatrix` 回的就是這一段算出來的。它是不碰資料庫的計算，在後端只有一個地方實作；畫面不自己算。

1. **管得到一對的格子**：格子的來源是這一對的來源、或它的任何一層上層；而且格子的目的是這一對的目的、或它的任何一層上層。外面只對得到外面。
2. **合起來**：管得到的格子裡有一格是封鎖，就是封鎖。沒有封鎖、有限制的：只放行每一格限制的格子都放行的服務（允許的格子不影響）。全部都是允許：允許。合出來一個服務都不剩，就是封鎖。
3. **沒有任何格子管得到時**：來源和目的是同一個區域，是允許（`same-zone`）；否則照矩陣的 `defaultPolicy`：`undefined` 時沒有政策（`none`），`block` 時是封鎖（`default`）。
4. **`origin`**：這一對自己有格子、而且它說的就是算數的，是 `own`。否則，管得到的格子裡有一格說的正好就是算數的，是 `inherited`，`fromCells` 是那一格（有好幾格時取離這一對最近的：來源和目的往上各走幾層，加起來最少的）。都沒有，是 `combined`，`fromCells` 是管得到的每一格。
5. **`abovePolicy`、`aboveServices`**：第 1、2 步不算這一對自己的格子，得出來的就是「上面給的」：這一對的格子最寬只能訂到這裡。上面沒有格子時是 `none`。
6. **`hasOwnCell`、`isOwnCellEffective`**：這一對自己有沒有格子；它是不是還不比上面給的寬。
7. **`cellsBelowCount`**：有幾格訂在這一對底下：來源在這一對的來源底下或就是它、目的在這一對的目的底下或就是它，不算這一對自己。畫面用它在收起來的格子上標「底下另外訂了」。
8. **問一個服務**（`service`）：算數的是允許，回真；封鎖，回假；限制，看那個協定和埠在不在放行的裡面；沒有政策時不回這一欄。

一格訂在「內網到內網」，照第 1 步它管到內網底下每一對，包含辦公室到機房。沒有人訂這一格時，辦公室到機房是「沒訂」，不是允許：「同一區裡面預設允許」只管來源和目的是同一個區域的那一對。

可以問過去的某一版（`matrixVersion`），也可以問「把這份變更核准之後」（`changeId`，要是呼叫的人看得到的變更）。兩個不能一起給。

### 只能更嚴

一格存的時候，不能比上面給的寬：

| 上面給的 | 這一格可以是 |
|---|---|
| 沒有 | 什麼都可以 |
| 允許 | 什麼都可以 |
| 限制，一組服務 | 封鎖；或限制，而且每一個服務都在上面那一組裡（一段埠要整段落在上面的某一段裡） |
| 封鎖 | 只能是封鎖 |

- 「上面給的」照〈一對區域算數的是什麼〉第 5 步，用的是**這份變更核准之後**的矩陣：同一份變更同時改了上層和下層，下層比的是變更裡上層的新值。
- 和上面一樣不算寬。
- 比上面寬回 422，那一格的錯是 `zone-matrix.looser-than-above`。畫面顯示：「比上層訂的寬。要放寬請走例外申請。」例外還沒有做，這句話先沒有連結。
- **變更沒有提到的格子不檢查。** 上層改嚴之後，底下原本的格子可能變得比上面寬：它們不會被改寫，照樣留著，只是算數的已經是合起來比較嚴的那個。這些格子的 `isEffective` 是假的；核准之前，變更的 `impact.overshadowed` 把它們列出來。
- 區域搬到別的上層之後（FEAT-0002 還沒有搬移），管得到誰跟著變，不用改任何一格。搬移有草稿了（FEAT-0037）。它請這裡實作 `core` 公開的介面 `ZoneMoveImpactSource`：回四個數字（開始管那裡的格子、不再管的格子、那裡自己訂的而搬了之後比上面寬的格子、有規則的設備），用 `lookupZoneMatrix` 和「不能比上面寬」的同一段算。在那一份的票 03 做，驗它的是 AC-0037-34 到 AC-0037-36。

### 變更

一次修改是一份**變更**：要設的格子、要拿掉的格子（`unset`），和要不要改 `defaultPolicy`。最多 500 格。

```
draft ──送出──▶ proposed ──核准──▶ approved
  ▲                │
  └─────收回───────┤
                   └──退回──▶ rejected
```

- 草稿可以整份換掉、可以刪掉；等核准的可以收回成草稿；核准的和退回的不再變。只有作者能換掉、刪掉、送出、收回。作者由資料庫從交易填。
- 核准和退回的人不能是作者，要有 `connectivity:approve`，要寫說明。
- 草稿只有作者看得到，別人拿識別碼來是 404。送出之後，有 `connectivity:read` 的人都看得到。
- **照哪一版寫的**（`baseVersion`）：建立時要等於矩陣現在的版次，不是就回 409 `zone-matrix-change.stale`。草稿放著的時候別的變更核准了，它就過時了（`isStale`）：送出會被擋下；作者看過現在的矩陣之後，用 `replaceZoneMatrixChange` 帶新的 `baseVersion` 存一次，內容照新的矩陣重新檢查。
- **同時只有一份在等核准**（MATRIX-Q16）：第二份送出時回 409 `zone-matrix-change.pending-exists`。草稿不限。
- **和現在一樣的不留。** 存的時候，一格要設成的和它現在的一模一樣（政策、整理過的服務、理由），或要拿掉的那一對本來就沒有格子，這一筆就不留。回應的 `cellCount` 比送來的少，少的就是這些。一筆都不剩、`defaultPolicy` 也沒有變：422 `zone-matrix-change.no-change`。
- **同一套檢查，四個時間點**：建立、換掉、送出、核准時，內容都照當時的矩陣和區域樹檢查一次。
- **`before`**：`getZoneMatrixChange` 的每一格帶著改之前的樣子。還沒決定的變更，讀的是現在的矩陣；核准的，是核准那一刻存下來的。

**核准時在同一筆交易做的事：**

1. 再檢查一次。
2. 矩陣的版次加一。要設的每一格：原本那一對有格子就把它標成「到這一版為止」，再寫一筆「從這一版開始」的；要拿掉的只標成到這一版為止。
3. 有帶 `defaultPolicy` 就換掉。
4. 記一筆版本：第幾版、哪一份變更、誰送的、誰核准的、設了幾格、拿掉幾格。
5. 變更改成 `approved`，每一格的 `before` 存下來，記下產生的是第幾版。
6. 稽核紀錄。

**檢查的順序**和 FEAT-0011 一樣：平台的（401、403、400、428）→ 404 → 403（不是作者；自己決定自己的）→ 412 → 409（狀態不對、過時、已經有一份在等）→ 422。

**`impact`**：`getZoneMatrixChange` 對草稿和等核准的變更多回 `overshadowedCount` 和最多一百個 `overshadowed`：變更沒有提到的格子裡，現在還照原樣算數、核准之後會比上面寬的。

### 範本

`listZoneMatrixTemplates` 回內建的範本。範本講的是**角色**，不是區域：每個範本有幾個角色，和角色之間的格子。套用是畫面的事：使用者替每個角色指定一個或幾個區域（標成外面的角色不用），畫面把「角色到角色」展開成「區域到區域」（同一個區域到自己的不產生），和矩陣現在的格子一起放進一份草稿。之後和別的草稿一樣：每一格都看得到、改得了，要送出、要別人核准。

三個範本（MATRIX-Q11；內容是先填的，是通用的分區做法，不是任何公司的政策）：

| 代碼 | 名稱 | 角色 | 格子 |
|---|---|---|---|
| `block-all` | 全部封鎖，再一格一格開 | 外面；`zones` 要管的區域（可以指定好幾個） | 外面到 `zones`、`zones` 到外面、`zones` 裡每兩個之間：都是封鎖 |
| `three-tier` | 對外、中間區、內部 | 外面；`dmz` 對外服務的區域；`internal` 內部 | 外面到 `dmz`：限制 tcp/443。外面到 `internal`：封鎖。`dmz` 到 `internal`：封鎖（要開哪些服務照應用決定）。`dmz` 到外面：限制 tcp/443、udp/53。`internal` 到 `dmz`：限制 tcp/22、tcp/443。`internal` 到外面：限制 tcp/80、tcp/443、udp/53 |
| `office-plant` | 辦公和廠區分開，只經過中間區 | 外面；`office` 辦公；`plant-dmz` 廠區的中間區；`plant` 廠區 | `office` 和 `plant` 之間兩個方向：封鎖。外面和 `plant` 之間兩個方向：封鎖。外面到 `plant-dmz`、外面到 `office`：封鎖。`office` 到 `plant-dmz`：限制 tcp/443、tcp/3389。`plant-dmz` 到 `plant`：限制 tcp/443。`plant` 到 `plant-dmz`：限制 tcp/443。`office` 到外面：限制 tcp/80、tcp/443、udp/53 |

- `block-all` 套上去之後要開一格，是把那一格從封鎖改成限制：它底下的區域只能在這裡面訂得更嚴。
- 範本存在 `connectivity` 的資料表，由 migration 放；改範本的內容不用改契約。

### 有名稱的服務

`listNetworkServices` 回有名稱的服務，內建一批常見的（`ssh` tcp/22、`dns` udp/53 和 tcp/53、`http` tcp/80、`https` tcp/443、`rdp` tcp/3389、`mssql` tcp/1433 這一類，由 migration 放，大約三十個）。

- 它只做兩件事：畫面讓人用名稱選；回應裡的一段服務剛好就是某個名稱的其中一段時，帶著那個名稱（`name`）。
- 格子不存名稱。自己加名稱（公司內部的服務）這一份不做。

### CSV

這一節是畫面的事。後端只認契約的 `NewMatrixChange`。

| 欄 | 內容 |
|---|---|
| `source`、`destination` | 區域的代碼（FEAT-0002 的 `code`，建立後不改），或 `outside` |
| `policy` | `allow`、`restricted`、`block`、`unset`；也認「允許」「限制」「封鎖」「不訂」 |
| `services` | 用分號分開：`tcp/443;tcp/8000-8100;udp/53;icmp;ip/50`。也認有名稱的服務（`https`） |
| `note` | 理由 |

- **匯入**：畫面把每一列轉成一格、代碼換成區域的識別碼，放進一份草稿。第一列是欄位的名稱。認不得的代碼、政策、服務，在畫面指出是第幾列的哪一欄，不送請求。沒有出現在檔案裡的格子不動；要拿掉一格，寫 `unset`。和現在一樣的列後端不留。超過 500 格要分成幾次，一次一份變更、核准了再下一份。
- **匯出**：畫面一頁一頁讀 `listZoneMatrixCells`，組成同樣五欄的 CSV；可以匯出過去的某一版。匯出來的檔案原樣匯回去，後端回「沒有改到東西」。
- **公式**：以 `=`、`+`、`-`、`@`、Tab、換行開頭的欄位，匯出時前面加一個單引號；匯入時開頭的那個單引號拿掉。每一欄都用引號包起來，欄裡的引號寫兩次。
- 檔名是 `smc-zone-matrix-v` 加版次加日期，由畫面決定。內容不寫進瀏覽器的儲存。

### 誰看得到什麼

| 資料 | 誰看得到 | 做在哪裡 |
|---|---|---|
| 矩陣的每一格、每一版、任何一對算數的 | 有 `connectivity:read` 的人，整張 | 不受區域管轄（AUTHZ-14） |
| 區域樹上每一個區域的名稱和代碼（`listZoneMatrixZones`，和格子上帶的） | 同上，**包含他資料範圍外的區域**。只有名稱、代碼、上層是誰、有沒有下層、停用了沒有 | 讀 `core.pub_zone`，不套範圍 |
| 變更：還沒送出的 | 只有作者 | 模組的查詢 |
| 變更：送出之後 | 有 `connectivity:read` 的人 | 不受區域管轄 |
| 範本、有名稱的服務 | 有 `connectivity:read` 的人 | |

- 看得到名稱，不表示看得到那個區域別的東西：它的資產、網段、任務照樣照資料範圍。
- 內建的角色：資安人員有 `connectivity:read` 和 `connectivity:write`；唯讀和平台管理者有 `connectivity:read`；規則核准人有 `connectivity:read` 和 `connectivity:approve`。任務處理人員沒有（MATRIX-Q14）。

### 資料

都在 `connectivity` schema。都不受區域管轄，沒有 row policy。區域的識別碼不設外鍵（那是 `core` 的表），存在不存在、停用了沒有，讀 `core.pub_zone`。

- **`connectivity.zone_matrix`**：只有一列，由 migration 放：`matrix_version`（一開始是 0）、`default_policy`（一開始是 `undefined`）、`effective_at`，和 DC-32 的共同欄位。一個永遠是真的欄位加唯一的約束，擋住第二列。
- **`connectivity.matrix_cell`**：`source_zone_id`、`destination_zone_id`（空的是外面；`CHECK` 不能兩個都空）、`policy`、`services`（`jsonb`，整理過的）、`note`、`from_version`、`to_version`（空的是現在還算數）、`change_id`。現在算數的格子一對只有一筆：`to_version` 是空的那些，在兩個區域欄上有唯一索引，空值當成相等（`NULLS NOT DISTINCT`）。模組的帳號只能新增，和把 `to_version` 從空的填上；其他欄位不能改。某一版的矩陣是 `from_version` 不大於它、`to_version` 是空的或大於它的那些。
- **`connectivity.matrix_version`**：`number`、`change_id`、`default_policy`、`set_count`、`unset_count`、`proposed_by`、`approved_by`、`effective_at`。只增不改。
- **`connectivity.matrix_change`**：`state`、`base_version`、`description`、`default_policy`（沒帶是空的）、`default_policy_before`、`cell_count`、`created_by`（資料庫填）、`submitted_at`、`decided_by`、`decided_at`、`decision_comment`、`result_version`，和共同欄位。`CHECK`：`decided_by` 不等於 `created_by`。只管 `proposed` 的唯一索引建在一個固定的值上：整張表同時只能有一筆 `proposed`。
- **`connectivity.matrix_change_cell`**：`change_id`（外鍵，草稿刪掉時跟著刪）、`position`、兩個區域欄、`policy`（含 `unset`）、`services`、`note`，和核准時存下來的 `before_policy`、`before_services`、`before_note`。同一份變更裡一對只有一筆。
- **`connectivity.network_service`**、**`connectivity.matrix_template`**：內建的資料。
- 沒有量。這幾張表都很小：四百個區域、每一層都訂，現在算數的格子也只有幾千筆；一次問 1,600 對，後端把現在的格子整張讀進來算。票 02 附一個數字就好。

### 規則和錯誤碼

平台已經回的（401、403 `auth.forbidden`、400、404 `request.not-found`、412、428）不在這裡。

| 狀況 | 狀態碼 | `code` |
|---|---|---|
| 變更不存在，或是別人還沒送出的草稿 | 404 | `zone-matrix-change.not-found` |
| 換掉、刪掉、送出、收回的人不是作者 | 403 | `zone-matrix-change.not-author` |
| 核准或退回自己送出的變更 | 403 | `zone-matrix-change.own-proposal` |
| 換掉、刪掉、送出的不是草稿 | 409 | `zone-matrix-change.not-draft` |
| 收回、核准、退回的不是等核准的 | 409 | `zone-matrix-change.not-proposed` |
| 矩陣已經不是變更寫的時候的那一版 | 409 | `zone-matrix-change.stale` |
| 已經有一份變更在等核准 | 409 | `zone-matrix-change.pending-exists` |
| 變更的內容不合規則（下一張表） | 422 | `zone-matrix-change.content-invalid` |
| 變更沒有改到任何東西 | 422 | `zone-matrix-change.no-change` |
| 問一對區域的請求不合規則 | 422 | `zone-matrix-lookup.content-invalid` |
| `listZoneMatrixZones` 的 `q` 和 `parentZoneId` 一起給，或 `parentZoneId` 不存在 | 422 | `zone-matrix-zones.query-invalid` |
| `listZoneMatrixCells` 問的版次不存在 | 422 | `zone-matrix.version-not-found` |

`zone-matrix-change.content-invalid` 的 `errors`（`N`、`M` 從 0 開始）：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/cells/N/source`、`/cells/N/destination` | `zone-matrix.endpoint-invalid` | `kind` 是 `zone` 卻沒有 `zoneId`，或是 `outside` 卻帶了 |
| 同上 | `zone-matrix.zone-not-found` | 沒有這個區域 |
| 同上 | `zone-matrix.zone-retired` | 區域已經停用，而這一格不是要拿掉 |
| `/cells/N` | `zone-matrix.outside-to-outside` | 來源和目的都是外面 |
| `/cells/N` | `zone-matrix.cell-repeated` | 同一對在這份變更出現兩次 |
| `/cells/N/services` | `zone-matrix.services-required` | 限制的格子沒有服務 |
| `/cells/N/services` | `zone-matrix.services-not-allowed` | 不是限制卻帶了服務 |
| `/cells/N/note` | `zone-matrix.note-not-allowed` | 要拿掉的格子帶了理由：理由寫在變更的說明 |
| `/cells/N/services/M` | `zone-matrix.service-invalid` | `tcp`、`udp` 沒有埠，或 `portTo` 比 `portFrom` 小，或帶了協定號碼；`icmp` 帶了埠或號碼；`other` 沒有號碼、帶了埠，或號碼是 6、17、1、58 |
| `/cells/N/policy` | `zone-matrix.looser-than-above` | 比上面給的寬 |

`zone-matrix-lookup.content-invalid` 的 `errors` 用上一張表的三種：`/sources/N`、`/destinations/N` 的 `zone-matrix.endpoint-invalid`、`zone-matrix.zone-not-found`，`/service` 的 `zone-matrix.service-invalid`。另外有三種：

| `pointer` | `code` | 狀況 |
|---|---|---|
| `/matrixVersion` | `zone-matrix.version-not-found` | 矩陣沒有過這一版 |
| `/changeId` | `zone-matrix-change.not-found` | 變更不存在，或是別人的草稿 |
| `/changeId` | `zone-matrix-lookup.version-and-change` | `matrixVersion` 和 `changeId` 兩個都給 |

- 一次把找得到的都列出來。來源或目的有錯的那一格不往下檢查。
- 超過 500 格、超過 100 個服務、埠號超出範圍、理由太長、核准或退回沒有寫說明，都由平台照契約回 400。
- 每一種拒絕之後，東西都沒有變（AUTHZ-52）。

### 稽核和讀取紀錄

寫法照 FEAT-0003。

- 七個改變狀態的操作各記一筆，種類 `zone-matrix-change`：建立和換掉記內容（哪幾對、設成什麼）；其餘記狀態從什麼變成什麼；核准和退回帶決定的人寫的話。
- 核准另外記：矩陣一筆（種類 `zone-matrix`：第幾版變成第幾版、`defaultPolicy` 的改前改後、設了幾格、拿掉幾格、變更的識別碼）；每一格一筆（種類 `zone-matrix-cell`：改前和改後）。格子的那一筆帶著目的區域（目的是外面時帶來源區域），所以在那個區域的歷程（FEAT-0003 的 `listZoneHistory`）看得到。「誰」是核准的人。
- 讀取紀錄由平台照契約記：`listZoneMatrixCells`（種類 `zone-matrix-cell`，這一頁的每一格）、`lookupZoneMatrix`（種類 `zone-matrix`）、`getZoneMatrixChange`（種類 `zone-matrix-change`）。
- 被拒絕的請求不記稽核。

### 畫面

都在 Console。元件照 `design/components/`，核准和退回照 `design/patterns.md`〈高影響操作〉。`SPEC-GAP(FEAT-0018)`：**矩陣的畫面沒有對得上的設計稿**；先照下面的文字和設計系統做，截圖給使用者看過再定。

| 畫面 | 誰 | 內容和操作 | API |
|---|---|---|---|
| 區域矩陣（`/zone-matrix`） | 有 `connectivity:read` 的人 | 一張表：列是來源、欄是目的。一開始是最上層的區域（含內建的「未分區」）加「外面」；每一列、每一欄可以展開成它底下的區域。每一格寫「允許」「限制 N 項」「封鎖」「沒訂」，不只靠顏色；自己訂的和上層傳下來的看得出來；收起來的格子標「底下另外訂了 N 格」；不再照原樣算數的格子有警示。頁首：第幾版、什麼時候生效、沒訂的怎麼算；有變更在等核准時一條橫幅連過去。點一格看：算數的是什麼、哪幾格說的、自己的格子、理由。右上：「修改」「套用範本」「匯入 CSV」「匯出 CSV」「版本」「變更」 | `getZoneMatrix`、`listZoneMatrixZones`、`lookupZoneMatrix` |
| 查一對（同一頁上面的一列） | 同上 | 選來源、目的，可以再填一個服務（名稱，或協定加埠）。答：准或不准、算數的政策、是哪幾格說的 | `lookupZoneMatrix`、`listNetworkServices` |
| 修改（同一頁的編輯狀態） | 有 `connectivity:write` 的人 | 點一格開一個 Dialog：允許、限制、封鎖、不訂；限制的選服務（名稱，或自己填協定和埠）；理由。Dialog 上寫著「上面給的」是什麼。改過的格子在表上標出來；下方「存草稿」「送出」，送出前填這次修改的說明。不合規則的格子照 `errors` 標出來 | `createZoneMatrixChange`、`replaceZoneMatrixChange`、`submitZoneMatrixChange` |
| 變更（`/zone-matrix/changes`） | 有 `connectivity:read` 的人 | 清單：狀態、說明、幾格、誰送的、什麼時候；可以只看等核准的、只看我的 | `listZoneMatrixChanges` |
| 變更頁（`/zone-matrix/changes/{id}`） | 同上 | 狀態和經過；說明；每一格的改前和改後；`impact`；「核准之後的矩陣」（同一張表，改到的格子標出來）。作者：「修改」「送出」「收回」「刪除」。核准的人：「核准」「退回」。過時的草稿有「照現在的矩陣重新檢查」 | `getZoneMatrixChange`、`lookupZoneMatrix` |
| 版本（`/zone-matrix/versions`） | 同上 | 每一版：誰送的、誰核准的、什麼時候、設了幾格、拿掉幾格，連到那份變更；「看這一版的矩陣」是同一張表，唯讀 | `listZoneMatrixVersions`、`lookupZoneMatrix` |
| 套用範本（Dialog） | 有 `connectivity:write` 的人 | 選一個範本；替每個角色選區域；列出會產生幾格；按下後進入編輯狀態，格子都在草稿裡 | `listZoneMatrixTemplates` |
| 匯入、匯出 CSV（Dialog） | 匯入：有 `connectivity:write`。匯出：有 `connectivity:read` | 〈CSV〉 | `listZoneMatrixCells` |

- **畫面不自己判斷寬嚴，也不自己合政策**：表上每一格都是 `lookupZoneMatrix` 回的。編輯中的表用同一個操作帶 `changeId` 問（先存草稿）。
- **按鈕**（AUTHZ-04，只是方便）：沒有權限的看不到；有權限但這一次不能做的停用並寫原因。自己送出的變更上的「核准」「退回」寫「不能決定自己送出的變更」。已經有一份在等核准時，「送出」旁邊寫是誰的哪一份。
- **核准**的 Dialog 三段：會發生什麼（矩陣變成第幾版、設幾格、拿掉幾格、`defaultPolicy` 有沒有變）；影響（`overshadowedCount`：「底下有 N 格不再照原樣算數」；並寫明這一版還不會拿去比設備）；必填的說明。確認的按鈕寫「核准並生效」。
- 區域面板（FEAT-0002）多一個連結「看這個區域的矩陣」：開矩陣並展開到這個區域。
- 列和欄的區域從 `listZoneMatrixZones` 來：最上層的，和展開時某個區域底下的。`listZones` 只回資料範圍內的，畫不出整張。查一對時搜尋區域用同一個操作的 `q`。

### 請別的規格多做的事

1. **FEAT-0002**：`core.pub_zone` 要給 `connectivity` 讀到每一個區域的名稱、代碼、上層和狀態（FEAT-0011 已經這樣用）。區域頁多一個連結。區域的搬移（還沒寫）要知道：搬了之後矩陣管得到誰會變，搬之前可以用 `lookupZoneMatrix` 的算法算前後的差。
2. **FEAT-0004**：內建的角色多三個權限（`security/authorization.md` 在這個 PR 改了）。
3. **第二份**（MATRIX-C06、C08 到 C14）：比對用的是〈一對區域算數的是什麼〉；矩陣核准之後要重新比對；試算。

### 平台要先做的事

1. `connectivity` 模組後端已經有骨架；它的 schema 和帳號照 `dev/postgres/initdb/`。
2. FEAT-0011 列的三件（一次回好幾個錯、POST 也認 `If-Match`）這一份一樣要用。
3. 契約慣例的「匯出」要定：CSV 的公式、檔名（上面〈慣例沒寫到〉）。

## Testing Decisions

- **好的測試只看外面看得到的行為**：從 HTTP 打進去，用假的使用者，看回應和之後讀到的東西。
- **〈一對區域算數的是什麼〉和〈只能更嚴〉是不碰資料庫的計算**，在模組裡寫單元測試：〈例子〉的每一張表每一列一個案例，另外加服務的整理（重疊、相鄰、順序）、三層以上的樹、來源和目的都有上層時的每一種組合。HTTP 的測試只挑幾列，驗「後端真的用了這個計算」。
- **每個操作至少三個測試**（AUTHZ-50）：401、403，第三個是「別人的草稿讀不到」。矩陣沒有範圍外這件事：另外有一個測試，資料範圍只有一個區域的人讀得到整張。
- **職責分離和流程另外測**（AUTHZ-51）：自己核准自己、已經決定的再決定、狀態不對的每一條路、第二份送出。
- **被拒絕的操作不留副作用**（AUTHZ-52）。
- **資料庫這一層**用測試的輔助類別：第二筆 `proposed` 被唯一索引拒絕；`decided_by` 寫成作者被 `CHECK` 拒絕；同一對第二筆現在算數的格子被拒絕；模組的帳號改不了已經寫下的格子的內容。
- **兩個請求同時到**：兩份變更同時送出、同一份同時核准兩次。
- **來回**：匯出的 CSV 原樣匯入，回「沒有改到東西」。
- **前端**用契約產生的 msw mock。CSV 的讀和寫（引號、分號、公式的單引號、中文的政策）有單元測試；範本的展開有單元測試。

## Out of Scope

- **拿設備的規則比矩陣、違規、每一格幾筆違規、判斷不了的規則、沒有政策管的流量、試算（MATRIX-C06、C08 到 C14）。** 第二份。
- **矩陣當成內建控制項的參數**（CONTROL-Q02）。FEAT-0020 的草稿沒有這樣做（MATRIX-Q23）；把違規算進合規率是之後的事。
- **違規算不算數、違規的嚴重度**：FEAT-0020 的草稿在矩陣和變更上加了這兩個設定（`enforcement`、`violationSeverity`），和格子一樣要核准。這一份的票做的時候它們還不存在；FEAT-0020 的票 04 加。
- **試算**（MATRIX-C06）：FEAT-0021 的草稿。送出變更的時候會自動排一次，核准的畫面用它的數字。
- **例外。** 比上面寬被擋下時畫面只說「請走例外申請」；範圍是一對區域的例外在「例外申請與簽核」，FEAT-0022 的草稿：一對區域的例外可以寫明服務，寫法和格子的服務一樣，用這一份票 02 的整理和比較。
- **自己加有名稱的服務、自己加範本。**
- **用應用的名稱寫服務**（MATRIX-Q04 的選項 2）。
- **同時好幾份變更在等核准**（MATRIX-Q16 的選項 2）。
- **照資料範圍看矩陣**（MATRIX-Q10 的選項 2）、**照資料範圍改矩陣**（MATRIX-Q17 的選項 2）。
- **比較任意兩版。** 看得到每一版自己改了什麼，和任何一版整張的樣子。
- **ICMP 的類型、TCP 的旗標、時間、使用者。** 一格只講協定和埠。
- **雲端的安全群組。** 元件頁〈不做的事〉。
- **Portal。** `portal-api` 不能含 `connectivity`。

## Further Notes

- **定案時加進 `GLOSSARY.md` 的詞**：區域矩陣（zone matrix）、格子（cell）、區域對（zone pair）、外面（outside）、允許、限制、封鎖（allow、restricted、block）、範本（template）。元件頁〈用詞〉已經有。
- **狀態和轉換**照 AUTHZ-22 寫在元件頁：定案時把〈變更〉那張圖搬過去，並把元件頁〈資料模型〉的前三張表改成這一份〈資料〉寫的。
- **例子怎麼來的**：照〈一對區域算數的是什麼〉和〈只能更嚴〉寫了一支小程式，表裡的每一列都跑過。程式沒有進 repo；後端要自己實作，並用同樣的表當測試。
- **為什麼上面每一格都算數，不是只看最近的一格。** 來源和目的各有自己的上層，「最近」沒有唯一的答案：台北到機房的上面，辦公室到機房和台北到內網一樣近。「都算數、取最嚴」不用挑，而且和黃金規則的參數是同一個想法（FEAT-0011）：上層訂的事對底下每一個都成立。
- **這一份新提的五題**（MATRIX-Q13 到 Q17）已經加進元件頁。
- **票的順序**：01 到 04 是後端，01、02、03 一張接一張，04 只要 01；05 到 07 是前端，對著契約產生的 mock 可以和後端同時做。
