# 外部標準對照

給寫 spec、migration 和匯出功能的人查：SMC 的哪個概念對齊哪個外部標準的哪一版，欄位和列舉值怎麼對。規則在 `docs/data-design.md` 的 DC-100 到 DC-104，理由在 ADR 0010。

這份對照只涵蓋已經決定要對齊的概念。表裡的 OCSF 欄位名稱和型別，在 2026-11-21 對 ocsf-schema 的 tag `1.9.0` 逐欄查過（見最後的〈查證紀錄〉）；哪個 SMC 欄位對哪個 OCSF 欄位是設計上的判斷，還沒有用真的匯出驗證。

## 概念對哪個標準

| 概念 | 對齊的標準 | 版本 | 狀態 |
|---|---|---|---|
| 弱點、合規、偵測等發現 | OCSF 的 Findings 類別：`vulnerability_finding`、`compliance_finding`、`detection_finding` | 1.9.0 | 採用（2026-11-21） |
| 外部資料的來源與時間 | OCSF 的 `metadata` 物件 | 1.9.0 | 採用（2026-11-21），逐欄對照在下一節 |
| 控制項、基準、評估結果、待改善事項 | OSCAL | 待定 | 只借用分層；做 compliance 時評估 |
| 廠商公告與產品受影響的狀態 | CSAF（含 VEX） | 2.0 | 做 intel 時評估 |
| 軟體組成 | CycloneDX | 待定 | 做 appsec 時評估 |
| 威脅情資 | STIX | 待定 | 用到時評估 |

只有前兩列是現在定的。其餘四列是之後要評估的候選，不是決定。

## 來源欄位和 OCSF 的對照

匯出成 OCSF 時，來源欄位（DC-113）照這張表轉。OCSF 自己也把「觀測到的時間」和「建立、修改的時間」分開，和 DC-114 的分法一致。

| SMC 的欄位 | OCSF 的欄位 | OCSF 的型別 | OCSF 的定義 |
|---|---|---|---|
| `data_source` 的廠商和產品名稱 | `metadata.product` | 物件，必填 | 回報這筆資料的產品 |
| `data_source.code` | `metadata.source` | 字串 | 資料邏輯上的來源名稱，例如某一條資料流或某一種用途 |
| `source_record_id` | `metadata.original_event_uid` | 字串 | 資料在來源系統裡原本的識別碼，用來追回原始紀錄 |
| 來源紀錄的 `id` | `metadata.uid` | 字串 | OCSF 事件自己的識別碼，和來源的識別碼是兩回事 |
| `source_updated_at` | `metadata.original_time` | 字串，照來源原本的格式 | 來源回報的原始時間。SMC 存的是解析後的時間，原樣的字串在 `raw` 裡 |
| `last_seen_at` | `metadata.logged_time` | 時間 | 資料送達最終存放處的時間 |
| `ingest_run` 的連接器版本和對應規則版本 | `metadata.transformation_info_list` | 陣列 | 對資料套用過哪些對應或轉換 |
| 發現的 `first_seen_at`、`last_seen_at` | `finding_info.first_seen_time`、`last_seen_time` | 時間 | 發現第一次和最近一次被觀測到的時間 |
| 發現的 `created_at`、`updated_at` | `finding_info.created_time`、`modified_time` | 時間 | 發現被建立和最後修改的時間 |
| `raw` | `raw_data` | 字串 | 來源送來的原樣。SMC 存 `jsonb`，匯出時寫成 JSON 文字 |
| `raw_hash` | `raw_data_hash` | `fingerprint` 物件 | `raw_data` 的雜湊。SHA-256 的 `algorithm_id` 是 3 |
| 來源有、OCSF 沒有位置的欄位 | `unmapped` | 物件 | 對不到任何 OCSF 欄位的來源欄位（DC-103） |

OCSF 這組欄位描述的是單一來源的一筆資料。多個來源整併成一筆之後，每個屬性各自的來歷在 OCSF 沒有對應：`<實體>_identity_link` 和 `<實體>_attribute_source`（DC-118）是 SMC 自己的設計。`metadata.processed_time` 和 `metadata.loggers` 等真的要把資料轉送給別的系統時再定。

## 列舉值的對照

SMC 存自己的文字代碼（DC-104），和標準代碼的對應寫在這一節。目前還沒有：SMC 的嚴重度和發現狀態的代碼，要等第一個發現的 spec 定義。OCSF 1.9.0 的代碼列在這裡備查。

| OCSF 的欄位 | 代碼 |
|---|---|
| `severity_id` | 0 Unknown、1 Informational、2 Low、3 Medium、4 High、5 Critical、6 Fatal、99 Other |
| Findings 的 `status_id` | 1 New、2 In Progress、3 Suppressed、4 Resolved、5 Archived、6 Deleted |

## 查證紀錄

- **2026-11-21，OCSF 1.9.0。** 來源是 `github.com/ocsf/ocsf-schema` 的 tag `1.9.0`（2026-08-03，`version.json` 是 1.9.0）。讀的檔案：`objects/metadata.json`、`objects/finding_info.json`、`objects/fingerprint.json`、`events/base_event.json`、`events/findings/`、`dictionary.json`。上面兩張表裡每個 OCSF 欄位都在這一版找得到，型別照 `dictionary.json` 寫。草稿原本是照 1.7.0 的參考文件寫的；`metadata.source`、`metadata.original_event_uid`、`metadata.transformation_info_list` 和 `raw_data_hash` 在 1.7.0 就有，1.9.0 仍在。和草稿不同的有兩處：`metadata.original_time` 是字串不是時間；`raw_hash` 對得到 `raw_data_hash`，草稿沒有列。
- **OCSF 1.10.0 沒有看。** 它在 2026-11-20 打了 tag（`v1.10.0`），比這份對照早一天。升版照 DC-102。
