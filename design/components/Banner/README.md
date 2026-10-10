# Banner

放在頁首下方的提示列，說明會影響整頁的狀況，例如資料源異常或規則變更。

- 結構：`<div class="smc-banner smc-banner-error">`，依序放 18px 狀態圖示、`smc-banner-body`（`smc-banner-title` 加 `smc-banner-text`）、`smc-banner-actions`（小型按鈕）。
- 四種：異常 `smc-banner-error`（`role="alert"`）、注意 `smc-banner-warn`、成功 `smc-banner-ok`、一般資訊（不加變體）。後三種用 `role="status"`。底色是對應的 `-soft`，文字維持 `text-primary` 與 `text-secondary`。
- 標題直接說發生什麼；內文說影響與處理方式，例如「這一頁的弱點資料可能過期。請檢查 API 金鑰。」不道歉，也不只寫「發生錯誤」。
- 資料源異常時，受影響的每一頁都要顯示，直到恢復為止，不能讓使用者關掉；成功與一般資訊可以關閉。
- 一頁最多同時一個異常和一個注意；更多時合併成一則，並連到資料源頁。
- 只和單一欄位或單一列有關的錯誤，留在原位置顯示，不用 Banner；動作完成的回饋用 Toast。
