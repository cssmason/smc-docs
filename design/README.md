# Security Management Console — design system

這是 Security Management Console（資安管理主控台）的介面系統，給資安同仁使用的主控台共用。曝險管理（CTEM）只是其中一個領域，導覽與元件都以「之後會陸續加入更多資安領域」為前提設計。深色是預設主題；淺色主題用在報表、投影與明亮的辦公環境。

來源：由 Console 框架原型整理而來（[畫布](https://claude.ai/artifact/PZubSYPANqPzX4Z1fG7oKy)）。另外兩個章節：「常見模式」說明元件怎麼組合，「圖表」說明資料視覺化的規則。

## 設計原則

1. **狀態先被看見。** 介面本身保持低調：深藍灰底色、單一操作色，把注意力留給嚴重度和異常。
2. **一種顏色只表達一件事。** `accent` 只代表「可以點」和「目前位置」；`severity-*` 只代表嚴重度；`status-*` 只代表狀態；`chart-*` 只代表圖表類別。各組不混用。
3. **不只靠顏色。** 嚴重度＝訊號格＋文字＋顏色；狀態＝圓點＋文字；目前頁面＝底色＋節點＋粗體。黑白列印或色覺差異時仍能分辨。
4. **資料要能被信任。** 每個數字都要能追到來源與更新時間；推導出來的值要標示。資料源異常或資料過期時要明講，不能默默顯示舊資料。
5. **為擴充而設計。** 新的資安領域以「區段」加進側邊欄，不必修改元件。

## 寫法

- 用使用者的話命名：寫「資料源」而不是「connector 設定」，寫「修補任務」而不是「remediation ticket」。產品內通用的英文詞（CVE、KEV、EoL、SLA、ITSM、EDR、zone）保留英文。
- 按鈕用動詞開頭，說清楚按下去會發生什麼：「建立任務」「核准例外」，不用「送出」「確定」。同一個動作在整個流程用同一個詞，按鈕寫「核准例外」，完成後的提示就寫「已核准例外」。批次操作寫出數量：「為 2 項建立任務」。
- 數字和單位之間留半形空格：「47 台」「5 分鐘前」「剩 5 天」。表格裡的數字靠右、加千分位、使用等寬數字。
- 時間：24 小時內用相對時間（「15 分鐘前」），更早的寫成「2026/10/05 14:30」。期限寫「剩 5 天」「逾期 3 天」，詳情頁再補完整日期。
- 識別碼（主機名稱、IP、CVE 編號、工單號）用 Identifier，不翻譯、不改大小寫。
- 嚴重度固定四級：嚴重、高、中、低。
- 錯誤訊息說明發生了什麼、影響什麼、怎麼處理，例如：「弱點掃描同步失敗，最後一次成功是 2 小時前。請檢查 API 金鑰。」不道歉，也不含糊。
- 空狀態要告訴使用者下一步，並附上能直接執行的按鈕。
- 必填欄位標「必填」，不用紅色星號。

## 顏色

| 角色 | Token | 規則 |
| --- | --- | --- |
| 底色層次 | `surface-page` → `surface-panel` → `surface-raised` | 頁面、面板與表格、滑過與軌道，一層比一層亮（淺色主題反過來）。側邊欄用 `surface-sidebar`。 |
| 已選取 | `surface-selected` | 目前頁面、已選取的選項與表格列，文字用 `text-primary`。 |
| 浮層 | `surface-overlay`、`surface-inverse`、`text-inverse` | 對話框的遮罩；Tooltip 用和主題相反的底色與文字。 |
| 載入 | `surface-skeleton` | Skeleton 的佔位色。 |
| 線 | `line`、`line-strong`、`line-control` | `line` 只做分隔與面板邊框；輸入框、外框按鈕、勾選框等控制項一律用 `line-control`（對背景至少 3:1）；`line-strong` 給虛線框、標籤外框與浮層邊框。 |
| 文字 | `text-primary`、`text-secondary`、`text-muted` | 三者在所有 surface 上都至少 4.5:1。 |
| 操作 | `accent`、`accent-fill`、`accent-fill-hover`、`on-accent` | `accent` 用在連結、可點的文字與圖示、目前頁面節點和焦點框。主要按鈕與勾選後的控制項用 `accent-fill` 加 `on-accent`，一個畫面最多一個主要按鈕。 |
| 嚴重度 | `severity-critical`、`-high`、`-medium`、`-low` 及其 `-soft` | 只表示嚴重度。文字放在對應的 `-soft` 底色或任何 surface 上都至少 4.5:1。 |
| 狀態 | `status-ok`、`status-warn`、`status-error`、`status-paused`、`status-ok-soft` | 正常只上色圓點，文字保持中性；注意與異常連文字一起上色。`status-warn`、`status-error` 沿用 `severity-medium`、`severity-critical`；危險操作也用 `status-error`。 |
| 圖表 | `chart-1` 到 `chart-5` | 圖表的類別色，依序指派；嚴重度圖表一律改用 `severity-*`。規則見「圖表」章節。 |

面板不用陰影，靠邊框分層；只有浮在內容上方的東西有陰影：選單、Tooltip、Toast 用 `shadow-menu`，對話框與側邊面板用 `shadow-dialog`。鍵盤焦點一律用 `focus-ring`。

## 字體

英數用 IBM Plex Sans，中文用 Noto Sans TC；識別碼用 IBM Plex Mono。三者都從 Google Fonts 載入（`components/bundle.css` 已包含）。

字級：`page-title` 22/30、`dialog-title` 18/26、`section-title` 15/22、`body-text` 14/22、`table-text` 13/20、`caption-text` 12/18、`chip-label` 12/16、`tag-label` 11/16、`metric-value` 30/36、`identifier` 13/20。`tag-label` 只用在 KEV、Phase 2 這類簡短英數標籤。強調用字重，不用全大寫或斜體。

## 間距、圓角、尺寸與層級

- 間距以 4px 為主，`space-2`、`space-6`、`space-10`、`space-18` 只用在元件內部對齊。內容區水平內距 `space-28`，頁面內區塊之間 `space-20`，面板水平內距 `space-18`，表格列垂直內距 `space-10`。
- 圓角依層級變大：標籤 `radius-xs`、選單選項 `radius-sm`、按鈕與輸入框與導覽項目 `radius-md`、面板與浮動選單 `radius-lg`、對話框與空狀態外框 `radius-xl`、膠囊與圓點 `radius-full`。
- 控制項高度：一般 `size-control`（40px）、小型 `size-control-sm`（32px，用在篩選、分頁、批次操作列、橫幅）；導覽頁面項目 `size-nav-item`（34px）；對話框最寬 `size-dialog`（520px）、側邊面板 `size-drawer`（480px）。
- 浮層層級：`z-sticky` < `z-dropdown` < `z-drawer` < `z-dialog` < `z-toast` < `z-tooltip`。

## 版面

```
┌────────────┬──────────────────────────────────────┐
│ 側邊欄      │ 頂部列：目前位置｜搜尋｜資料狀態｜通知 │
│ 264px      ├──────────────────────────────────────┤
│ 收合 68px   │ 內容區：最寬 1360px，水平內距 28px    │
└────────────┴──────────────────────────────────────┘
```

外框用 `smc-shell`、`smc-main`、`smc-content`。內容靠左對齊。窄螢幕時側邊欄移到內容上方，頂部列換行，寬表格在自己的框裡水平捲動。完整組合見元件「ExamplePage」。

## 導覽模型

側邊欄分三層：**領域區段 → 群組 → 頁面**。

- 最上方固定品牌和環境範圍切換（全部環境、地端、Azure、AWS、GCP、OT）。環境範圍是全域篩選，切換後每一頁都套用。
- 總覽與跨領域共用的群組（例如資產、任務）放在最前面，不屬於任何領域。
- 每個資安領域是一個區段，用小字標籤分隔，不用全大寫。新增領域只要多加一個區段。
- 群組可以展開收合，有圖示；頁面沒有圖示，用路線上的節點表示位置。更細的分類放到頁面內的 Tabs，不做第四層。
- 規劃中的頁面保留入口：空心節點、`text-muted` 文字，並標示交付階段（例如 Phase 2）。
- 待處理數量用 CountBadge；群組收合時，群組標題旁改顯示一個圓點。
- 底部放資料源健康狀態、使用者與角色、收合按鈕。收合後只剩圖示，區段改成細分隔線。
- 頂部列的麵包屑依「領域 / 群組 / 頁面」顯示。

## 元件

| 分類 | 元件 |
| --- | --- |
| 基礎 | Icon |
| 動作 | Button、Menu |
| 表單 | TextField、Select、Checkbox（含單選）、Switch、SegmentedControl |
| 導覽 | Sidebar、NavItem、TopBar、PageHeader、Tabs |
| 資料操作 | FilterBar、BulkActionBar、Pagination |
| 狀態與標示 | SeverityChip、StatusDot、CountBadge、Tag、Identifier、Tooltip |
| 回饋 | Banner、Toast、Skeleton |
| 浮層 | Dialog、Drawer |
| 資料呈現 | MetricStrip、DataTable、KeyValueList、Timeline、Chart、EmptyState |
| 範例頁面 | ExamplePage |

## 圖示

- 24×24 網格的線條圖示，筆畫 1.6（小箭頭 1.8），圓角端點與轉角，不填色；共 39 個，path 收在 `assets/Icons/icons.json`。
- 導覽與工具列 18px（`size-icon`），行內與小型控制項 16px，空狀態 28px。
- 顏色跟著文字：預設 `text-secondary`，目前位置 `accent`，輔助用 `text-muted`。
- 只有群組、工具列動作、按鈕、狀態與空狀態用圖示；頁面項目不用圖示。不使用 emoji。
- 產品標誌尚未定案；側邊欄的路線節點圖形目前只是佔位。

## 可及性

- 文字對比 4.5:1；控制項邊框、焦點框、圖示與圖表元素 3:1；深淺兩個主題都已檢查。
- 鍵盤焦點一律顯示 `focus-ring`；Dialog 開啟時焦點留在對話框內，關閉後回到觸發按鈕。
- 目前頁面加 `aria-current="page"`；可展開的群組加 `aria-expanded`；只有圖示的按鈕要有 `aria-label`；載入中的區塊加 `aria-busy`。
- 可點擊的東西一律用 `<button>` 或 `<a>`；表單欄位一定有 `<label>`。
- 動態效果只用在回應使用者操作（展開、切換、勾選）與載入，並遵守「減少動態效果」設定。

## 使用方式

- 依序載入 tokens.css 與 `components/bundle.css`（內含 Google Fonts）。
- 主題：在 `<html>` 設定 `data-theme="dark"` 或 `data-theme="light"`；沒設定時為深色。
- 元件都是 CSS class（前綴 `smc-`），可以套在任何前端框架上；目前沒有 JavaScript 元件包。群組展開、選單開關、對話框焦點等互動由使用端實作，規則寫在各元件的說明裡。
- 圖示從 `assets/Icons/icons.json` 取用。

## 與原型的差異

- 新增 `line-control`：輸入框和外框按鈕的邊框比原型深，才能達到 3:1。
- 淺色主題的 `text-muted`、`severity-high`、`severity-medium` 稍微調深，讓滑過與膠囊底色上的文字也達到 4.5:1。
- 側邊欄加上「領域區段」這一層，對應主控台擴大後的範圍。
- 補上原型沒有的元件：表單、篩選與批次操作、分頁、浮層、回饋、詳情與活動紀錄、圖表。
