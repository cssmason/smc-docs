# 撰寫契約

- 機械式規則寫在 `.spectral.yaml`，由 `scripts/check.sh` 檢查。
- operationId 以動詞開頭，例如 `approveExceptionRequest`。
- 分頁、排序、篩選和錯誤 `code` 照 `contracts/conventions.md`；還沒有這份文件時，第一個列表 API 先補上它。
- 錯誤回應帶穩定的 `code`，前端依 `code` 顯示訊息。
- 不相容的變更分三步：先加新的，前端改用，再刪舊的。第三步由人以 `SMC_ALLOW_BREAKING=1` 放行。
