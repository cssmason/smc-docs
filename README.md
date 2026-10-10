# smc-docs

SMC 的需求、契約（OpenAPI）、術語和決策都只放在這裡。main 上的內容就是已核准的版本，PR 合併就是核准。smc-backend 和 smc-frontend 用 `.docs-ref` 記錄 smc-docs 的 commit，釘選它們依據的版本。

## clone 之後

先啟用 git hook（每次 clone 後一次）：

```bash
git config core.hooksPath .githooks
```

commit 前會自動執行 `scripts/check.sh`。不要用 `--no-verify` 繞過。

CI（`.github/workflows/check.yml`）只執行 `scripts/check.sh`，和本機的檢查相同。
