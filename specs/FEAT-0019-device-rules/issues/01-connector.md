# 01: 連接器：一列一條規則

**Status:** draft（規格還是草稿，元件頁的題目定了才能做）

**Blocked by:** FEAT-0006 的票 02（一批資料走的路）、FEAT-0013 的票 01（收到時的處理）。只動 smc-backend。

**What to build:** `compliance` 的連接器 `firewall-rules`：欄位的清單、把一列變成一條規則（位址、服務、動作、是或不是的欄位）、拒絕的情況、收到時只留對應到的欄位。這一張不寫來源紀錄：測試用 FEAT-0006 的預覽（`getIngestRunPreview`）和被拒絕的資料（`listIngestRejects`）看連接器讀出了什麼。

## 不能動的

- 位址和網段用 `core` 的 `Cidr`、`IpAddress`，不自己寫解析，不用 `InetAddress`（smc-backend 的 `AGENTS.md`）。
- 讀不出來的字不讓那一列被拒絕；主機的位元不是零的網段不替它猜。
- 有名稱的服務不拿來認規則裡的名稱。
- 連接器是純的轉換，不碰資料庫；要讀資料庫的那一件事（比現有的舊）在收到時的處理，那是票 02。

## Backend

- [ ] AC-0019-01 連接器看得到：`listConnectors` 多一個 `firewall-rules`，`produces` 是 `device-rule`，送法只有上傳，`targetFields` 是規格〈規則怎麼進來〉那張表的二十五欄，其中七欄必要。登錄一個用它的來源、少對一個必要的欄位，回 422 `data-source.mapping-invalid`。
- [ ] AC-0019-02 例子讀得對：上傳規格〈例子〉的十二列，預覽的十二筆和〈例子〉「讀出來的」那張表一樣：每一條的 `action`、兩邊的位址、服務、`readIssues`。
- [ ] AC-0019-03 任意：位址的一格是 `Any;203.0.113.10`，那一邊 `isSourceAny` 是 true、`sourceAddresses` 是空的。服務的一格是 `tcp/443;ANY`，`isAnyService` 是 true、`services` 是空的。
- [ ] AC-0019-04 位址的寫法：`203.0.113.10` 讀成 `203.0.113.10/32`；`203.0.113.10-203.0.113.10` 也是；`203.0.113.20-203.0.113.10`（前面比後面大）讀不出來；`2001:db8::10` 讀成 `2001:db8::10/128`，`2001:db8:1::/48` 是網段；一邊 IPv4、一邊 IPv6 的一段讀不出來；同一邊重複的只留一個。
- [ ] AC-0019-05 讀不出來不是拒絕：`r-112` 的 `198.51.100.10/24` 和 `r-108` 的 `grp-partners` 原樣留在 `sourceAddresses`（`kind` 是 `unreadable`、`text` 是原來的字），那一列沒有被拒絕，`readIssues` 有 `source-unreadable`；`r-108` 讀得出來的 `192.0.2.40/32` 還在。
- [ ] AC-0019-06 網域名稱：`fqdn:Updates.Example.com` 讀成 `kind` 是 `fqdn`、`text` 是 `updates.example.com`；它不算讀不出來。只寫 `updates.example.com`（沒有 `fqdn:`）是讀不出來。
- [ ] AC-0019-07 服務的寫法：`tcp/443;udp/53;tcp/80` 讀成 tcp/80、tcp/443、udp/53 這個順序；`tcp/8000-8050;tcp/8051-8100` 併成 tcp/8000-8100；`tcp` 是 tcp/1-65535；`ip/6` 和 `tcp` 一樣、`ip/1` 是 `icmp`、`ip/50` 是 `other` 帶 50；`tcp/0`、`tcp/65536`、`tcp/90-80` 讀不出來；`partner-api` 和 `https` 都讀不出來，放在 `unreadableServices`，`readIssues` 有 `service-unreadable`。
- [ ] AC-0019-08 動作：`Permit`、`ACCEPT`、`pass` 是 `allow`；`drop`、`Reject`、`block` 是 `deny`；`tunnel` 是 `other`、`sourceAction` 是 `tunnel`。
- [ ] AC-0019-09 是或不是的欄位：`Yes`、`1`、`on`、`Enabled` 是；`no`、`0`、`OFF`、`disabled` 不是；`maybe` 讓那一列被拒絕，原因 `invalid-format`、`detail` 是欄位的名稱。來源沒有對應 `isEnabled` 時每一條都是開著的；沒有對應 `isLogged` 時規則沒有這一欄。
- [ ] AC-0019-10 必要的欄位和格式：七個必要的欄位任何一個是空的，原因 `missing-field`、`detail` 是那個欄位；`collectedAt` 寫 `2026/11/30` 是 `invalid-format`；`position` 寫 `0`、`-1`、`3.5` 是 `invalid-format`；`hitCount` 寫 `-1` 是 `invalid-format`。
- [ ] AC-0019-11 長度：名稱 201 個字留前 200 個、註解 1,001 個字留前 1,000 個、`sourceLabel` 501 個字留前 500 個，那一列沒有被拒絕。`ruleKey` 201 個字、一邊 2,001 個位址、501 個服務，原因 `over-limit`。一邊剛好 2,000 個位址讀得進來。
- [ ] AC-0019-12 設備的區域：`sourceZones` 寫 ` trust ; dmz ` 讀成兩個名稱、沒有空白；空的和 `any` 都讀成空的清單。
- [ ] AC-0019-13 沒有對應到的欄位不留：檔案多一欄 `adminPassword`，預覽、被拒絕的資料（讓其中一列少一個必要的欄位）裡都沒有這一欄的名稱和值。
- [ ] AC-0019-14 同一個鍵兩列：同一個檔案裡 `fw-edge-01` 的 `r-101` 出現兩次，後面那一列被拒絕（`invalid-format`，`detail` 說和第幾列重複）；設備名稱一列寫 `FW-EDGE-01`、一列寫 `fw-edge-01`，同一個鍵也算重複。
- [ ] AC-0019-15 被拒絕的太多：〈例子〉的十二列加上 `r-113`、`r-114`，批次是 `failed`、原因 `too-many-rejects`；被拒絕的資料裡這兩列的原因和 `detail` 和〈例子〉最後那張表一樣。

## 要附的證據

- `scripts/verify.sh` 的完整輸出和 `trace.sh FEAT-0019 smc-backend` 的輸出。
