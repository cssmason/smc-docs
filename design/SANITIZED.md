# 匯出說明

- `design/`（本資料夾的頂層）：設計系統 artifact「Security Management Console Design System」（https://claude.ai/artifact/1GNv1G33HpNV7N5puSfDiY）的資料檔：`README.md`、`tokens.json`、`patterns.md`、`data-viz.md`、`design-system.json`、`components/`（34 個元件，各有 `preview.html` 和 `README.md`）、`assets/Icons/`。
- `design/prototype/`：prototype artifact「Security Management Console」（https://claude.ai/artifact/PZubSYPANqPzX4Z1fG7oKy）的資料檔，說明見 `prototype/README.md`。
- 兩份 artifact 本身沒有改動，這裡是 2026-10-09 匯出的副本。

## 替換的位址

範例資料原本用了 RFC 1918 的私有位址，已換成文件保留位址，避免違反憲章，也讓 smc-docs 的 `check.sh` 能通過。這裡刻意不列出原本的值。

| 範例 | 換成 | 出現在 |
|---|---|---|
| 主機位址（兩個） | `192.0.2.17`、`192.0.2.18` | `tokens.json`（識別碼字級的範例）、`components/` 中 Drawer、Identifier、KeyValueList 的 preview、`prototype/Theme.dc.html`、`prototype/ds/smc/tokens.json` |
| ACL 範例的訪客網段 | `198.51.100.0 0.0.0.255` | `prototype/Main.dc.html` |
| ACL 範例的內網網段 | `203.0.113.0 0.0.0.255` | `prototype/Main.dc.html` |

ACL 範例原本是比 /24 大的網段，換成 /24 之後只是示意。

## 還會被檢查擋下的值

`prototype/Main.dc.html` 仍有 `0.0.0.0`（規則「管理埠不得對 0.0.0.0/0 開放」）和萬用遮罩 `0.0.0.255`。它們不是主機位址，但 v6 的 `check.sh` 會判成違規；P2-5 修正檢查後才能 commit 進 smc-docs（O-10）。

## tokens.json 有兩份

`design/tokens.json` 是設計系統 artifact 的版本（10/05 09:45 更新），`design/prototype/ds/smc/tokens.json` 是 prototype 在 09:30 複製的副本。以 `design/tokens.json` 為準（O-09）。
