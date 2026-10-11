# 撰寫契約

- 機械式規則寫在 `.spectral.yaml`，由 `scripts/check.sh` 檢查。
- 契約一個部署單位一份：`contracts/openapi/console-api.yaml`（Console）和 `portal-api.yaml`（Portal）。模組用 tag 區分，tag 名稱就是模組名稱。不要建立其他檔名：code repo 只由這兩份產生程式碼，`scripts/check.sh` 會擋下其他檔名。
- operationId 以動詞開頭，例如 `approveExceptionRequest`。
- 分頁、排序、篩選和錯誤 `code` 照 `contracts/conventions.md`；還沒有這份文件時，第一個列表 API 先補上它。
- 錯誤回應帶穩定的 `code`，前端依 `code` 顯示訊息。
- 不相容的變更分三步：先加新的，前端改用，再刪舊的。第三步由人以 `SMC_ALLOW_BREAKING=1` 放行。
