# Tooltip

滑過或聚焦時出現的一句補充說明，底色和主題相反（`surface-inverse`、`text-inverse`）。

- 結構：`<span class="smc-tooltip-anchor">` 包住觸發元素和 `<span class="smc-tooltip" role="tooltip" id="…">`，觸發元素用 `aria-describedby` 指向它。預設顯示在下方置中。
- 滑過 300 毫秒後出現、離開後消失；鍵盤聚焦時也要出現，按 Esc 關閉。
- 只放一句話，不放連結、按鈕或重要資訊：使用者看不到 Tooltip 也要能完成工作。
- 只有圖示的按鈕仍然要有 `aria-label`；Tooltip 是給滑鼠使用者的補充，不是替代。
- 圖表的數值提示也用這個樣式，內容寫值、時間與來源。
