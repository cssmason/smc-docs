# prototype 資料檔

claude.ai 畫布（canvas）上的 prototype。只是示意，和 spec 衝突時以 spec 為準。互動版：https://claude.ai/artifact/PZubSYPANqPzX4Z1fG7oKy

## 格式

- `.dc.html` 是畫布專用的元件格式：`<x-dc>` 包住版面，`sc-if`、`sc-for` 是樣板指令，畫面邏輯寫在 `DCLogic` 類別的 `renderVals()`。這些檔案不能直接用瀏覽器開，要讀原始碼。
- `Main.dc.html` 有完整的 Console 外框、各頁面的版面和範例資料（golden rule、例外、zone、合規矩陣）。實作時可以從這裡看資料形狀和互動。
- `Light`、`GoldenRules`、`RuleEditor`、`Exceptions`、`Zones`、`Compliance` 只是用 `<dc-import name="Main" page="…" scope="…">` 指定 Main 的初始頁面和範圍。
- `Theme.dc.html` 是主題與側邊欄規範；`canvas.json` 是畫布的配置和每張畫板的標題；`ds/smc/tokens.json` 是設計系統的舊副本（以 `../tokens.json` 為準）。

範例資料中的私有位址已換成保留位址，見 `../SANITIZED.md`。
